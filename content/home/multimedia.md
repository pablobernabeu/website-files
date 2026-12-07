+++
# A Demo section created with the Blank widget.
# Any elements can be added in the body: https://sourcethemes.com/academic/docs/writing-markdown-latex/
# Add more sections by duplicating this file and customizing to your requirements.

widget = "blank"  # See https://sourcethemes.com/academic/docs/page-builder/
headless = true  # This file represents a page section.
active = true  # Activate this widget? true/false
weight = 150  # Order that this section will appear.

title = "Videos and Podcasts"
subtitle = "Not the most riveting channel on <a href='https://www.youtube.com/@pablo-bernabeu/videos'><b>YouTube</b></a>, much less on <a href='https://open.spotify.com/show/4QXENVjprdaGkTvOexGvD3'><b>Spotify</b></a>, <a href='https://podcasts.apple.com/us/podcast/codex-mentis-science-and-technology-to-study-cognition/id1837010092'><b>Apple Podcasts</b></a>, <a href='https://www.audible.co.uk/podcast/Codex-Mentis-Science-and-technology-to-study-cognition/B0GNJC33DW'><b>Audible</b></a> or <a href='https://www.ivoox.com/en/podcast-codex-mentis-science-and-tech-to-study-cognition_sq_f12741704_1.html'><b>iVoox</b></a>."

[design]
# Choose how many columns the section has. Valid values: 1 or 2.
columns = "1"

[design.background]
# Apply a background color, gradient, or image.
#   Uncomment (by removing `#`) an option to apply it.
#   Choose a light or dark text color by setting `text_color_light`.
#   Any HTML color name or Hex value is valid.

# Background color.
# color = "navy"

# Background gradient.
# gradient_start = "DeepSkyBlue"
# gradient_end = "SkyBlue"

# Background image.
# image = "headers/bubbles-wide.jpg"  # Name of image in `static/img/`.
# image_darken = 0.6  # Darken the image? Range 0-1 where 0 is transparent and 1 is opaque.
# image_size = "cover"  #  Options are `cover` (default), `contain`, or `actual` size.
# image_position = "center"  # Options include `left`, `center` (default), or `right`.
# image_parallax = true  # Use a fun parallax-like fixed background effect? true/false

# Text color (true=light or false=dark).
text_color_light = false

[design.spacing]
# Customize the section spacing. Order is top, right, bottom, left.
padding = ["100px", "0", "100px", "0"]

[advanced]
# Custom CSS. 
css_style = ""

# CSS class.
css_class = ""
+++


<div style = "margin-bottom: 3%;"></div>

<button id="toggle-all-summaries" style="padding: 8px 16px; margin-bottom: 1rem; background-color: #047857; color: #ffffff; border: 1px solid #065f46; border-radius: 4px; cursor: pointer; font-size: 0.9em; transition: all 0.2s ease;">
  <i class="fas fa-chevron-down"></i>&nbsp;Expand all video descriptions
</button>

<script>
document.addEventListener('DOMContentLoaded', function() {
  const toggleButton = document.getElementById('toggle-all-summaries');
  const summaries = document.querySelectorAll('#multimedia .multimedia-summary');
  
  // On hover the site-wide button:hover rule gives the button a pale green fill
  // on the light theme, so the label turns black there.
  toggleButton.addEventListener('mouseenter', function() {
    const isDark = document.body.classList.contains('dark');
    this.style.color = isDark ? '#ffffff' : '#000000';
  });
  
  toggleButton.addEventListener('mouseleave', function() {
    this.style.color = '#ffffff';
  });
  
  toggleButton.addEventListener('click', function() {
    const isExpanding = this.innerHTML.includes('Expand');
    
    summaries.forEach(summary => {
      if (isExpanding) {
        summary.classList.add('is-expanded');
      } else {
        summary.classList.remove('is-expanded');
      }
    });
    
    this.innerHTML = isExpanding ? '<i class="fas fa-chevron-up"></i>&nbsp;Collapse all video descriptions' : '<i class="fas fa-chevron-down"></i>&nbsp;Expand all video descriptions';
  });

  // The alternating backgrounds come from the .multimedia-entry wrappers written
  // around each entry below. They used to be added here, but moving an iframe
  // in the document makes the browser load it at once, so all the videos were
  // downloaded with the page despite loading="lazy".
});

