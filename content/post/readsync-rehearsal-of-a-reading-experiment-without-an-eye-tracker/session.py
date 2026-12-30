"""Rehearse a reading experiment with readsync, without any hardware.

The script takes the word-length set that comes with readsync, runs one list of
it with synthetic gaze and writes the results that the post reports:

  target-widths.csv    width of each target word in pixels and degrees
  event-excerpt.csv    rows of the exported event log around one target word
  log-changes.csv      what happens when the encrypted log is changed
  faulty-passages.csv  quality figures of the passages with faulty samples
  summary.json         every other number in the post
  target-widths.png    Figure 1
  faulty-passages.png  Figure 2

Run it from a folder that holds a clone of readsync, or name the clone:

  python session.py --readsync path/to/readsync
"""

import argparse
import csv
import json
import tempfile
from collections import Counter
from dataclasses import replace
from pathlib import Path

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt

import readsync
from readsync import (
    DecryptionError, EventLog, FixedWidthLayout, HeadlessPresenter, IntegrityError,
    NullMarkerSink, NullTracker, Question, ReadingSession, interest_areas,
    interest_areas_to_csv, load_stimulus_set, log_quality, log_to_csv, new_data_key,
    pseudonymise, recover_events,
)
from readsync.webcam import angular_error

parser = argparse.ArgumentParser(description='Rehearse a reading experiment.')
parser.add_argument('--readsync', default='readsync', type=Path, help='clone of readsync')
clone = parser.parse_args().readsync
here = Path(__file__).resolve().parent
folder = tempfile.TemporaryDirectory(prefix='rehearsal-')   # removed when the script ends
work = Path(folder.name)
summary = {'version': readsync.__version__}


def write_csv(name, rows):
    with open(here / name, 'w', newline='', encoding='utf-8') as file:
        writer = csv.DictWriter(file, fieldnames=list(rows[0]), lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)


# ---------------------------------------------------------------- Materials

stimuli = load_stimulus_set(clone / 'stimuli' / 'controlled_length_en.json')

# One list: the short word of the odd pairs and the long word of the even pairs.
items = [
    item for item in stimuli.items
    if (int(item.properties['pair'][1:]) % 2 == 1) == (item.condition == 'short')
]

# The set has no comprehension questions, so six sentences receive one here.
questions = {
    'L02l': ('Was the meeting short?', False),
    'L04l': ('Was the bridge made of stone?', True),
    'L07s': ('Did they book a trip to the mountains?', False),
    'L10l': ('Was the yard empty?', False),
    'L13s': ('Were the crates made of wood?', True),
    'L16l': ('Was the project new?', True),
}
items = [
    replace(item, questions=[Question(f'{item.passage.id}-q', *questions[item.passage.id])])
    if item.passage.id in questions else item
    for item in items
]
by_id = {item.passage.id: item for item in items}

summary['set'] = {
    'items': len(stimuli.items),
    'pairs': len({item.properties['pair'] for item in stimuli.items}),
    'questions_in_file': sum(len(item.questions) for item in stimuli.items),
}
summary['list'] = {
    'sentences': len(items),
    'conditions': Counter(item.condition for item in items),
    'words': sum(len(item.passage.words) for item in items),
    'questions': sum(len(item.questions) for item in items),
    'yes_answers': sum(q.answer for item in items for q in item.questions),
}

# ------------------------------------------ Word interest areas and accuracy

SCREEN = (1920, 1080)       # pixels
SCREEN_WIDTH_MM = 531       # a 24-inch display
DISTANCE_MM = 700           # from the eye to the display
layout = FixedWidthLayout(char_width=16, line_height=40, x0=100, y0=520)

# Mean errors reported by Kaduk et al. (2024), in degrees.
ERROR = {'eyelink': 0.91, 'webcam': 1.45}


def degrees(a, b):
    """Visual angle between two points on the screen."""
    return angular_error(
        a, b, viewing_distance_mm=DISTANCE_MM, px_per_mm=SCREEN[0] / SCREEN_WIDTH_MM,
        eye_px=(SCREEN[0] / 2, SCREEN[1] / 2),
    )


