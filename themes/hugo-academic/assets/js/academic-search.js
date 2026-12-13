/*************************************************
 *  Site search
 *
 *  MiniSearch over /search-text.json, the full text of the pages and home page
 *  sections that the search covers (layouts/index.searchtext.json). A page must
 *  contain every word of the query; when no page does, whatever has any of the
 *  words is listed under a line that says so, after any section of the home page
 *  that has them all. Typing errors are tolerated in words of more than four letters,
 *  and words of more than three letters also match the start of a longer word.
 *  Where a result's match is in its text but not in its title or summary, the
 *  sentence holding it is shown, as a link to that sentence.
 *
 *  The first part (core) is also loaded by scripts/check-search.js, which runs a
 *  fixed set of queries in Node against a build, so that a change in ranking
 *  can be seen before it is deployed.
 **************************************************/

;(function () {
  "use strict";

  /* -------------------------------------------------------------------------
   * Core: indexing, ranking and the matched sentence. No DOM.
   * ------------------------------------------------------------------------- */

  // Typing errors are allowed up to a fifth of a word's letters, in words of more
  // than four letters, and words of more than three letters also match the start
  // of a longer one ('converg', 'Bayes'). Matches in the title count most, then
  // those in the summary and the topics, then those in the text.
  var FUZZY = 0.2;
  var MAX_FUZZY = 6;
  var fuzzyFor = function (term) {
    return term.length > 4 ? FUZZY : false;
  };
  var prefixFor = function (term) {
    return term.length > 3;
  };
  var BOOST = { title: 4, summary: 2, tags: 2, text: 1 };

  // Case and accents are ignored, so that 'Machler' finds 'Mächler'. Most words
  // are plain ASCII and skip the slower step, which counts on a slow phone.
  var NON_ASCII = /[^\u0000-\u007f]/;
  function processTerm(term) {
    var t = term.normalize && NON_ASCII.test(term) ? term.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : term;
    return t.toLowerCase();
  }

  function createIndex(MiniSearch) {
    return new MiniSearch({
      fields: ["title", "summary", "tags", "text"],
      extractField: function (doc, field) {
        if (field === "tags") return (doc.tags || []).concat(doc.categories || []).join(" ");
        if (field === "text") return doc.full;
        return doc[field];
      },
      processTerm: processTerm,
      searchOptions: {
        boost: BOOST,
        fuzzy: fuzzyFor,
        maxFuzzy: MAX_FUZZY,
        prefix: prefixFor
      }
    });
  }

  // Text reduced to its words, lower case and without accents, one space apart,
  // in which a query of several words can be looked for as a phrase. MiniSearch's
  // own tokenizer splits it: written here, its pattern (Unicode property escapes)
  // would stop older browsers from parsing the whole bundle, not just the search.
  function phraseText(s, tokenize) {
    return " " + tokenize(processTerm(s)).join(" ") + " ";
  }

  // The words of a page's title and summary, and of all its text, for
  // rewardPhrase(). Listing them as each page was indexed made the index ready
  // about half a second later on a slow phone, so addPhrases() lists them once it
  // is ready.
  function listPhrases(doc, tokenize) {
    if (doc.phraseText !== undefined) return;
    doc.phraseHead = phraseText(doc.title + "\n" + doc.summary, tokenize);
    doc.phraseText = phraseText(doc.full, tokenize);
  }

  // Lists the words of every page, a few pages at a time with `pause` before each
  // slice, so that a search waiting for the index runs first and none has to list
  // them all in one long task.
  function addPhrases(docs, tokenize, pause) {
    var next = 0;
    var slice = function () {
      var start = Date.now();
      while (next < docs.length && Date.now() - start < 8) listPhrases(docs[next++], tokenize);
      return next < docs.length ? pause().then(slice) : undefined;
    };
    return pause().then(slice);
  }

  // The text of a page that is searched: its text, then that of any summary in a
  // second tab, with where each of those starts and the id that opens it.
  function prepare(doc, i) {
    doc.id = i;
    doc.full = doc.text || "";
    doc.parts = [];
    (doc.tabs || []).forEach(function (tab) {
      doc.full += "\n";
      doc.parts.push({ start: doc.full.length, id: tab.id });
      doc.full += tab.text;
    });
    doc.folded = foldAccents(doc.full);
  }

  // Adds the pages a few at a time, giving way between slices so that typing is
  // not held up while the index is built on a slow phone. `pause` resolves when
  // the browser may carry on; without it, everything is added at once. A page is
  // added in one go, so the shortest go first: the browser speeds up code that has
  // already run many times, which shortens the pause on the longest.
  function addDocuments(index, docs, pause) {
    if (!pause) {
      docs.forEach(function (doc, i) {
        prepare(doc, i);
      });
      index.addAll(docs);
      return Promise.resolve(index);
    }
    var order = docs.map(function (doc, i) {
      return i;
    }).sort(function (a, b) {
      return (docs[a].text || "").length - (docs[b].text || "").length;
    });
    var next = 0;
    return new Promise(function (resolve, reject) {
      (function slice() {
        try {
          var start = Date.now();
          while (next < order.length && Date.now() - start < 8) {
            var i = order[next++];
            prepare(docs[i], i);
            index.add(docs[i]);
          }
        } catch (err) {
          reject(err);
          return;
        }
        // After the last page, too, so that the first search has a task of its own.
        pause().then(next < order.length ? slice : function () {
          resolve(index);
        });
      })();
    });
  }

  // Indexes the pages of a /search-text.json response while it downloads, so that
  // on a slow connection most of the work is done by the time the last byte comes.
  // The text is an array of objects, one per page, and a page is taken once its
  // closing brace has arrived; braces and brackets within strings do not count.
  // The pages that have arrived are added as addDocuments() adds them, the
  // shortest first in slices with `pause` between, but a long page waits until as
  // much text as it holds has been added, so that the browser has sped the code
  // up first. Resolves with the pages, in the order of the file.
  var WARM_UP = 4000;
  function addResponse(index, response, pause) {
    if (!response.body || typeof response.body.getReader !== "function" || typeof TextDecoder !== "function") {
      return response.json().then(function (docs) {
        return addDocuments(index, docs, pause).then(function () {
          return docs;
        });
      });
    }
    var reader = response.body.getReader();
    var decoder = new TextDecoder();
    var docs = [];
    var waiting = [];
    var added = 0;
    var buffer = "";
    var depth = 0;
    var inString = false;
    var escaped = false;
    var start = -1;
    var complete = false;

    var length = function (i) {
      return (docs[i].text || "").length;
    };

    var scan = function (from) {
      for (var i = from; i < buffer.length; i++) {
        var c = buffer.charCodeAt(i);
        if (inString) {
          if (escaped) escaped = false;
          else if (c === 92) escaped = true;
          else if (c === 34) inString = false;
        } else if (depth === 0) {
          // Only one array, with nothing but white space around it, so that a page
          // of HTML served in its place is not taken for an empty list.
          if (c === 91 && !complete) depth = 1;
          else if (c !== 32 && c !== 10 && c !== 13 && c !== 9) throw new Error("Search text: not a JSON array");
        } else if (c === 34) {
          inString = true;
        } else if (c === 123 || c === 91) {
          if (depth === 1) start = i;
          depth++;
        } else if (c === 125 || c === 93) {
          depth--;
          if (depth === 1) {
            waiting.push(docs.length);
            docs.push(JSON.parse(buffer.slice(start, i + 1)));
            start = -1;
          } else if (depth === 0) {
            complete = true;
          }
        }
      }
      // Only the page still arriving is kept.
      buffer = start >= 0 ? buffer.slice(start) : "";
      if (start >= 0) start = 0;
    };

    // The shortest page waiting, or -1 if there is none or, before the end of the
    // download, if it is still too long to add.
    var take = function (all) {
      var best = -1;
      for (var k = 0; k < waiting.length; k++) {
        if (best < 0 || length(waiting[k]) < length(waiting[best])) best = k;
      }
      if (best < 0 || (!all && length(waiting[best]) > Math.max(added, WARM_UP))) return -1;
      return waiting.splice(best, 1)[0];
    };

    var drain = function (all) {
      var begun = Date.now();
      var i = take(all);
      if (i < 0) return Promise.resolve();
      do {
        prepare(docs[i], i);
        index.add(docs[i]);
        added += length(i);
      } while (Date.now() - begun < 8 && (i = take(all)) >= 0);
      return pause().then(function () {
        return drain(all);
      });
    };

    var pump = function () {
      return reader.read().then(function (chunk) {
        var from = buffer.length;
        if (chunk.done) {
          buffer += decoder.decode();
          scan(from);
          if (!complete) {
            throw new Error("Search text: incomplete JSON");
          }
          return drain(true);
        }
        buffer += decoder.decode(chunk.value, { stream: true });
        scan(from);
        return drain(false).then(pump);
      });
    };
    return pump().then(function () {
      return docs;
    });
  }

  function isHomeSection(doc) {
    return doc.relpermalink.indexOf("/#") === 0;
  }

  function editDistanceWithin(a, b, max) {
    if (Math.abs(a.length - b.length) > max) return false;
    var prev = [];
    for (var j = 0; j <= b.length; j++) prev[j] = j;
    for (var i = 1; i <= a.length; i++) {
      var cur = [i];
      var best = i;
      for (j = 1; j <= b.length; j++) {
        cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
        if (cur[j] < best) best = cur[j];
      }
      if (best > max) return false;
      prev = cur;
    }
    return prev[b.length] <= max;
  }

  // Which of the words a result matched stand for which word of the query, as
  // MiniSearch matched them: the word itself, a longer word it starts, or a word
  // within the typing errors allowed. Each group records whether its word is in
  // the title or summary, and which of its forms are in the text.
  function groupTerms(queryTerms, match) {
    return queryTerms.map(function (q) {
      var fuzzy = fuzzyFor(q);
      var maxDistance = fuzzy ? Math.min(MAX_FUZZY, Math.round(q.length * fuzzy)) : 0;
      var terms = Object.keys(match).filter(function (t) {
        return t === q || (prefixFor(q) && t.indexOf(q) === 0) ||
          (maxDistance > 0 && editDistanceWithin(t, q, maxDistance));
      });
      return {
        terms: terms,
        inHead: terms.some(function (t) {
          return match[t].indexOf("title") >= 0 || match[t].indexOf("summary") >= 0;
        }),
        inText: terms.filter(function (t) {
          return match[t].indexOf("text") >= 0;
        })
      };
    }).filter(function (g) {
      return g.terms.length > 0;
    });
  }

  // A page that has the words of the query together, in that order, ranks above
  // one that has them scattered: twice as high if they are together in its text,
  // three times if in its title or summary. A page whose words addPhrases() has
  // yet to list (in Node, all of them) has them listed here.
  function rewardPhrase(results, queryTerms, tokenize) {
    if (queryTerms.length < 2) return;
    var phrase = " " + queryTerms.join(" ") + " ";
    results.forEach(function (result) {
      listPhrases(result.doc, tokenize);
      if (result.doc.phraseHead.indexOf(phrase) >= 0) result.score *= 3;
      else if (result.doc.phraseText.indexOf(phrase) >= 0) result.score *= 2;
    });
  }

  // Runs a query. Every word is required. If nothing has them all, any word will
  // do. If only sections of the home page have them all, any word will do as long
  // as a page has one, and those sections are listed first. Pages then come before
  // sections, each in order of relevance. Returns the results, whether every word
  // was required and, if not, how many of the first results have every word.
  function search(index, docs, query, MiniSearch) {
    var queryTerms = [];
    var tokenize = MiniSearch.getDefault("tokenize");
    tokenize(query).forEach(function (t) {
      var p = t && processTerm(t);
      if (p && queryTerms.indexOf(p) < 0) queryTerms.push(p);
    });
    var hasPage = function (hits) {
      return hits.some(function (hit) {
        return !isHomeSection(docs[hit.id]);
      });
    };
    var allWords = true;
    var complete = {};
    var hits = queryTerms.length ? index.search(query, { combineWith: "AND" }) : [];
    if (!hasPage(hits) && queryTerms.length > 1) {
      var anyWord = index.search(query, { combineWith: "OR" });
      if (anyWord.length && (!hits.length || hasPage(anyWord))) {
        hits.forEach(function (hit) {
          complete[hit.id] = true;
        });
        hits = anyWord;
        allWords = false;
      }
    }
    var results = hits.map(function (hit) {
      return {
        doc: docs[hit.id],
        score: hit.score,
        match: hit.match,
        terms: Object.keys(hit.match),
        complete: complete[hit.id] === true
      };
    });
    rewardPhrase(results, queryTerms, tokenize);
    results.sort(function (a, b) {
      return (b.complete - a.complete) || (isHomeSection(a.doc) - isHomeSection(b.doc)) ||
        (b.score - a.score) || (a.doc.id - b.doc.id);
    });
    return {
      results: results,
      allWords: allWords,
      complete: Object.keys(complete).length,
      queryTerms: queryTerms
    };
  }

  // A full stop after one of these does not end a sentence.
  var ABBREVIATION = /(?:^|[\s(])(?:e\.g|i\.e|al|cf|vs|fig|figs|eq|eqs|dr|prof|mr|mrs|ms|st|no|vol|pp|ed|eds|approx|ca|[a-z])$/i;
  var SENTENCE_END = /[.!?]+["'\u2019\u201d)\]]*\s+(?=["'\u2018\u201c(\[]?[A-Z0-9\u00c0-\u00dd])/g;
  var SNIPPET_LENGTH = 220;

  // The sentence around a position, within its line (the text has a line break
  // at the end of each paragraph, heading, list item or table cell).
  function sentenceAround(text, pos) {
    var lineStart = text.lastIndexOf("\n", pos - 1) + 1;
    var lineEnd = text.indexOf("\n", pos);
    if (lineEnd < 0) lineEnd = text.length;
    var line = text.slice(lineStart, lineEnd);
    var start = 0;
    var end = line.length;
    var m;
    SENTENCE_END.lastIndex = 0;
    while ((m = SENTENCE_END.exec(line))) {
      if (ABBREVIATION.test(line.slice(Math.max(0, m.index - 8), m.index))) continue;
      var next = m.index + m[0].length;
      if (next <= pos - lineStart) {
        start = next;
      } else {
        end = m.index + m[0].replace(/\s+$/, "").length;
        break;
      }
    }
    return { start: lineStart + start, end: lineStart + end };
  }

  // Strips accents without changing the length of the text, so that positions
  // found in the copy hold in the original.
  function foldAccents(text) {
    return text.replace(/[^\u0000-\u007f]/g, function (ch) {
      var base = ch.normalize ? ch.normalize("NFD") : ch;
      return base.length > 1 && base.charCodeAt(0) < 0x7f ? base[0] : ch;
    });
  }

  function escapeRegExp(s) {
    return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  }

  // Any of the words, standing as a whole word.
  function wordPattern(terms) {
    return new RegExp("(^|[^0-9A-Za-z\\u00c0-\\u024f])(" + terms.map(escapeRegExp).join("|") +
      ")(?=[^0-9A-Za-z\\u00c0-\\u024f]|$)", "gi");
  }

  // A text fragment (#:~:text=) that takes the browser to the snippet and
  // highlights it: its first and last words, or all of it if it is short. Text in
  // a tab that does not open first is reached through the tab's id, which opens it
  // (summary-tabs.html) and is where the browser goes if the text is not found.
  // A short snippet that ends a line may be (the end of) a heading, which a long
  // post also lists in its contents at the top (static/js/section-links.js). The
  // browser goes to the first match, so the heading is asked for first, by the '#'
  // link that follows it there, and the snippet alone after that.
  function textFragment(snippet, id, endsLine) {
    var encode = function (s) {
      return encodeURIComponent(s).replace(/-/g, "%2D");
    };
    var words = snippet.split(/\s+/).filter(Boolean);
    if (words.length <= 10) {
      var text = encode(words.join(" "));
      return "#" + (id || "") + ":~:text=" + (endsLine && !id ? text + ",-%23&text=" + text : text);
    }
    return "#" + (id || "") + ":~:text=" + encode(words.slice(0, 5).join(" ")) + "," +
      encode(words.slice(-5).join(" "));
  }

  // The sentence to show under a result, or null to show the summary: null when
  // every word the result matched is in its title or summary, or when those that
  // are not are found only in its topics. Otherwise the sentence of the text that
  // holds the most of those words (then of the others), shortened around the
  // first of them if it is long.
  function matchedSentence(result, queryTerms) {
    var text = result.doc.full;
    var folded = result.doc.folded;
    var groups = groupTerms(queryTerms, result.match);
    var needed = groups.filter(function (g) {
      return !g.inHead && g.inText.length;
    });
    if (!needed.length) return null;
    var others = groups.filter(function (g) {
      return needed.indexOf(g) < 0 && g.inText.length;
    });
    var present = function (from, to, set) {
      var piece = folded.slice(from, to);
      return set.filter(function (g) {
        return wordPattern(g.inText).test(piece);
      }).length;
    };
    var find = wordPattern([].concat.apply([], needed.map(function (g) { return g.inText; })));
    var full = needed.length * 10 + others.length;
    var best = null;
    var seen = {};
    var m;
    for (var tries = 0; tries < 60 && (m = find.exec(folded)); tries++) {
      var pos = m.index + m[1].length;
      var s = sentenceAround(text, pos);
      if (seen[s.start]) continue;
      seen[s.start] = true;
      var score = present(s.start, s.end, needed) * 10 + present(s.start, s.end, others);
      if (!best || score > best.score) best = { start: s.start, end: s.end, pos: pos, score: score };
      if (score === full) break;
    }
    return best ? makeSnippet(result.doc, best) : null;
  }

  function makeSnippet(doc, best) {
    var text = doc.full;
    var start = best.start;
    var end = best.end;
    if (end - start > SNIPPET_LENGTH) {
      start = Math.max(start, best.pos - 80);
      if (start > best.start) {
        var space = text.indexOf(" ", start);
        start = space >= 0 && space < best.pos ? space + 1 : best.pos;
      }
      end = Math.min(best.end, start + SNIPPET_LENGTH);
      if (end < best.end) end = Math.max(text.lastIndexOf(" ", end), best.pos + 1);
    }
    var excerpt = text.slice(start, end);
    var snippet = excerpt.trim();
    var tab = doc.parts.filter(function (part) {
      return part.start <= best.start;
    }).pop();
    var endsLine = end === best.end && (end >= text.length || text[end] === "\n");
    return {
      text: snippet,
      offset: start + excerpt.indexOf(snippet),
      cutStart: start > best.start,
      cutEnd: end < best.end,
      fragment: textFragment(snippet, tab && tab.id, endsLine)
    };
  }

  var core = {
    createIndex: createIndex,
    addDocuments: addDocuments,
    addResponse: addResponse,
    search: search,
    matchedSentence: matchedSentence
  };

  if (typeof module === "object" && module && module.exports) {
    module.exports = core;
    return;
  }

  /* -------------------------------------------------------------------------
   * The search overlay.
   * ------------------------------------------------------------------------- */

  if (typeof window.jQuery !== "function" || typeof window.MiniSearch !== "function" ||
      typeof search_config === "undefined") {
    return;
  }
  var $ = window.jQuery;
  var MiniSearch = window.MiniSearch;
  var $query = $("#search-query");

  // Results shown before the 'Show all' button, and how many more may follow
  // without one, as in the long-table preview (static/js/table-preview.js).
  var SHOWN = 10;
  var MARGIN = 5;
  var FALLBACK_NOTE = "No page contains every word, so these contain some of them.";
  var SECTIONS_NOTE = "Only home-page sections contain every word, so pages with some of them follow.";

  // Get query from URI.
  function getSearchQuery(name) {
    return new URLSearchParams(location.search).get(name) || "";
  }

  // Set query in URI without reloading the page.
  function updateURL(url) {
    if (history.replaceState) {
      window.history.replaceState(window.history.state, "", url);
    }
  }

  function escapeHTML(s) {
    return String(s).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  }

  function splitsSurrogatePair(text, index) {
    return /[\ud800-\udbff]/.test(text.charAt(index - 1)) && /[\udc00-\udfff]/.test(text.charAt(index));
  }

  // Mark the part of the match visible in this field or excerpt.
  function markMatch(text, match, offset) {
    var start = Math.max(0, match.start - offset);
    var end = Math.min(text.length, match.start + match.length - offset);
    if (end <= start) return escapeHTML(text);
    if (splitsSurrogatePair(text, start)) start--;
    if (splitsSurrogatePair(text, end)) end++;
    return escapeHTML(text.slice(0, start)) + "<mark>" + escapeHTML(text.slice(start, end)) +
      "</mark>" + escapeHTML(text.slice(end));
  }

  // Fills the placeholders of the form `{{x}}`. A function as the replacement
  // keeps a `$` in the data from being read as a pattern.
  function render(template, data) {
    Object.keys(data).forEach(function (key) {
      template = template.replace(new RegExp("\\{\\{\\s*" + key + "\\s*\\}\\}", "g"), function () {
        return data[key];
      });
    });
    return template;
  }

  function typeLabel(doc) {
    if (isHomeSection(doc)) return "Section on home page";
    var key = doc.section || "";
    if (key in content_type) key = content_type[key];
    return key.replace(/-/g, " ");
  }

  // The words a result matched are marked wherever they stand as whole words.
  var MARK_OPTIONS = {
    separateWordSearch: false,
    accuracy: {
      value: "exactly",
      limiters: ",.;:!?()[]{}'\"\u2018\u2019\u201c\u201d-\u2013\u2014/\\_*+=<>|&%#@~`^$".split("")
    }
  };

  function appendResults(results, from, to, queryTerms) {
    var template = $("#search-hit-template").html();
    var html = [];
    for (var key = from; key < to; key++) {
      var result = results[key];
      var doc = result.doc;
      var match = result.regexMatch;
      var summary = doc.summary || "";
      var snippet = match && match.field === 1 ? markMatch(summary, match, 0) : escapeHTML(summary);
      var sentence = null;
      if (!isHomeSection(doc)) {
        if (match && match.field === 3 && match.length) {
          var bounds = sentenceAround(doc.full, match.start);
          bounds.pos = match.start;
          sentence = makeSnippet(doc, bounds);
        } else {
          sentence = matchedSentence(result, queryTerms);
        }
      }
      if (sentence) {
        var markedSentence = match && match.field === 3 ? markMatch(sentence.text, match, sentence.offset) : escapeHTML(sentence.text);
        snippet = (sentence.cutStart ? "\u2026 " : "") +
          '<a class="search-hit-sentence" href="' + escapeHTML(doc.relpermalink + sentence.fragment) + '">' +
          markedSentence + "</a>" + (sentence.cutEnd ? " \u2026" : "");
      }
      html.push(render(template, {
        key: key,
        title: match && match.field === 0 ? markMatch(doc.title, match, 0) : escapeHTML(doc.title),
        type: escapeHTML(typeLabel(doc)),
        relpermalink: escapeHTML(doc.relpermalink),
        snippet: snippet
      }));
    }
    $("#search-hits").append(html.join(""));
    for (key = from; key < to; key++) {
      if (results[key].terms.length) $("#summary-" + key).mark(results[key].terms, MARK_OPTIONS);
    }
  }

  // The results on display, kept for the 'Show all' button.
  var current = null;

  function showResults(found, query) {
    var results = found.results;
    var $hits = $("#search-hits").attr("data-search-query", query);
    var status;
    var shown = results.length - SHOWN > MARGIN ? SHOWN : results.length;
    current = { query: query, found: found, shown: shown };
    if (!results.length) {
      $hits.append('<div class="search-no-results">' + i18n.no_results + "</div>");
      status = i18n.no_results;
    } else {
      var count = results.length === 1 ? "1 result found" : results.length + " " + i18n.results;
      var note = found.allWords ? "" : found.complete ? SECTIONS_NOTE : FALLBACK_NOTE;
      if (note) $hits.append('<p class="search-fallback">' + note + "</p>");
      $hits.append('<h3 class="mt-0">' + count + "</h3>");
      status = note ? note + " " + count : count;
      appendResults(results, 0, shown, found.queryTerms);
      if (shown < results.length) {
        $hits.append('<div class="search-show-all"><button type="button" class="table-preview-toggle">Show all ' +
          results.length + " results</button></div>");
      }
    }
    // The same message for screen readers, in the status element beside the results.
    $("#search-status").text(status);
  }

  var regexRequest = null;

  function cancelRegexSearch() {
    if (!regexRequest) return;
    var task = regexRequest;
    regexRequest = null;
    task.cancel();
  }

  function regexPattern(query) {
    return window.siteRegex ? window.siteRegex.parse(query) : null;
  }

  // Both the live search and a restored Show all button use this dispatch.
  function displayResults(query, afterDisplay) {
    cancelRegexSearch();
    $query.removeAttr("aria-invalid");
    var pattern = regexPattern(query);
    if (pattern && !document.body.classList.contains("searching")) return;
    var $hits = $("#search-hits");
    var display = function (found) {
      $hits.empty();
      showResults(found, query);
      if (afterDisplay) afterDisplay();
    };
    if (!pattern) {
      display(search(index, docs, query, MiniSearch));
      return;
    }

    var rows = docs.map(function (doc) {
      return [doc.title || "", doc.summary || "", (doc.tags || []).concat(doc.categories || []).join(" "), doc.full];
    });
    $hits.empty();
    $("#search-status").empty();
    var task = window.siteRegex.run(pattern, rows);
    regexRequest = task;
    var finish = function () {
      if (regexRequest !== task) return false;
      regexRequest = null;
      return $query.val() === query && document.body.classList.contains("searching");
    };
    task.promise.then(function (matches) {
      if (!finish()) return;
      var results = matches.map(function (hit) {
        return {
          doc: docs[hit.row],
          regexMatch: hit,
          terms: []
        };
      });
      results.sort(function (a, b) {
        return (a.regexMatch.field - b.regexMatch.field) || (isHomeSection(a.doc) - isHomeSection(b.doc)) || (a.doc.id - b.doc.id);
      });
      display({ results: results, allWords: true, queryTerms: [] });
    }, function (error) {
      if (!finish() || error.name === "AbortError") return;
      current = null;
      if (error.name === "SyntaxError") $query.attr("aria-invalid", "true");
      $hits.empty().attr("data-search-query", query).append($("<div>").addClass("search-no-results").text(error.message));
      $("#search-status").text(error.message);
    });
  }

  // The button is handled from the document because layouts/partials/custom_head.html
  // keeps the last results and puts them back when the overlay is opened again,
  // perhaps on another page; those are searched again before the rest is added.
  // The button goes, and the first result it brought takes the focus.
  $(document).on("click.searchresults", "#search-hits .search-show-all button", function () {
    var appendRemaining = function () {
      var results = current.found.results;
      var from = current.shown;
      $("#search-hits .search-show-all").remove();
      appendResults(results, from, results.length, current.found.queryTerms);
      current.shown = results.length;
      $("#summary-" + from + " a").first().focus();
    };
    var reveal = function () {
      var query = $query.val();
      if (!current || current.query !== query) displayResults(query, appendRemaining);
      else appendRemaining();
    };
    if (ready()) reveal();
    else whenReady().then(reveal, function () {});
  });

  // Pre-process new search query.
  function initSearch(force) {
    if (composingQuery) return;
    var query = $query.val();

    // If query deleted or empty, clear results immediately and update URL.
    if (query.length < 1) {
      $("#search-hits").empty();
      $("#search-status").empty();
      var url = new URL(window.location.href);
      if (url.searchParams.has("q")) {
        url.searchParams.delete("q");
        updateURL(url.href);
      }
      return;
    }

    // Check for timer event (enter key not pressed) and query less than minimum length required.
    if (!force && query.length < search_config.minLength) {
      $("#search-hits").empty();
      $("#search-status").empty();
      return;
    }

    // A key that leaves the query as it was, such as Shift+Tab back to the box,
    // keeps the results, with any that 'Show all' added, and the focus with them.
    if (!force && current && current.query === query && $("#search-hits").children().length) {
      return;
    }

    displayResults(query);

    // A query typed just before the overlay closed can still be searched
    // afterwards, when the index arrives, and by then toggleSearchDialog() has
    // taken the query out of the URL. Only an open overlay puts it back.
    if (!$("body").hasClass("searching")) {
      return;
    }
    var urlWithQuery = new URL(window.location.href);
    urlWithQuery.searchParams.set("q", query);
    updateURL(urlWithQuery.href);
  }

  // A result is a plain link. A click that asks for a new tab or window (Ctrl, Cmd,
  // Shift or Alt held, or a button other than the first) is left to the browser,
  // and the overlay stays open. Any other click closes the overlay, which also
  // takes the query out of the address, so that going back returns to the page
  // without it. A link to a section of the home page, from the home page, then
  // waits for the overlay to close before it scrolls; any other link is followed
  // by the browser itself, which is what lets a text fragment take effect.
  $(document).on("click.searchresults", "#search-hits a", function (e) {
    if (e.button !== 0 || e.ctrlKey || e.metaKey || e.shiftKey || e.altKey) return;
    var url = new URL(this.href, window.location.href);
    var isHome = function (path) {
      return path === "/" || path === "/index.html";
    };
    $(document).trigger($.Event("keydown", { which: 27 }));
    if (url.hash && url.origin === window.location.origin && isHome(url.pathname) &&
        isHome(window.location.pathname)) {
      e.preventDefault();
      setTimeout(function () {
        window.location.assign("/" + url.hash);
      }, 150);
    }
  });

  // Gives way to the browser between slices of indexing. A nested setTimeout waits
  // at least 4 ms, which over some hundreds of slices on a slow phone adds a second
  // or more; a message posted to a channel comes back as soon as the browser is free.
  var pause = (function () {
    if (typeof MessageChannel !== "function") {
      return function () {
        return new Promise(function (resolve) {
          setTimeout(resolve, 0);
        });
      };
    }
    var channel = new MessageChannel();
    var waiting = [];
    channel.port1.onmessage = function () {
      waiting.shift()();
    };
    return function () {
      return new Promise(function (resolve) {
        waiting.push(resolve);
        channel.port2.postMessage(0);
      });
    };
  })();

  // The text is fetched when it is first needed rather than with every page: when
  // a search control is pressed or rested on, when the overlay opens, when the
  // page arrives with a query in its URL or when a query is typed. A failed
  // download is forgotten, so that the next attempt makes a fresh one.
  var index = null;
  var docs = null;
  var request = null;
  // From when the index is ready until every page's words are listed, the
  // promise that they will be.
  var phrased = null;

  var load = function () {
    if (!request) {
      request = fetch(search_config.textURL)
        .then(function (response) {
          if (!response.ok) throw new Error("Search text: HTTP " + response.status);
          var built = createIndex(MiniSearch);
          return addResponse(built, response, pause).then(function (data) {
            docs = data;
            index = built;
            // Should listing fail, rewardPhrase() lists the words a search needs.
            var done = function () {
              phrased = null;
            };
            phrased = addPhrases(data, MiniSearch.getDefault("tokenize"), pause).then(done, done);
          });
        });
      request.catch(function () {
        request = null;
      });
    }
    return request;
  };

  // A query can be searched once the index is ready and, if it has several words,
  // once every page's words are listed as well, so that rewardPhrase() does not
  // list them in one long task. ready() says whether the query in the box can be
  // searched now; whenReady() resolves when it, or `query`, can.
  var several = function (query) {
    return !regexPattern(query) && MiniSearch.getDefault("tokenize")(query).filter(Boolean).length > 1;
  };
  var ready = function () {
    return index !== null && !(phrased && several($("#search-query").val()));
  };
  var whenReady = function (query) {
    return load().then(function () {
      return phrased && several(query === undefined ? $("#search-query").val() : query) ? phrased : null;
    });
  };

  // A query typed while the index is still on its way is searched once it
  // arrives. Only the latest request is kept, since initSearch() reads the
  // query from the box at that point.
  var searchPending = false;
  var pendingForce = false;
  var runSearch = function (force) {
    if (ready()) {
      initSearch(force);
      return;
    }
    pendingForce = force;
    if (searchPending) return;
    searchPending = true;
    whenReady().then(
      function () {
        searchPending = false;
        initSearch(pendingForce);
      },
      function () {
        searchPending = false;
      }
    );
  };

  // Every control that opens the overlay adds the `searching` class to <body>
  // (see manageSearchOverlayFocus in academic.js), so watching for that class
  // starts the download whichever of them was used, before a key is typed.
  if (window.MutationObserver) {
    var wasOpen = document.body.classList.contains("searching");
    var overlayWatcher = new MutationObserver(function () {
      var open = document.body.classList.contains("searching");
      if (open === wasOpen) return;
      wasOpen = open;
      if (!open) {
        cancelRegexSearch();
        return;
      }
      if (!index) load().catch(function () {});
      // Closing may interrupt a pattern before it replaces the previous results.
      var query = $query.val();
      var $hits = $("#search-hits");
      if (!regexRequest && regexPattern(query) &&
        (!$hits.children().length || $hits.attr("data-search-query") !== query)) runSearch(false);
    });
    overlayWatcher.observe(document.body, { attributes: true, attributeFilter: ["class"] });
  }

  // A finger or button pressed on a search control, or a pointer or the keyboard
  // focus resting on one for 100 ms, starts the download before the click opens
  // the overlay: on a slow phone the press comes some hundreds of milliseconds
  // sooner. A pointer or focus that only passes over the control downloads nothing.
  var hoverTimer = null;
  var prefetch = function () {
    if (!index) load().catch(function () {});
  };
  $(document)
    .on("pointerdown.searchprefetch touchstart.searchprefetch", ".js-search-trigger", prefetch)
    .on("mouseenter.searchprefetch focusin.searchprefetch", ".js-search-trigger", function () {
      if (hoverTimer) return;
      hoverTimer = setTimeout(function () {
        hoverTimer = null;
        prefetch();
      }, 100);
    })
    .on("mouseleave.searchprefetch focusout.searchprefetch", ".js-search-trigger", function (e) {
      // The navbar link, which custom_head.html makes a trigger, holds an icon and
      // a label that are triggers too.
      if ($(e.relatedTarget).closest(".js-search-trigger").length) return;
      clearTimeout(hoverTimer);
      hoverTimer = null;
    });

  // On page load, check for search query in URL.
  var initialQuery = getSearchQuery("q");
  if (initialQuery) {
    whenReady(initialQuery).then(function () {
      // A reader may edit or close search while the index is downloading.
      if (!initialQuery || getSearchQuery("q") !== initialQuery) return;
      $("body").addClass("searching");
      $(".search-results")
        .css({ opacity: 0, visibility: "visible" })
        .animate({ opacity: 1 }, 200);
      $("#search-query").val(initialQuery);
      $("#search-query").focus();
      initSearch(true);
    }, function () {});
  }

  var composingQuery = false;
  var searchTimer;

  function queueSearch() {
    clearTimeout(searchTimer);
    cancelRegexSearch();
    $query.removeAttr("aria-invalid");
    if (!$query.val()) {
      initSearch(false);
      return;
    }
    searchTimer = setTimeout(function () { runSearch(false); }, 250);
  }

  // Listen after the input's persistence handler has seen the edit. Restoring a
  // saved search already restores its results and does not require a new search.
  $(document)
    .on("input.searchquery", "#search-query", function (e) {
      var originalEvent = e.originalEvent;
      if (!originalEvent || !originalEvent.isTrusted) return;
      initialQuery = "";
      if (!originalEvent.isComposing && !composingQuery) {
        queueSearch();
      }
    })
    .on("compositionstart.searchquery", "#search-query", function (e) {
      if (e.originalEvent && e.originalEvent.isTrusted) initialQuery = "";
      composingQuery = true;
      clearTimeout(searchTimer);
      cancelRegexSearch();
    })
    .on("compositionend.searchquery", "#search-query", function () {
      composingQuery = false;
      queueSearch();
    })
    .on("keydown.searchquery", "#search-query", function (e) {
      if (composingQuery || (e.originalEvent && e.originalEvent.isComposing) || e.which === 229) return;
      if (e.key === "Escape") {
        // The overlay closes on Escape. Keep the browser from also clearing the field.
        e.preventDefault();
        return;
      }
      if (e.key !== "Enter") return;
      clearTimeout(searchTimer);
      if (this.value) runSearch(true);
    });
})();