// Each video below is a link to YouTube that shows a thumbnail kept on this
// site, so the page does not contact YouTube until a video is played. Pressing
// the link, by click or with Enter, puts the player in its place and starts
// it. A click meant to open a new tab or window is left to the browser, and the
// Lancaster talk, whose channel does not allow it to be embedded, stays a link.
document.addEventListener('click', function(event) {
  const link = event.target.closest('#multimedia a.video-placeholder:not(.video-placeholder-external)');
  if (!link || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) {
    return;
  }
  const id = new URL(link.href).searchParams.get('v');
  if (!id) {
    return;
  }
  event.preventDefault();
  const player = document.createElement('iframe');
  player.src = 'https://www.youtube-nocookie.com/embed/' + encodeURIComponent(id) + '?autoplay=1';
  player.title = (link.getAttribute('aria-label') || 'Play video: YouTube').replace(/^Play video: /, 'Video: ');
  player.style.cssText = link.style.cssText;
  player.style.border = '0';
  player.setAttribute('allow', 'autoplay; encrypted-media; picture-in-picture; fullscreen');
  player.setAttribute('allowfullscreen', '');
  player.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
  link.replaceWith(player);
  player.focus();
});
</script>


<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2026 ·</span>&nbsp; Unlock the Lab: Your guide to reading science like a scientist

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

In this episode of Codex Mentis, we explore the underlying machinery of scientific truth to understand how research reaches the public and why a healthy dose of scepticism is vital for its evaluation. The conversation begins with an overview of Dr Pablo Bernabeu's interactive web application which uses a unique peer-anchored design to help users calibrate their judgements by predicting community standards across forty-eight fictional research scenarios. We discuss how this tool trains participants to identify critical red flags such as predatory publishing models, underpowered sample sizes and overblown conclusions that often mask mundane data behind sensationalised media narratives. Transitioning to real-world research integrity, the episode reviews a systematic meta-analysis quantifying the prevalence of misconduct and explores the pervasive culture of silence revealed by the stark discrepancy between those admitting to questionable research practices and those witnessing them in colleagues. We examine granular behaviours like hypothesising after results are known (HARKing) and salami publication before explaining the randomised response technique which is a mathematical method used in large-scale surveys to elicit honest answers about sensitive misconduct. The discussion also addresses qualitative findings that characterise academia as a 'bad barrel' where systemic 'publish or perish' pressures and an over-reliance on journal impact factors actively discourage the publication of valid negative results. Finally, we analyse a massive quantitative study of over forty-one million papers revealing a structural paradox where artificial intelligence tools accelerate individual careers and impact while simultaneously contracting the collective focus of science by automating established centres of knowledge rather than exploring unknown frontiers.

Further details on the app and the workshop are available at https://pablobernabeu.github.io/software/unlock-the-lab.

#### References (in order of appearance)

<div style="padding-left: 2em; text-indent: -2em;">

Bernabeu, P. (2026). *Unlock the Lab: Your guide to reading science like a scientist* (Version 1.0.0) [Computer software]. Zenodo. https://doi.org/10.5281/zenodo.19153149

Xie, Y., Wang, K., & Kong, Y. (2021). Prevalence of research misconduct and questionable research practices: A systematic review and meta-analysis. *Science and Engineering Ethics*, *27*(4), Article 41. https://doi.org/10.1007/s11948-021-00314-9

Larsson, T., Plonsky, L., Sterling, S., Kytö, M., Yaw, K., & Wood, M. (2023). On the frequency, prevalence, and perceived severity of questionable research practices. *Research Methods in Applied Linguistics*, *2*(3), Article 100064. https://doi.org/10.1016/j.rmal.2023.100064

Gopalakrishna, G., ter Riet, G., Vink, G., Stoop, I., Wicherts, J. M., & Bouter, L. M. (2022). Prevalence of questionable research practices, research misconduct and their potential explanatory factors: A survey among academic researchers in The Netherlands. *PLOS ONE*, *17*(2), Article e0263023. https://doi.org/10.1371/journal.pone.0263023

Bruton, S. V., Medlin, M., Brown, M., & Sacco, D. F. (2020). Personal motivations and systemic incentives: Scientists on questionable research practices. *Science and Engineering Ethics*, *26*(3), 1531–1547. https://doi.org/10.1007/s11948-020-00182-9

Hao, Q., Xu, F., Li, Y., & Evans, J. (2026). Artificial intelligence tools expand scientists' impact but contract science's focus. *Nature*, *649*(8099), 1237–1243. https://doi.org/10.1038/s41586-025-09922-y

</div>

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=kvkKu_a7fZI" aria-label="Play video: Unlock the Lab: Your guide to reading science like a scientist" style="position:absolute; top:0; left:2.5%; width:95%; height:95%;"><img src="/img/videos/kvkKu_a7fZI.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2026 ·</span>&nbsp; Modality switch effects: The brain friction of switching senses

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