def width(area):
    middle = (area.y1 + area.y2) / 2
    return degrees((area.x1, middle), (area.x2, middle))


def target_area(item, layout):
    return interest_areas(item.passage.words, layout)[item.target_index]


targets = []
for item in stimuli.items:
    area = target_area(item, layout)
    targets.append({
        'pair': item.properties['pair'],
        'condition': item.condition,
        'word': item.properties['word'],
        'letters': item.properties['length'],
        'width_px': area.x2 - area.x1,
        'width_deg': round(width(area), 3),
    })
write_csv('target-widths.csv', targets)

# A sample aimed at the centre of a word stays in its box while the horizontal
# error is below half the width, so the box must be twice as wide as the error.
wide_enough = {
    device: Counter(
        item.condition for item in stimuli.items
        if width(target_area(item, layout)) >= 2 * error
    )
    for device, error in ERROR.items()
}

# The smallest letters that make every target wide enough for the EyeLink's error.
for char_width in range(layout.char_width, 100):
    larger = replace(layout, char_width=char_width)
    if all(width(target_area(item, larger)) >= 2 * ERROR['eyelink'] for item in stimuli.items):
        break
boxes = [area for item in stimuli.items for area in interest_areas(item.passage.words, larger)]

letter = degrees((SCREEN[0] / 2 - 8, SCREEN[1] / 2), (SCREEN[0] / 2 + 8, SCREEN[1] / 2))
line = degrees((SCREEN[0] / 2, SCREEN[1] / 2 - 20), (SCREEN[0] / 2, SCREEN[1] / 2 + 20))
summary['geometry'] = {
    'screen_px': SCREEN, 'screen_width_mm': SCREEN_WIDTH_MM, 'distance_mm': DISTANCE_MM,
    'char_width_px': layout.char_width, 'line_height_px': layout.line_height,
    'letters_per_degree': 1 / letter, 'line_height_deg': line,
    'error': ERROR, 'needed': {device: 2 * error for device, error in ERROR.items()},
    'targets': Counter(item.condition for item in stimuli.items),
    'wide_enough': {
        device: {condition: counts[condition] for condition in ('short', 'long')}
        for device, counts in wide_enough.items()
    },
    'larger_char_width_px': char_width,
    'larger_right_edge_px': max(area.x2 for area in boxes),
    'larger_lines': len({area.y1 for area in boxes}),
}

# -------------------------------------------------------------- The session

key = new_data_key()                       # encrypts the log
participant = pseudonymise('rehearsal-01', key=new_data_key())


def rehearse(name, tracker, responses):
    sink = NullMarkerSink()                # MultiMarkerSink() in the laboratory
    log = EventLog(work / f'{name}.log', key=key)
    session = ReadingSession(
        participant=participant,
        tracker=tracker,                   # EyeLinkTracker() in the laboratory
        presenter=HeadlessPresenter(       # PsychoPyPresenter() on a screen
            scripted_responses=responses,
        ),
        log=log, layout=layout, marker_sink=sink,
    )
    return session.run_items(items), log, sink


def entries(events, passage):
    """Time from the passage onset to the entry into each word and into the target."""
    rows = [e for e in events if e.get('passage') == passage]
    onset = next(e['t'] for e in rows if e['type'] == 'passage_onset')
    words = {e['word']: e['t'] - onset for e in rows if e['type'] == 'word_enter'}
    region = [e['t'] - onset for e in rows if e['type'] == 'region_enter']
    return words, region


# Every answer is right except the one about the yard.
answers = {f'{id}-q': answer for id, (_, answer) in questions.items()}
answers['L10l-q'] = not answers['L10l-q']
result, log, sink = rehearse('clean', NullTracker(), answers)