This episode explores whether the human mind functions as an abstract symbol processor or a physical simulator deeply rooted in bodily experience. We delve into the 'modality switch effect', a phenomenon where shifting from one sensory modality to another, such as from sound to sight, incurs a measurable cognitive penalty. Foundational research initially showed that people are consistently slower when verifying properties of concepts across different senses, suggesting the brain must physically reconfigure its neural resources to understand language. However, later studies proposed that our brains might be efficient rather than thorough, often relying on 'quick and fuzzy' linguistic shortcuts before booting up heavy sensory simulations. New evidence from event-related potential studies shows that the switch effect occurs as early as 160 milliseconds after seeing a word, reinforcing the idea that grounding is a fundamental part of accessing meaning. We also discuss findings that suggest that even second languages, typically learned in abstract classroom settings, can recruit the body's native sensory systems. Furthermore, the latest research indicates that these perceptual simulations are so automatic they activate even during 'shallow' tasks where participants are not explicitly trying to process word meaning. Finally, we consider what this means for a world increasingly dominated by flat screens and artificial intelligence, questioning if a lack of physical interaction might lead to a shallowing of human thought.

#### References (in order of appearance)

<div style="padding-left: 2em; text-indent: -2em;">

Pecher, D., Zeelenberg, R., & Barsalou, L. W. (2003). Verifying different-modality properties for concepts produces switching costs. *Psychological Science*, *14*(2), 119–124. https://doi.org/10.1111/1467-9280.t01-1-01429

Louwerse, M., & Connell, L. (2011). A taste of words: Linguistic context and perceptual simulation predict the modality of words. *Cognitive Science*, *35*(2), 381–398. https://doi.org/10.1111/j.1551-6709.2010.01157.x

Collins, J., Pecher, D., Zeelenberg, R., & Coulson, S. (2011). Modality switching in a property verification task: An ERP study of what happens when candles flicker after high heels click. *Frontiers in Psychology*, *2*, Article 10. https://doi.org/10.3389/fpsyg.2011.00010

Hald, L. A., Marshall, J.-A., Janssen, D. P., & Garnham, A. (2011). Switching modalities in a sentence verification task: ERP evidence for embodied language processing. *Frontiers in Psychology*, *2*, Article 45. https://doi.org/10.3389/fpsyg.2011.00045

Bernabeu, P., Willems, R. M., & Louwerse, M. M. (2017). Modality switch effects emerge early and increase throughout conceptual processing: Evidence from ERPs. In G. Gunzelmann, A. Howes, T. Tenbrink, & E. J. Davelaar (Eds.), *Proceedings of the 39th Annual Conference of the Cognitive Science Society* (pp. 1629–1634). Austin, TX: Cognitive Science Society. https://doi.org/10.31234/osf.io/a5pcz

Platonova, O., & Miklashevsky, A. (2025). Warm and fuzzy: Perceptual semantics can be activated even during shallow lexical processing. *Journal of Experimental Psychology: Learning, Memory, and Cognition*, *51*(9), 1471–1496. https://doi.org/10.1037/xlm0001429

Wentura, D., Shi, E., & Degner, J. (2024). Examining modal and amodal language processing in proficient bilinguals: Evidence from the modality-switch paradigm. *Frontiers in Human Neuroscience*, *18*, Article 1426093. https://doi.org/10.3389/fnhum.2024.1426093

</div>

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=for6EvX5wDE" aria-label="Play video: Modality switch effects: The brain friction of switching senses" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/for6EvX5wDE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2026 ·</span>&nbsp; The dead salmon problem: Multiple tests, minimality and data driven alternatives

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

In 2009, a deceased Atlantic salmon was placed inside a functional magnetic resonance imaging scanner to test its calibration parameters. Although the subject was undeniably dead, the standard statistical software produced results suggesting the fish was actively contemplating human emotions. This bizarre outcome highlights a systemic fragility in modern science known as the multiple tests trap, where conducting thousands of tests without adjustment guarantees that random noise will eventually look like a discovery. Just as flipping a coin enough times will inevitably produce a streak of ten heads, asking too many questions of a large dataset ensures that a researcher will find significant results purely by luck.

Escaping this trap requires rigorous pre-planning and methodological self-restraint to avoid the statistical cheating known as hypothesising after the results are known. While the classical Bonferroni correction acts as a 'sledgehammer' by dividing the significance threshold by the total number of tests, more sensitive sequential procedures like the Holm-Bonferroni method offer a more refined approach. Modern researchers often prefer sophisticated data-driven strategies such as permutation testing, which shuffles experimental labels thousands of times to build a custom noise map specific to the dataset rather than relying on broad theoretical assumptions.

Choosing between the precise spatial localisation of maximum t-statistic testing and the sensitive yet fuzzy cluster-based methods reveals that statistical truth is often a philosophical judgement call. Ultimately, the decision of how to define a family of tests depends on the logical structure of a scientific claim and the intent of the investigator. By embracing the principle of test minimality, researchers can move beyond mere p-value adjustments and toward a more robust, transparent and honest scientific practice.

#### References

<div style="padding-left: 2em; text-indent: -2em;">

Benjamini, Y., & Hochberg, Y. (1995). Controlling the false discovery rate: A practical and powerful approach to multiple testing. *Journal of the Royal Statistical Society: Series B (Methodological)*, *57*(1), 289–300. https://doi.org/10.1111/j.2517-6161.1995.tb02031.x

Bennett, C. M., Miller, M. B., & Wolford, G. L. (2009). Neural correlates of interspecies perspective taking in the post-mortem Atlantic salmon: An argument for multiple comparisons correction. *NeuroImage*, *47*(Suppl 1), S125. https://doi.org/10.1016/S1053-8119(09)71202-9

Cumming, G. (2014). The new statistics: Why and how. *Psychological Science*, *25*(1), 7–29. https://doi.org/10.1177/0956797613504966

Frane, A. V. (2021). Experiment-wise type I error control: A focus on 2 × 2 designs. *Advances in Methods and Practices in Psychological Science*, *4*(1), 2515245920985137. https://doi.org/10.1177/2515245920985137

García-Pérez, M. A. (2023). Use and misuse of corrections for multiple testing. *Methods in Psychology*, *8*, 100120. https://doi.org/10.1016/j.metip.2023.100120

Groppe, D. M., Urbach, T. P., & Kutas, M. (2011). Mass univariate analysis of event‐related brain potentials/fields I: A critical tutorial review. *Psychophysiology*, *48*(12), 1711–1725. https://doi.org/10.1111/j.1469-8986.2011.01273.x

Holm, S. (1979). A simple sequentially rejective multiple test procedure. *Scandinavian Journal of Statistics*, *6*(2), 65–70. https://www.jstor.org/stable/4615733

Rubin, M. (2021). When to adjust alpha during multiple testing: A consideration of disjunction, conjunction, and individual testing. *Synthese*, *199*(3–4), 10969–11000. https://doi.org/10.1007/s11229-021-03276-4

</div>

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=v5OF4qziTaE" aria-label="Play video: The dead salmon problem: Multiple tests, minimality and data driven alternatives" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/v5OF4qziTaE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2026 ·</span>&nbsp; The digital parrot or the universal machine? Debating the mind in the model

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

Can a machine that writes Shakespearean sonnets about traffic jams actually help us understand the human soul? In this episode of Codex Mentis, we dive into a 'potential bomb' thrown into the heart of cognitive science: the rise of Large Language Models (LLMs) and their challenge to how we think humans learn to speak.

For fifty years, the 'nativist' view, championed by Noam Chomsky, argued that children are born with a 'built-in grammar' because the speech they hear is too messy and 'impoverished' to learn from scratch—a concept known as the Poverty of Stimulus. However, new research suggests LLMs provide an 'existence proof' that complex grammar can indeed be mastered through pure statistical patterns alone, potentially refuting half a century of linguistic theory.

But are these models truly 'brain-like,' or are we looking at a 'Cessna vs. Bird' problem? While both an aircraft and a bird achieve flight, their internal mechanisms are worlds apart. We explore the rigorous 'Four Questions' framework from ethologist Niko Tinbergen to see where the comparison between silicon and synapse breaks down—from the lack of biological evolution to the 'unimodal' nature of text-only training.

We also tackle the 'Grounding Problem' and the 'Spanish Dictionary' thought experiment: can a model truly 'understand' a sunset if it has only ever read descriptions of one? We discuss the fascinating dissociation between formal linguistic competence (grammar) and functional competence (thought), and why the model's greatest failures—like its inability to handle unwritten sign languages or reach human-level results in the first BabyLM Challenge—might be its most important scientific gifts.

Join us as we determine if LLMs are a new theory of the mind or simply the sharpest tool cognitive science has ever been handed.

#### References (in order of appearance)

<div style="padding-left: 2em; text-indent: -2em;">

Chomsky, N. (1980). *Rules and representations*. Columbia University Press.

Contreras Kallens, P., Kristensen-McLachlan, R. D., & Christiansen, M. H. (2023). Large language models demonstrate the potential of statistical learning in language. *Cognitive Science*, *47*(3), e13256. https://doi.org/10.1111/cogs.13256