events = log.events()
counts = Counter(event['type'] for event in events)
word_order = {
    item.passage.id: [
        e['word'] for e in events
        if e['type'] == 'word_enter' and e['passage'] == item.passage.id
    ]
    for item in items
}
entry_times = [list(entries(events, item.passage.id)[0].values()) for item in items]
summary['session'] = {
    'events': counts, 'markers': len(sink.markers),
    'seconds_per_sentence': HeadlessPresenter().seconds_per_passage,
    'seconds_per_word': sorted({
        round(b - a, 3) for times in entry_times for a, b in zip(times, times[1:])
    }),
    'last_word_reached': round(max(times[-1] for times in entry_times), 3),
    'words_in_order': all(
        word_order[item.passage.id] == list(range(len(item.passage.words))) for item in items
    ),
    'regions_on_target': all(
        any(e['type'] == 'word_enter' and e['t'] == r['t'] and e['passage'] == r['passage']
            and e['word'] == by_id[r['passage']].target_index for e in events)
        for r in events if r['type'] == 'region_enter'
    ),
    'target_markers': [
        marker.message() for marker in sink.markers
        if marker.label.startswith('region') and marker.meta['passage'] == 'L01s'
    ],
}

# ------------------------------------------------------ Comprehension score

report = log_quality(log, expected_rate_hz=60)
_, yes_log, _ = rehearse('always-yes', NullTracker(), {})   # the default answer is yes
yes_report = log_quality(yes_log, expected_rate_hz=60)
summary['comprehension'] = {
    'questions': report.n_responses, 'correct': report.n_correct,
    'correct_always_yes': yes_report.n_correct,
}
summary['clean_quality'] = {
    'status': report.status, 'planned': report.n_planned, 'passages': report.n_passages,
    'samples': report.n_samples, 'invalid': report.invalid_proportion,
    'loss': report.sample_loss, 'stale': report.n_stale,
}

# ------------------------------------------------------------------- Export

log_to_csv(log, work / 'events.csv')
interest_areas_to_csv(items, work / 'interest-areas.csv', layout)
with open(work / 'events.csv', newline='', encoding='utf-8') as file:
    exported = list(csv.DictReader(file))
with open(work / 'interest-areas.csv', newline='', encoding='utf-8') as file:
    area_rows = list(csv.DictReader(file))
entry = next(
    i for i, row in enumerate(exported) if row['type'] == 'region_enter' and row['passage'] == 'L01s'
)
leaving = next(
    i for i, row in enumerate(exported) if row['type'] == 'region_exit' and row['passage'] == 'L01s'
)
write_csv('event-excerpt.csv', [
    {
        'type': row['type'], 't': round(float(row['t']), 3), 'passage': row['passage'],
        'word': row['word'], 'x': row['x'], 'region': row['region'],
    }
    for row in exported[entry - 2:entry + 1] + exported[leaving - 2:leaving + 1]
])
summary['export'] = {
    'event_rows': len(exported), 'event_columns': len(exported[0]),
    'area_rows': len(area_rows), 'area_columns': len(area_rows[0]),
}

# --------------------------------------------- Changes to the encrypted log

lines = (work / 'clean.log').read_bytes().splitlines(keepends=True)
wrong = next(i for i, e in enumerate(events) if e['type'] == 'response' and not e['correct'])


def reopen(name, lines):
    """Save a changed copy of the log and try to read it."""
    path = work / f'{name}.log'
    path.write_bytes(b''.join(lines))
    try:
        return EventLog(path, key=key)
    except (DecryptionError, IntegrityError) as error:
        return error


altered = lines[wrong][:100] + (b'A' if lines[wrong][100:101] != b'A' else b'B') + lines[wrong][101:]
changes = {
    'One character altered': reopen('altered', [*lines[:wrong], altered, *lines[wrong + 1:]]),
    'One line deleted': reopen('deleted', [*lines[:wrong], *lines[wrong + 1:]]),
    'Two lines swapped': reopen(
        'swapped', [*lines[:wrong], lines[wrong + 1], lines[wrong], *lines[wrong + 2:]]
    ),
    'Last line deleted': reopen('shortened', lines[:-1]),
}
write_csv('log-changes.csv', [
    {
        'change': change,
        'outcome': 'The log opens' if isinstance(outcome, EventLog) else type(outcome).__name__,
        'message': '' if isinstance(outcome, EventLog) else str(outcome),
    }
    for change, outcome in changes.items()
])
recovered, _ = recover_events(work / 'altered.log', key=key)
shortened = changes['Last line deleted']
summary['log'] = {
    'lines': len(lines), 'wrong_answer_line': wrong + 1, 'recovered': len(recovered),
    'shortened_status': log_quality(shortened).status,
    'shortened_records': shortened.head[0], 'head_records': result.log_head[0],
    'shortened_matches_head': shortened.head == result.log_head,
}