Piantadosi, S. T. (2024). Modern language models refute Chomsky's approach to language. In E. Gibson & M. Poliak (Eds.), *From fieldwork to linguistic theory: A tribute to Dan Everett* (pp. 353–414). Language Science Press. https://doi.org/10.5281/zenodo.12665933

Cuskley, C., Woods, R., & Flaherty, M. (2024). The limitations of large language models for understanding human language and cognition. *Open Mind: Discoveries in Cognitive Science*, *8*, 1058–1083. https://doi.org/10.1162/opmi_a_00160

Tinbergen, N. (1963). On aims and methods of ethology. *Zeitschrift für Tierpsychologie*, *20*(4), 410–433. https://doi.org/10.1111/j.1439-0310.1963.tb01161.x

Schrimpf, M., Blank, I. A., Tuckute, G., Kauf, C., Hosseini, E. A., Kanwisher, N., Tenenbaum, J. B., & Fedorenko, E. (2021). The neural architecture of language: Integrative modeling converges on predictive processing. *Proceedings of the National Academy of Sciences*, *118*(45), e2105646118. https://doi.org/10.1073/pnas.2105646118

Goldstein, A., Zada, Z., Buchnik, E., Schain, M., Price, A., Aubrey, B., Nastase, S. A., Feder, A., Emanuel, D., Cohen, A., Jansen, A., Gazula, H., Choe, G., Rao, A., Kim, C., Casto, C., Fanda, L., Doyle, W., Friedman, D., … Hasson, U. (2022). Shared computational principles for language processing in humans and deep language models. *Nature Neuroscience*, *25*, 369–380. https://doi.org/10.1038/s41593-022-01026-4


Bender, E. M., & Koller, A. (2020). Climbing towards NLU: On meaning, form, and understanding in the age of data. In *Proceedings of the 58th Annual Meeting of the Association for Computational Linguistics* (pp. 5185–5198). https://doi.org/10.18653/v1/2020.acl-main.463

Mahowald, K., Ivanova, A. A., Blank, I. A., Kanwisher, N., Tenenbaum, J. B., & Fedorenko, E. (2024). Dissociating language and thought in large language models. *Trends in Cognitive Sciences*, *28*(6), 517–540. https://doi.org/10.1016/j.tics.2024.01.011

Warstadt, A., Mueller, A., Choshen, L., Wilcox, E., Zhuang, C., Ciro, J., Mosquera, R., Paranjabe, B., Williams, A., Linzen, T., & Cotterell, R. (2023). Findings of the BabyLM Challenge: Sample-efficient pretraining on developmentally plausible corpora. In *Proceedings of the BabyLM Challenge at the 27th Conference on Computational Natural Language Learning* (pp. 1–34). https://doi.org/10.18653/v1/2023.conll-babylm.1

</div>

</div>

<div style = "position: relative; margin-top: 1.4rem; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=7lOVAkCk-sc" aria-label="Play video: The digital parrot or the universal machine? Debating the mind in the model" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/7lOVAkCk-sc.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2026 ·</span>&nbsp; Beyond the cloud: Reclaiming data sovereignty in speech transcription

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

In this episode of Codex Mentis, we explore the critical intersection of generative AI and research methodology, focusing on a production-ready, open-source workflow for secure speech transcription developed by Dr Pablo Bernabeu. While OpenAI’s Whisper models have set a new gold standard for speech-to-text accuracy, relying on consumer-grade cloud interfaces like ChatGPT or Google Gemini often proves incompatible with the rigorous demands of academic and clinical research. We dissect the three primary limitations of these cloud-based tools—restrictive file size caps, a lack of methodological reproducibility, and the significant privacy and GDPR risks inherent in transmitting sensitive human data to third-party servers. The discussion highlights a sophisticated alternative that leverages high-performance computing environments to achieve complete data sovereignty by running transcription entirely offline within a secure institutional perimeter. We break down the engineering behind this transition, including the use of SLURM job scheduling for unlimited scalability across GPU nodes and the implementation of advanced quality controls to fix common AI hallucinations such as spurious repetitions and accidental language switching. Furthermore, we examine the system's intelligent, multi-tiered approach to personal name masking and speaker diarisation, which ensures participant anonymity and structured dialogue without compromising the semantic integrity of the research data. This episode provides a comprehensive look at how researchers can balance the power of modern AI with the non-negotiable requirements of ethical compliance and long-term scientific sustainability.

View [sources and related content](/2025/speech-transcription-python).

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=pPBhUgQBlBU" aria-label="Play video: Beyond the cloud: Reclaiming data sovereignty in speech transcription" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/pPBhUgQBlBU.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; The modular mini-grammar: Building testable and reproducible artificial languages using FAIR principles

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