# ----------------------------------------------------------- Faulty samples

FAULTS = {'L04l': 'invalid', 'L07s': 'missing', 'L11s': 'repeated', 'L15s': 'late'}
WINDOW = (0.9, 1.4)         # seconds after the passage appears
DELAY = 0.1                 # seconds


class FaultyTracker(NullTracker):
    """Synthetic gaze with one kind of fault in each of four passages."""

    def begin_trial(self, trial_id, areas):
        super().begin_trial(trial_id, areas)
        self.fault, self.onset = FAULTS.get(trial_id), None

    def poll(self, t):
        if self.onset is None:
            self.onset = t
        sample = super().poll(t)
        if self.fault == 'late':
            return super().poll(t - DELAY)
        if self.fault and WINDOW[0] <= round(t - self.onset, 3) < WINDOW[1]:
            if self.fault == 'invalid':
                return replace(sample, valid=False)
            return None if self.fault == 'missing' else self.last
        self.last = sample
        return sample


_, faulty_log, faulty_sink = rehearse('faulty', FaultyTracker(), answers)
faulty_events = faulty_log.events()
faulty_report = log_quality(faulty_log, expected_rate_hz=60)


def delays(passage):
    """Milliseconds by which each word event came later than in the clean session."""
    clean, _ = entries(events, passage)
    faulty, _ = entries(faulty_events, passage)
    return {word: round(1000 * (t - clean[word])) for word, t in faulty.items()}


rows = []
for quality in faulty_report.passages:
    if quality.passage not in FAULTS:
        continue
    words, region = entries(faulty_events, quality.passage)
    _, clean_region = entries(events, quality.passage)
    target = by_id[quality.passage].target_index
    rows.append({
        'passage': quality.passage, 'fault': FAULTS[quality.passage],
        'invalid': quality.invalid_proportion, 'loss': quality.sample_loss,
        'repeated': quality.n_stale, 'largest_gap': quality.largest_gap,
        'words': len(by_id[quality.passage].passage.words), 'words_entered': len(words),
        'target_entered': 'yes' if region else 'no',
        'target_delay_ms': round(1000 * (region[0] - clean_region[0])) if region else '',
        'next_word_delay_ms': delays(quality.passage)[target + 1],
    })
write_csv('faulty-passages.csv', rows)
late_lags = {
    round(e['t'] - e['tracker_t'], 3) for e in faulty_events
    if e['type'] == 'word_enter' and e['passage'] == 'L15s'
}
summary['faults'] = {
    'window': WINDOW, 'delay': DELAY,
    'flagged_elsewhere': sum(
        bool(q.invalid_proportion or q.sample_loss or q.n_stale)
        for q in faulty_report.passages if q.passage not in FAULTS
    ),
    'region_entries': Counter(m.label for m in faulty_sink.markers)['region_enter'],
    'word_entries': Counter(m.label for m in faulty_sink.markers)['word_enter'],
    'session_invalid': faulty_report.invalid_proportion,
    'session_loss': faulty_report.sample_loss, 'session_repeated': faulty_report.n_stale,
    'late_lag': sorted(late_lags), 'late_word_delays_ms': list(delays('L15s').values()),
}
(here / 'summary.json').write_text(json.dumps(summary, indent=2) + '\n', encoding='utf-8')

# ------------------------------------------------------------------ Figures

BLUE, ORANGE, INK, GREY = '#0072B2', '#D55E00', '#222222', '#6B6B6B'
DARK_ORANGE = '#B34D00'     # for text, which needs more contrast than a dot
plt.rcParams.update({
    'font.family': 'DejaVu Sans', 'font.size': 10, 'text.color': INK,
    'axes.edgecolor': '#BBBBBB', 'axes.labelcolor': INK, 'axes.labelsize': 11,
    'xtick.color': INK, 'ytick.color': INK, 'savefig.dpi': 200,
})