In the high-stakes world of scientific inquiry, methods and findings are inextricable. Yet, issues of reproducibility remain a challenge, especially in experimental linguistics and cognitive science. As the old adage goes, "To err is human", but when creating research materials, adhering to best practices can significantly reduce mistakes and enhance long-term efficiency.

In this episode of Codex Mentis, we explore the crucial application of the FAIR Guiding Principles—making materials Findable, Accessible, Interoperable, and Reusable—to the creation of stimuli and experimental workflows.

Drawing on research presented by Bernabeu and colleagues, we delve into a complex study on multilingualism using artificial languages, designed specifically to ensure the materials are reproducible, testable, modifiable, and expandable. Unlike many previous artificial language studies that showed low to medium accessibility, this methodology emphasises high standards for scientific data management.

What you will learn:

- The Power of Open Source: We discuss the importance of using free, script-based, open-source software, such as R and OpenSesame, to augment the credibility and reliability of research.

- Modular Frameworks: Discover how creating a modular workflow based on minimal components in R facilitates the expansion of materials to new languages or within the same language set.

- Rigour and Reproducibility: We examine crucial testing steps exerted throughout the preparation workflow—including checking if all experimental elements appear equally often—to prevent blatant disparities and spurious effects.

- Detailed Experimentation: Hear how custom Python code within OpenSesame was implemented to manage complex procedures across multiple sessions, including assigning participant-specific parameters (like mini-language or resting-state order).

- Measuring the Brain: We look at the technical challenge of accurately time-locking electroencephalographic (EEG) measurements. The episode details the custom Python script used in OpenSesame to send triggers to the serial port, enabling precise Event-Related Potential (ERP) recording.

- Generous Documentation: Why detailed documentation, using formats like README.txt that are universally accessible, is essential for allowing collaborators and future researchers (or even your future self) to understand, reproduce, and reuse the materials.

Adhering to FAIR standards ensures that the investment in research materials facilitates researchers' work beyond the shortest term, contributing to the best use of resources and increasing scientific reliability.

View [sources and related content](/presentation/making-research-materials-findable-accessible-interoperable-reusable-fair).

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=NG9G1gQdOEo" aria-label="Play video: The modular mini-grammar: Building testable and reproducible artificial languages using FAIR principles" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/NG9G1gQdOEo.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Third language learning and morphosyntactic transfer

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

In this episode of Codex Mentis, we unpack why learning a third language is not simply ‘second language learning, but easier’. Third Language Acquisition (L3) forces the brain to juggle two existing linguistic systems, creating a ‘two-blueprint’ problem where prior knowledge can help or hinder in unexpected ways. We explore cross-linguistic influence, including evidence that learners may borrow rules from the ‘wrong’ prior language, and the central idea of cognitive economy: the mind reuses what it already has, even when that reuse carries costs.

We then dig into the field’s main disagreement about how the brain chooses what to transfer: does it copy the overall grammar of the most similar known language, or negotiate feature by feature? To test this, researchers build tightly controlled artificial and semi-artificial languages that sidestep vocabulary learning and focus on grammar. Finally, we look at EEG findings showing that early stages of learning a new grammar rely more on attention and pattern detection than automatic, native-like processing, and we discuss an ongoing longitudinal study asking whether this deliberate processing can shift over time into the brain’s more implicit, automatic signature for grammar.

View [sources and related content](/publication/third-language-longitudinal-data-artificial-language-learning-eeg).

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=tcBCMajt16Y" aria-label="Play video: Third language learning and morphosyntactic transfer" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/tcBCMajt16Y.webp" width="640" height="360" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Behind the curtains: Methods used to investigate conceptual processing

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

How do scientists measure a thought? While the great philosophical questions about the nature of meaning have been debated for centuries, the last few decades have seen the development of a sophisticated scientific toolkit designed to turn these abstract queries into concrete, measurable data. In this episode of Codex Mentis, we go behind the curtains of cognitive science to explore the very methods used to investigate how the human brain processes language and constructs meaning.

Moving from the 'what' to the 'how', this programme offers a detailed review of the modern psycholinguist's toolkit. The journey begins with the foundational behavioural paradigms that capture cognition in milliseconds. Discover the logic behind the Lexical Decision Task, where a simple button press reveals the speed of word recognition, and the Semantic Priming paradigm, which uses subtle manipulations of time to dissociate the mind's automatic reflexes from its controlled, strategic operations.

From there, the discussion delves into the neuro-cognitive instruments that allow us to eavesdrop on the brain at work. Learn how Electroencephalography (EEG) and its famous N400 component provide a precise electrical timestamp for the brain's "sense-making" effort. Explore how Functional Magnetic Resonance Imaging (fMRI) creates detailed maps of the brain's "semantic system," showing us where meaning is processed. And see how Eye-Tracking in the Visual World Paradigm provides a direct, observable trace of the brain making predictions in real time.

Finally, the episode demystifies the complex statistical techniques required to analyse this intricate data. We delve into the shift from older statistical methods to modern Linear Mixed-Effects Models, which are designed to handle the inherent variability between people and words. The conversation concludes with a crucial look at the foundations of trustworthy research, examining how scientists determine the sensitivity of their experiments and calculate the required sample sizes to ensure their findings are robust and reproducible. This episode provides a comprehensive guide to the ingenious procedures scientists employ to understand one of the most fundamental aspects of human experience: how we make sense of the world, one word at a time.

View [sources and related content](/publication/pablo-bernabeu-2022-phd-thesis).

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=ftFoNsEbJcM" aria-label="Play video: Behind the curtains: Methods used to investigate conceptual processing" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/ftFoNsEbJcM.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; The architecture of meaning: Inside the words we use

<div class="multimedia-summary">

<div style='margin: -5px 0 2px 0;'><i class="fa-solid fa-wand-magic-sparkles" style='color:darkgrey; font-size:75%;'></i>&nbsp;<span style='color:darkgrey; font-style:italic; font-size:85%;'>Created using NotebookLM, with all the benefits and blind spots of human editing.</span></div>

What happens in your brain when you understand a simple word? It seems instantaneous, but this seemingly simple act is at the heart of one of the deepest mysteries of the human mind and has sparked one of the longest-running debates in cognitive science.

In this episode of Codex Mentis, we journey deep into the architecture of meaning to explore the battle between two powerful ideas. For decades, scientists were divided. Is your brain a vast, abstract dictionary, processing words like 'kick' by looking up amodal symbols and their connections to other symbols? Or is it a sophisticated simulator, where understanding 'kick' involves partially re-enacting the physical experience in your motor cortex?

We begin with a landmark finding—the 'object orientation effect'—that seemed to provide a knockout punch for the simulation theory, only to see this cornerstone of embodied cognition crumble under the immense rigour of a massive, multi-lab replication study involving thousands of participants across 18 languages. This 'failed' replication didn't end the debate; it challenged the field to evolve, moving beyond simple dichotomies and toward a more nuanced and profound understanding of the mind.

This episode unpacks the state-of-the-art 'hybrid' model of conceptual processing, which is at the forefront of modern cognitive science. Discover how your brain pragmatically and flexibly uses two complementary systems in a dynamic partnership. The first is a fast, efficient language system that operates on statistical patterns, much like a modern AI, providing a 'shallow' but rapid understanding of a word's context. The second is a slower, more resource-intensive sensorimotor system that provides 'deep' grounding by simulating a word's connection to our lived, bodily experience.

The episode delves into the groundbreaking research from Pablo Bernabeu's 2022 thesis, which reveals that the interplay between these two systems is not fixed but constantly adapts based on three critical levels:

1. The task: The brain deploys simulation especially when a task demands deep semantic processing, and less so in shallower tasks.

2. The word: Concrete concepts like 'hammer' are thought to rely more heavily on sensorimotor simulation than abstract concepts like 'justice'.

3. The individual: We explore the fascinating 'task-relevance advantage,' a finding suggesting that a larger vocabulary isn't just about knowing more words, but about possessing the cognitive finesse to flexibly focus on the information most relevant to the job at hand.

We also pull back the curtain on the science itself, discussing the 'replication crisis' and the immense statistical power needed to reliably detect these subtle cognitive effects—often requiring over 1,000 participants for a single experiment. This methodological deep dive reveals why the science of the mind requires massive, collaborative efforts to move forward.

Finally, we look to the future, exploring how the recent explosion of Large Language Models (LLMs) provides a fascinating test case for these theories, and how new frontiers like interoception—our sense of our body's internal state—are expanding the very definition of embodiment to help explain our grasp of abstract concepts like 'anxiety' or 'hope'.

This is a comprehensive exploration of the intricate, context-dependent dance between language and body that creates meaning in every moment. It will fundamentally change the way you think about the words you use every day.

View [sources and related content](/publication/pablo-bernabeu-2022-phd-thesis).

</div>

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=Uii-4ybSmKM" aria-label="Play video: The architecture of meaning: Inside the words we use" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/Uii-4ybSmKM.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Segmentation of ERPs involving several markers and time adjustments in BrainVision Analyzer