def save(figure, name):
    figure.savefig(here / name, facecolor='white', metadata={'Software': None})
    plt.close(figure)


pairs = {}
for target in targets:
    pairs.setdefault(target['pair'], {})[target['condition']] = target
ordered = sorted(pairs.values(), key=lambda p: (p['long']['width_deg'], p['short']['width_deg']))
figure, axes = plt.subplots(figsize=(7.2, 6.4), layout='constrained')
for device, name in (('eyelink', 'EyeLink 1000'), ('webcam', 'Webcam')):
    needed = 2 * ERROR[device]
    axes.plot([needed, needed], [-0.7, len(ordered) - 0.4], color=GREY, linewidth=1, zorder=0)
    for height, line_text in ((0.6, name), (0, f'2 × {ERROR[device]}° = {needed:.2f}°')):
        axes.text(needed, len(ordered) - 0.1 + height, line_text, ha='center', va='baseline')
for y, pair in enumerate(ordered):
    short, long = pair['short'], pair['long']
    axes.plot([short['width_deg'], long['width_deg']], [y, y], color='#D5D5D5', linewidth=1.5, zorder=1)
    for target, colour, side in ((short, ORANGE, -1), (long, BLUE, 1)):
        axes.scatter(target['width_deg'], y, s=48, color=colour, edgecolor='white', linewidth=1, zorder=3)
        axes.text(target['width_deg'] + 0.07 * side, y, target['word'], fontsize=10,
                  ha='left' if side > 0 else 'right', va='center',
                  bbox={'facecolor': 'white', 'edgecolor': 'none', 'pad': 0.8}, zorder=2)
axes.scatter([], [], s=48, color=ORANGE, label='Short target')
axes.scatter([], [], s=48, color=BLUE, label='Long target')
axes.legend(loc='lower right', frameon=False, fontsize=10)
axes.set(xlim=(0.4, 5), ylim=(-0.7, len(ordered) + 1.4), yticks=[],
         xlabel='Width of the interest area (degrees of visual angle)')
axes.spines[['top', 'left', 'right']].set_visible(False)
save(figure, 'target-widths.png')

LABELS = {
    'invalid': 'Samples marked invalid', 'missing': 'No samples delivered',
    'repeated': 'Last sample repeated', 'late': f'Every sample {DELAY} s late',
}
figure, axes = plt.subplots(figsize=(7.2, 5), layout='constrained')
RIGHT = 2.35                # the end of the time axis, just after the last word
for row, (passage, fault) in enumerate(FAULTS.items()):
    y = -row
    entered, _ = entries(faulty_events, passage)
    reached, _ = entries(events, passage)
    for word in by_id[passage].passage.words:
        is_target = word.index == by_id[passage].target_index
        axes.text(reached[word.index], y, word.text, family='DejaVu Sans Mono', fontsize=11,
                  va='baseline', color=INK if word.index in entered else DARK_ORANGE,
                  weight='bold' if is_target else 'normal')
    axes.vlines(list(entered.values()), y - 0.2, y - 0.07, color=BLUE, linewidth=2)
    start, end = WINDOW if fault != 'late' else (0, RIGHT)
    axes.plot([start, end], [y - 0.3, y - 0.3], color=GREY, linewidth=4, solid_capstyle='butt')
    axes.text(start, y - 0.37, LABELS[fault], fontsize=10, va='top', color=INK)
axes.plot([], [], color=BLUE, marker='|', markersize=10, markeredgewidth=2, linestyle='none',
          label='Word event sent')
axes.plot([], [], color=DARK_ORANGE, marker='s', markersize=7, linestyle='none',
          label='Word without an event')
axes.plot([], [], color=GREY, linewidth=4, label='Faulty samples')
axes.legend(loc='upper center', bbox_to_anchor=(0.5, 1.12), ncols=3, frameon=False, fontsize=10)
axes.set(xlim=(-0.03, RIGHT), ylim=(-3.65, 0.35), yticks=[],
         xlabel='Time since the sentence appeared (s)')
axes.spines[['top', 'left', 'right']].set_visible(False)
save(figure, 'faulty-passages.png')