This live demonstration guides you through the process of segmenting event-related potentials (ERPs) in BrainVision Analyzer. The events of interest are represented by several markers, requiring some thought to time-lock each segmentation to the event onset.

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=QXOpa-uOBVc" aria-label="Play video: Segmentation of ERPs involving several markers and time adjustments in BrainVision Analyzer" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/QXOpa-uOBVc.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Visualising EEG effects with topographic mapping in BrainVision Analyzer

This tutorial walks through the key steps: creating grand averages across participants, computing difference waves between experimental conditions, selecting appropriate map types, and defining time windows for visualisation.

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=FI9FO7oJj_o" aria-label="Play video: Visualising EEG effects with topographic mapping in BrainVision Analyzer" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/FI9FO7oJj_o.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Naming results files exported from Gorilla Experiment Builder

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=nVidNO8xcxE" aria-label="Play video: Naming results files exported from Gorilla Experiment Builder" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/nVidNO8xcxE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2024 ·</span>&nbsp; [Reducing the impedance in electroencephalography using a blunt needle, electrolyte gel and wiggling](/2024/lowering-impedance-in-electroencephalography-using-a-blunt-needle-electrolyte-gel-and-wiggling)

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=4KLtp-WnOOo" aria-label="Play video: Reducing the impedance in electroencephalography using a blunt needle, electrolyte gel and wiggling" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/4KLtp-WnOOo.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2024 ·</span>&nbsp; [Briefing participants to prevent muscle artifacts in electroencephalography sessions](/2024/preventing-muscle-artifacts-in-electroencephalography-sessions)

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=9Mbv6bUZlqY" aria-label="Play video: Briefing participants to prevent muscle artifacts in electroencephalography sessions" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/9Mbv6bUZlqY.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2021 ·</span>&nbsp; [Linguistic and embodied systems in conceptual processing: Variation across individuals and items](/presentation/linguistic-and-embodied-systems-in-conceptual-processing-variation-across-individuals-and-items)

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder video-placeholder-external" href="https://www.youtube.com/watch?v=y2bopgYWYvE" aria-label="Watch on YouTube: Linguistic and embodied systems in conceptual processing: Variation across individuals and items" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/y2bopgYWYvE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; [Reproducibilidad en torno a una aplicación web](/presentation/2020-10-08-reproducibilidad-en-torno-a-una-aplicacion-web)

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=1njLOAWqLPM" aria-label="Play video: Reproducibilidad en torno a una aplicación web" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/1njLOAWqLPM.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; Workshop on <i class="fa-brands fa-r-project" role="img" aria-label="R"></i>&nbsp;Markdown, dashboards and Binder (see [programme and materials](https://github.com/pablobernabeu/CarpentryCon-2020-workshop-Open-Data-Reproducibility))

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=wZsPD7CgJC0" aria-label="Play video: Workshop on R Markdown, dashboards and Binder" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/wZsPD7CgJC0.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; Personal profile and experience at Lancaster University Department of Psychology

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=ZEoan5tWqFg" aria-label="Play video: Personal profile and experience at Lancaster University Department of Psychology" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/ZEoan5tWqFg.webp" width="640" height="360" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; Embedding open research and reproducibility in the UG and PGT curricula

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=vzkDBZ1qWfY" aria-label="Play video: Embedding open research and reproducibility in the UG and PGT curricula" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/vzkDBZ1qWfY.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2019 ·</span>&nbsp; Part of application for [Gorilla Grant](#funding-awards)

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=DTHFuC0Lw0Y" aria-label="Play video: Part of application for Gorilla Grant" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/DTHFuC0Lw0Y.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2019 ·</span>&nbsp; Part of application for [Software Sustainability Institute Fellowship](#funding-awards)

<div style = "position: relative; margin-top: 10px; padding-top: 56.25%;">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=F-MQ8BYwLn4" aria-label="Play video: Part of application for Software Sustainability Institute Fellowship" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/F-MQ8BYwLn4.webp" width="480" height="270" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2019 ·</span>&nbsp; Demonstration of procedure for bundled PSA Studies [002](/publication/investigating-object-orientation-effects-across-18-languages/) and [003](/publication/multi-region-investigation-of-man-as-default-in-attitudes/)

<iframe title="Document: Demonstration of procedure for bundled PSA Studies 002 and 003" loading="lazy" src="https://mfr.de-1.osf.io/render?url=https://osf.io/download/h36wr/?direct%26mode=render"
    style="margin-top:10px"
    width="100%"
    scrolling="yes"
    height="394px"
    marginheight="0"
    frameborder="0"
    allowfullscreen
    webkitallowfullscreen>
</iframe>

</div>
