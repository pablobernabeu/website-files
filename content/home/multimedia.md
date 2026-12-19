+++
# A Demo section created with the Blank widget.
# Any elements can be added in the body: https://sourcethemes.com/academic/docs/writing-markdown-latex/
# Add more sections by duplicating this file and customizing to your requirements.

widget = "blank"  # See https://sourcethemes.com/academic/docs/page-builder/
headless = true  # This file represents a page section.
active = true  # Activate this widget? true/false
weight = 150  # Order that this section will appear.

title = "Videos and Podcasts"
subtitle = "Not the most riveting channel on <a href='https://www.youtube.com/@pablo-bernabeu/videos'><b>YouTube</b></a>, much less on <a href='https://open.spotify.com/show/4QXENVjprdaGkTvOexGvD3'><b>Spotify</b></a>, <a href='https://podcasts.apple.com/us/podcast/codex-mentis-science-and-technology-to-study-cognition/id1837010092'><b>Apple Podcasts</b></a>, <a href='https://www.audible.co.uk/podcast/Codex-Mentis-Science-and-technology-to-study-cognition/B0GNJC33DW'><b>Audible</b></a> or <a href='https://www.ivoox.com/en/podcast-codex-mentis-science-and-tech-to-study-cognition_sq_f12741704_1.html'><b>iVoox</b></a>. The podcast episodes are created using NotebookLM, with all the benefits and blind spots of human editing."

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
</script>


<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2026 ·</span>&nbsp; Open science: Research that others can examine, reuse and challenge

<div class="multimedia-summary">

What would someone need to check a finding? In this 14-minute talk, Pablo Bernabeu, a postdoctoral researcher in the Department of Education at the University of Oxford, introduces open science as research that others can examine, reuse and challenge.

The talk begins with the history of openness in science, from Merton's norms of science and the arXiv preprint server to the Bermuda Principles for genome data. It then covers the modern movement, the inquiry into Diederik Stapel's data fabrication and Registered Reports, which let journals accept a study in principle before its results are known. A running example, a study testing whether an AI writing tutor improves independent writing, shows how preregistration, FAIR data, analysis scripts and archived releases let others check a result. The example also asks which records, such as learners' conversations with the tutor, should stay restricted, and how openness differs across experiments, interview studies, the humanities and computing. Along the way, the talk looks at practical tools, open teaching, open access and the support this work needs.

The final part turns to AI in research. It distinguishes AI used as an analysis assistant, a measurement tool and an intervention, and sets out what to record when a model scores data. It shows how a reproducible result can still be wrong when the same learners appear in training and test data, asks how open an 'open' AI model is, and reviews a 2026 experiment on whether AI helps research teams reproduce published results. The talk closes with a practical suggestion: ask someone else to rerun one analysis from your files.

The [slides](/presentation/open-science/slides/) and their [PDF version](/presentation/open-science/slides/open-science.pdf) are available on this site.

#### References

<div style="padding-left: 2em; text-indent: -2em;">

Allen, C., & Mehler, D. M. A. (2019). Open science challenges, benefits and tips in early career and beyond. *PLOS Biology*, *17*(5), Article e3000246. https://doi.org/10.1371/journal.pbio.3000246

Bartlett, J., Mahrholz, G., & Nordmann, E. (2026). Practice what you preach: Designing student assignments that advance open and reproducible science. *Advances in Methods and Practices in Psychological Science*, *9*(2), Article 25152459261425883. https://doi.org/10.1177/25152459261425883

Brodeur, A., Valenta, D., Marcoci, A., Aparicio, J. P., Mikola, D., Barbarioli, B., Alexander, R., Deer, L., Stafford, T., Vilhuber, L., Bensch, G., Motoki, F., Abdelhady, M., Abdelmoula, Y., Baki, G. A., Aguirre, T., Aiyer, S., Akhtar, S., Akhtar, F., … Zozoungbo, C. (2026). AI-assisted teams outperform AI-led teams but not human-only teams in assessing research reproducibility in quantitative social science. *Proceedings of the National Academy of Sciences*, *123*(22), Article e2524747123. https://doi.org/10.1073/pnas.2524747123

Budapest Open Access Initiative. (2002, February 14). *Budapest Open Access Initiative*. https://www.budapestopenaccessinitiative.org/read/

Carroll, S. R., Garba, I., Figueroa-Rodríguez, O. L., Holbrook, J., Lovett, R., Materechera, S., Parsons, M., Raseroka, K., Rodriguez-Lonebear, D., Rowe, R., Sara, R., Walker, J. D., Anderson, J., & Hudson, M. (2020). The CARE Principles for Indigenous Data Governance. *Data Science Journal*, *19*, Article 43. https://doi.org/10.5334/dsj-2020-043

Dunn, C. W., Schultz, D. T., & Musser, J. M. (2026). Designing reproducible large-language-model-assisted scientific analyses. *Patterns*, *7*(9), Article 101644. https://doi.org/10.1016/j.patter.2026.101644

Ginsparg, P. (2011). ArXiv at 20. *Nature*, *476*(7359), 145–147. https://doi.org/10.1038/476145a

Grant, S., Corker, K. S., Mellor, D., Stewart, S. L. K., Mayo-Wilson, E., Cashin, A. G., Lagisz, M., Moher, D., Umpierre, D., Barbour, V., Buck, S., Collins, G. S., Hazlett, H. F., Hrynaszkiewicz, I., Lee, C. J., Parker, T. H., Rethlefsen, M. L., Toomey, E., Nosek, B. A., & TOP Advisory Board. (2026). TOP 2025: An update to the Transparency and Openness Promotion Guidelines. *Research Integrity and Peer Review*, *11*(1), Article 40. https://doi.org/10.1186/s41073-026-00223-0

Kapoor, S., Cantrell, E. M., Peng, K., Pham, T. H., Bail, C. A., Gundersen, O. E., Hofman, J. M., Hullman, J., Lones, M. A., Malik, M. M., Nanayakkara, P., Poldrack, R. A., Raji, I. D., Roberts, M., Salganik, M. J., Serra-Garcia, M., Stewart, B. M., Vandewiele, G., & Narayanan, A. (2024). REFORMS: Consensus-based recommendations for machine-learning-based science. *Science Advances*, *10*(18), Article eadk3452. https://doi.org/10.1126/sciadv.adk3452

Kapoor, S., & Narayanan, A. (2023). Leakage and the reproducibility crisis in machine-learning-based science. *Patterns*, *4*(9), Article 100804. https://doi.org/10.1016/j.patter.2023.100804

Kwa, T., West, B., Becker, J., Deng, A., Garcia, K., Hasin, M., Jawhar, S., Kinniment, M., Rush, N., Von Arx, S., Bloom, R., Broadley, T., Du, H., Goodrich, B., Jurkovic, N., Miles, L., Nix, S., Lin, T., Parikh, N., … Chan, L. (2025). Measuring AI ability to complete long software tasks. *Advances in Neural Information Processing Systems*, *38*, 102382–102435. https://doi.org/10.52202/085713-3086

Levelt Committee, Noort Committee, & Drenth Committee. (2012). *Flawed science: The fraudulent research practices of social psychologist Diederik Stapel*. Tilburg University, University of Amsterdam, and University of Groningen. https://www.tilburguniversity.edu/sites/default/files/download/Final%20report%20Flawed%20Science_2.pdf

Merton, R. K. (1973). The normative structure of science. In N. W. Storer (Ed.), *The sociology of science: Theoretical and empirical investigations* (pp. 267–278). University of Chicago Press. https://movicoma.blogs.uoc.edu/wp-content/uploads/sites/35/2016/07/merton_normativeStructureOfScience_1942.pdf (Original work published 1942)

Messeri, L., & Crockett, M. J. (2024). Artificial intelligence and illusions of understanding in scientific research. *Nature*, *627*(8002), 49–58. https://doi.org/10.1038/s41586-024-07146-0

National Human Genome Research Institute. (2003, February). *Reaffirmation and extension of NHGRI rapid data release policies: Large-scale sequencing and other community resource projects*. https://www.genome.gov/10506537/reaffirmation-and-extension-of-nhgri-rapid-data-release-policies

Nosek, B. A., Ebersole, C. R., DeHaven, A. C., & Mellor, D. T. (2018). The preregistration revolution. *Proceedings of the National Academy of Sciences*, *115*(11), 2600–2606. https://doi.org/10.1073/pnas.1708274114

Nosek, B. A., Hardwicke, T. E., Moshontz, H., Allard, A., Corker, K. S., Dreber, A., Fidler, F., Hilgard, J., Kline Struhl, M., Nuijten, M. B., Rohrer, J. M., Romero, F., Scheel, A. M., Scherer, L. D., Schönbrodt, F. D., & Vazire, S. (2022). Replicability, robustness, and reproducibility in psychological science. *Annual Review of Psychology*, *73*(1), 719–748. https://doi.org/10.1146/annurev-psych-020821-114157

Omroep Brabant. (2013, September 1). *Toespraak Diederik Stapel in TEDx Braintrain (lange versie)* [Speech by Diederik Stapel on the TEDx Braintrain (extended version)] [Video]. YouTube. https://www.youtube.com/watch?v=WUGh2VWR4JA

Open Source Initiative. (2024). *The open source AI definition (Version 1.0)*. https://opensource.org/ai/open-source-ai-definition

Prosser, A. M. B., Bagnall, R., & Higson-Sweeney, N. (2024). Reflection over compliance: Critiquing mandatory data sharing policies for qualitative research. *Journal of Health Psychology*, *29*(7), 653–658. https://doi.org/10.1177/13591053231225903

Scheel, A. M., Schijen, M. R. M. J., & Lakens, D. (2021). An excess of positive results: Comparing the standard psychology literature with Registered Reports. *Advances in Methods and Practices in Psychological Science*, *4*(2), Article 25152459211007467. https://doi.org/10.1177/25152459211007467

Svecnik, E., & Krammer, G. (2026). Open data in educational research: Possibilities, challenges, and reflections. *Zeitschrift für Bildungsforschung*. Advance online publication. https://doi.org/10.1007/s35834-026-00565-1

United Nations Educational, Scientific and Cultural Organization. (2019, November 25). *Recommendation on open educational resources (OER)*. https://www.unesco.org/en/legal-affairs/recommendation-open-educational-resources-oer

United Nations Educational, Scientific and Cultural Organization. (2021, November 23). *Recommendation on open science*. https://www.unesco.org/en/legal-affairs/recommendation-open-science

Widder, D. G., Whittaker, M., & West, S. M. (2024). Why “open” AI systems are actually closed, and why this matters. *Nature*, *635*(8040), 827–833. https://doi.org/10.1038/s41586-024-08141-1

Wilkinson, M. D., Dumontier, M., Aalbersberg, I. J., Appleton, G., Axton, M., Baak, A., Blomberg, N., Boiten, J.-W., da Silva Santos, L. B., Bourne, P. E., Bouwman, J., Brookes, A. J., Clark, T., Crosas, M., Dillo, I., Dumon, O., Edmunds, S., Evelo, C. T., Finkers, R., … Mons, B. (2016). The FAIR Guiding Principles for scientific data management and stewardship. *Scientific Data*, *3*(1), Article 160018. https://doi.org/10.1038/sdata.2016.18

Wilson, G., Bryan, J., Cranston, K., Kitzes, J., Nederbragt, L., & Teal, T. K. (2017). Good enough practices in scientific computing. *PLOS Computational Biology*, *13*(6), Article e1005510. https://doi.org/10.1371/journal.pcbi.1005510

</div>

</div>

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=CN4ahO9ZhNs" aria-label="Play video: Open science: Research that others can examine, reuse and challenge" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/CN4ahO9ZhNs.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2026 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; Unlock the Lab: Your guide to reading science like a scientist

<div class="multimedia-summary">

In this episode of Codex Mentis, we look at how research is produced and reaches the public, and why it needs to be read with scepticism. We begin with Dr Pablo Bernabeu's web application, which uses a peer-anchored design to help users calibrate their judgements by predicting community standards across forty-eight fictional research scenarios. It trains them to identify red flags such as predatory publishing, underpowered samples and overblown conclusions that often hide mundane data behind sensationalised media narratives. We then turn to research integrity, beginning with a systematic review and meta-analysis of the prevalence of misconduct. Far fewer researchers admit to questionable research practices than report seeing them in colleagues, a gap that points to a culture of silence. We examine practices such as hypothesising after the results are known (HARKing) and salami publication. We also explain the randomised response technique, a mathematical method used in large-scale surveys to elicit honest answers about misconduct. Qualitative findings describe academia as a 'bad barrel', where systemic 'publish or perish' pressures and over-reliance on journal impact factors discourage the publication of valid negative results. Finally, a study of over forty-one million papers finds that artificial intelligence tools accelerate scientists' careers and raise their impact, but narrow the collective focus of science. The tools seem to automate established fields without exploring new ones.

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

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=kvkKu_a7fZI" aria-label="Play video: Unlock the Lab: Your guide to reading science like a scientist" style="position:absolute; top:0; left:2.5%; width:95%; height:95%;"><img src="/img/videos/kvkKu_a7fZI.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2026 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; Modality switch effects: The brain friction of switching senses

<div class="multimedia-summary">

This episode explores whether the human mind functions as an abstract symbol processor or as a simulator rooted in bodily experience. The 'modality switch effect' is the measurable cognitive cost of shifting from one sensory modality to another, such as from sound to sight. Early research showed that people are consistently slower to verify properties of concepts after switching senses, suggesting that the brain must reconfigure its neural resources to understand language. However, later studies proposed that the brain might favour efficiency, often relying on 'quick and fuzzy' linguistic shortcuts before engaging costlier sensory simulations. Event-related potential studies show that the switch effect occurs as early as 160 milliseconds after seeing a word, supporting the idea that grounding is a fundamental part of accessing meaning. Other findings suggest that even second languages, typically learned in abstract classroom settings, can recruit the body's native sensory systems. Recent research indicates that these simulations are so automatic that they activate even during 'shallow' tasks, in which participants are not explicitly trying to process word meaning. Finally, we ask whether, in a world increasingly shaped by flat screens and artificial intelligence, a lack of physical interaction might make human thought shallower.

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

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=for6EvX5wDE" aria-label="Play video: Modality switch effects: The brain friction of switching senses" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/for6EvX5wDE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2026 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; The dead salmon problem: Multiple tests, minimality and data driven alternatives

<div class="multimedia-summary">

In 2009, a dead Atlantic salmon was placed in a functional magnetic resonance imaging scanner to test its calibration parameters. Standard statistical software produced results suggesting that the fish was contemplating human emotions. This illustrates a widespread problem in science, the multiple tests trap. Conducting thousands of tests without adjustment guarantees that random noise will eventually look like a discovery, just as enough coin flips will produce a streak of ten heads.

Escaping the trap requires advance planning and methodological restraint to avoid the statistical cheating known as hypothesising after the results are known. The classical Bonferroni correction acts as a 'sledgehammer', dividing the significance threshold by the number of tests, whereas sequential procedures such as the Holm-Bonferroni method are more sensitive. Researchers often prefer data-driven strategies such as permutation testing, which shuffles the experimental labels thousands of times to build a null distribution from the dataset itself.

The choice between the precise spatial localisation of maximum t-statistic testing and the sensitivity of cluster-based methods shows that statistical conclusions often rest on a philosophical judgement. How to define a family of tests depends on the logical structure of a claim and the intent of the investigator. By applying the principle of test minimality, researchers can go beyond adjusting p-values and work towards more robust, transparent and honest science.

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

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=v5OF4qziTaE" aria-label="Play video: The dead salmon problem: Multiple tests, minimality and data driven alternatives" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/v5OF4qziTaE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2026 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; The digital parrot or the universal machine? Debating the mind in the model

<div class="multimedia-summary">

In this episode of Codex Mentis, we ask whether a machine that writes Shakespearean sonnets about traffic jams can help us understand the human mind. Large Language Models (LLMs) could unsettle cognitive science, as they challenge how we think humans learn to speak.

For fifty years, the 'nativist' view championed by Noam Chomsky argued that children are born with a 'built-in grammar'. In this argument from the poverty of the stimulus, the speech children hear is too messy and 'impoverished' to learn from scratch. However, new research suggests that LLMs provide an 'existence proof' that complex grammar can be mastered through statistical patterns alone, which could refute that view.

A further question is whether these models are 'brain-like'. A Cessna and a bird both fly, but by very different mechanisms, and the same may be true of a language model and a brain. We use the 'Four Questions' of the ethologist Niko Tinbergen to see where the comparison breaks down, from the lack of biological evolution to 'unimodal', text-only training.

The 'Grounding Problem' and the 'Spanish Dictionary' thought experiment ask whether a model can 'understand' a sunset if it has only ever read descriptions of one. We discuss the dissociation between formal linguistic competence (grammar) and functional competence (thought). The models' greatest failures, such as their inability to handle unwritten sign languages or to reach human-level results in the first BabyLM Challenge, might be the most valuable for science.

Finally, we ask whether LLMs are a new theory of the mind or a powerful tool for cognitive science.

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

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=7lOVAkCk-sc" aria-label="Play video: The digital parrot or the universal machine? Debating the mind in the model" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/7lOVAkCk-sc.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2026 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; Beyond the cloud: Reclaiming data sovereignty in speech transcription

<div class="multimedia-summary">

In this episode of Codex Mentis, we look at generative AI in research methods, focusing on a production-ready, open-source workflow for secure speech transcription developed by Dr Pablo Bernabeu. OpenAI’s Whisper models have set a new standard for speech-to-text accuracy. However, consumer cloud interfaces such as ChatGPT or Google Gemini are often incompatible with the demands of academic and clinical research. They cap file sizes, their processing lacks methodological reproducibility, and sending sensitive human data to third-party servers carries significant privacy and GDPR risks. The workflow instead runs entirely offline on high-performance computing systems within a secure institutional perimeter, giving researchers complete data sovereignty. It uses SLURM job scheduling for unlimited scaling across GPU nodes and quality controls that fix common AI hallucinations, such as spurious repetitions and accidental language switching. Its multi-tiered masking of personal names and its speaker diarisation protect participants' anonymity and structure the dialogue without compromising the meaning of the data. The episode shows how researchers can use modern AI while meeting the requirements of ethical compliance and long-term scientific sustainability.

View [sources and related content](/2025/speech-transcription-python).

</div>

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=pPBhUgQBlBU" aria-label="Play video: Beyond the cloud: Reclaiming data sovereignty in speech transcription" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/pPBhUgQBlBU.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; The modular mini-grammar: Building testable and reproducible artificial languages using FAIR principles

<div class="multimedia-summary">

In science, methods and findings are inseparable. Yet reproducibility remains a challenge, especially in experimental linguistics and cognitive science. To err is human, but in creating research materials, best practices can greatly reduce mistakes and improve long-term efficiency.

In this episode of Codex Mentis, we discuss how the FAIR Guiding Principles, which aim to make materials Findable, Accessible, Interoperable and Reusable, apply to creating stimuli and experimental workflows.

Bernabeu and colleagues designed the materials of a complex study on multilingualism with artificial languages to be reproducible, testable, modifiable and expandable. Many previous artificial language studies showed low to medium accessibility, whereas this study emphasises high standards of data management.

Free, script-based, open-source software such as R and OpenSesame is important for the credibility and reliability of research. A modular workflow based on minimal components in R facilitates expanding the materials to new languages or within the same language set. Tests throughout the preparation, such as checking that all experimental elements appear equally often, prevent blatant disparities and spurious effects.

Custom Python code in OpenSesame managed complex procedures across multiple sessions, including assigning participant-specific parameters such as the mini-language or the resting-state order. Accurately time-locking electroencephalographic (EEG) measurements is a technical challenge, which the code met by sending triggers to the serial port for precise event-related potential (ERP) recording. Finally, detailed documentation, in universally accessible formats such as README.txt, is essential. It allows collaborators and future researchers, or even your future self, to understand, reproduce and reuse the materials.

Adhering to FAIR standards ensures that the investment in research materials facilitates researchers' work beyond the shortest term, contributing to the best use of resources and increasing scientific reliability.

View [sources and related content](/presentation/making-research-materials-findable-accessible-interoperable-reusable-fair).

</div>

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=NG9G1gQdOEo" aria-label="Play video: The modular mini-grammar: Building testable and reproducible artificial languages using FAIR principles" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/NG9G1gQdOEo.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; Third language learning and morphosyntactic transfer

<div class="multimedia-summary">

In this episode of Codex Mentis, we explain why learning a third language is not simply ‘second language learning, but easier’. Third Language Acquisition (L3) requires the brain to manage two existing linguistic systems, creating a ‘two-blueprint’ problem where prior knowledge can help or hinder in unexpected ways. We explore cross-linguistic influence, including evidence that learners may borrow rules from the ‘wrong’ prior language. We also discuss cognitive economy, the central idea that the mind reuses what it already has, even at a cost.

The field’s main disagreement concerns how the brain chooses what to transfer. One view holds that it copies the overall grammar of the most similar known language, and another that it negotiates feature by feature. To test this, researchers build tightly controlled artificial and semi-artificial languages that sidestep vocabulary learning and focus on grammar. EEG findings show that early stages of learning a new grammar rely more on attention and pattern detection than on automatic, native-like processing. Finally, an ongoing longitudinal study asks whether this deliberate processing can shift over time into the brain’s more implicit, automatic signature for grammar.

View [sources and related content](/publication/third-language-longitudinal-data-artificial-language-learning-eeg).

</div>

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=tcBCMajt16Y" aria-label="Play video: Third language learning and morphosyntactic transfer" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/tcBCMajt16Y.webp" width="640" height="360" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; Behind the curtains: Methods used to investigate conceptual processing

<div class="multimedia-summary">

The nature of meaning has been debated for centuries, and in recent decades scientists have developed methods that turn questions about it into measurable data. In this episode of Codex Mentis, we look behind the curtains of cognitive science at the methods used to investigate how the brain processes language and constructs meaning.

We begin with behavioural paradigms that capture cognition in milliseconds. In the lexical decision task, a button press reveals the speed of word recognition. The semantic priming paradigm varies the interval between two words to separate automatic processes from controlled, strategic ones.

Electroencephalography (EEG) and its N400 component provide a precise electrical timestamp for the brain's 'sense-making' effort. Functional magnetic resonance imaging (fMRI) produces detailed maps of the brain's 'semantic system'. Eye-tracking in the visual world paradigm provides a direct trace of the brain making predictions in real time.

We then discuss the shift from older statistical methods to linear mixed-effects models, which are designed to handle the variability between people and between words. Finally, we examine how scientists determine the sensitivity of their experiments and the sample sizes needed for robust and reproducible findings.

View [sources and related content](/publication/pablo-bernabeu-2022-phd-thesis).

</div>

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=ftFoNsEbJcM" aria-label="Play video: Behind the curtains: Methods used to investigate conceptual processing" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/ftFoNsEbJcM.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 · <i class='fa-solid fa-wand-magic-sparkles' aria-hidden='true'></i> NotebookLM ·</span>&nbsp; The architecture of meaning: Inside the words we use

<div class="multimedia-summary">

Understanding a simple word seems instantaneous, yet how the brain does it has been the subject of one of the longest-running debates in cognitive science.

In this episode of Codex Mentis, we look at two ideas that divided scientists for decades. One holds that the brain is a vast, abstract dictionary, processing words such as 'kick' by looking up amodal symbols and their connections to other symbols. The other holds that the brain is a simulator, in which understanding 'kick' involves partially re-enacting the physical experience in the motor cortex.

We begin with a landmark finding, the 'object orientation effect', which seemed to provide decisive evidence for the simulation theory. The effect did not hold up in a large, rigorous multi-lab replication involving thousands of participants across 18 languages. The debate continued after this 'failed' replication, which challenged the field to evolve beyond simple dichotomies towards a more nuanced understanding of the mind.

The current 'hybrid' model of conceptual processing holds that the brain flexibly uses two complementary systems. The first is a fast, efficient language system that operates on statistical patterns, much like a modern AI, providing a 'shallow' understanding of a word's context. The second is a slower, more resource-intensive sensorimotor system that provides 'deep' grounding by simulating a word's connection to bodily experience.

Pablo Bernabeu's 2022 thesis shows that the interplay between these systems adapts at three levels. At the task level, the brain deploys simulation especially when a task demands deep semantic processing, and less so in shallower tasks. At the word level, concrete concepts such as 'hammer' are thought to rely more heavily on sensorimotor simulation than abstract concepts such as 'justice'. At the individual level, we discuss the 'task-relevance advantage'. This finding suggests that a larger vocabulary goes with the ability to focus flexibly on the information most relevant to the job at hand.

We also discuss the 'replication crisis' and the high statistical power needed to detect these subtle effects reliably, which often requires over 1,000 participants for a single experiment. This is why the science of the mind needs large, collaborative efforts.

The recent rise of Large Language Models (LLMs) provides a test case for these theories. Finally, research on interoception, our sense of the body's internal state, is expanding the definition of embodiment to help explain abstract concepts such as 'anxiety' or 'hope'.

Throughout, the episode presents meaning as the product of a context-dependent interplay between language and the body.

View [sources and related content](/publication/pablo-bernabeu-2022-phd-thesis).

</div>

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=Uii-4ybSmKM" aria-label="Play video: The architecture of meaning: Inside the words we use" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/Uii-4ybSmKM.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Segmentation of ERPs involving several markers and time adjustments in BrainVision Analyzer

This live demonstration guides you through the process of segmenting event-related potentials (ERPs) in BrainVision Analyzer. The events of interest are represented by several markers, requiring some thought to time-lock each segmentation to the event onset.

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=QXOpa-uOBVc" aria-label="Play video: Segmentation of ERPs involving several markers and time adjustments in BrainVision Analyzer" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/QXOpa-uOBVc.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Visualising EEG effects with topographic mapping in BrainVision Analyzer

This tutorial walks through the key steps: creating grand averages across participants, computing difference waves between experimental conditions, selecting appropriate map types, and defining time windows for visualisation.

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=FI9FO7oJj_o" aria-label="Play video: Visualising EEG effects with topographic mapping in BrainVision Analyzer" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/FI9FO7oJj_o.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2025 ·</span>&nbsp; Naming results files exported from Gorilla Experiment Builder

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=nVidNO8xcxE" aria-label="Play video: Naming results files exported from Gorilla Experiment Builder" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/nVidNO8xcxE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2024 ·</span>&nbsp; [Reducing the impedance in electroencephalography using a blunt needle, electrolyte gel and wiggling](/2024/lowering-impedance-in-electroencephalography-using-a-blunt-needle-electrolyte-gel-and-wiggling)

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=4KLtp-WnOOo" aria-label="Play video: Reducing the impedance in electroencephalography using a blunt needle, electrolyte gel and wiggling" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/4KLtp-WnOOo.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2024 ·</span>&nbsp; [Briefing participants to prevent muscle artifacts in electroencephalography sessions](/2024/preventing-muscle-artifacts-in-electroencephalography-sessions)

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=9Mbv6bUZlqY" aria-label="Play video: Briefing participants to prevent muscle artifacts in electroencephalography sessions" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/9Mbv6bUZlqY.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2021 ·</span>&nbsp; [Linguistic and embodied systems in conceptual processing: Variation across individuals and items](/presentation/linguistic-and-embodied-systems-in-conceptual-processing-variation-across-individuals-and-items)

<div class="multimedia-video">
<a class="video-placeholder video-placeholder-external" href="https://www.youtube.com/watch?v=y2bopgYWYvE" aria-label="Watch on YouTube: Linguistic and embodied systems in conceptual processing: Variation across individuals and items" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/y2bopgYWYvE.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; [Reproducibilidad en torno a una aplicación web](/presentation/2020-10-08-reproducibilidad-en-torno-a-una-aplicacion-web)

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=1njLOAWqLPM" aria-label="Play video: Reproducibilidad en torno a una aplicación web" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/1njLOAWqLPM.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; Workshop on <i class="fa-brands fa-r-project" role="img" aria-label="R"></i>&nbsp;Markdown, dashboards and Binder (see [programme and materials](https://github.com/pablobernabeu/CarpentryCon-2020-workshop-Open-Data-Reproducibility))

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=wZsPD7CgJC0" aria-label="Play video: Workshop on R Markdown, dashboards and Binder" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/wZsPD7CgJC0.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; Personal profile and experience at Lancaster University Department of Psychology

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=ZEoan5tWqFg" aria-label="Play video: Personal profile and experience at Lancaster University Department of Psychology" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/ZEoan5tWqFg.webp" width="640" height="360" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2020 ·</span>&nbsp; Embedding open research and reproducibility in the UG and PGT curricula

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=vzkDBZ1qWfY" aria-label="Play video: Embedding open research and reproducibility in the UG and PGT curricula" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/vzkDBZ1qWfY.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

### <span style='color:grey; font-size:70%;'>2019 ·</span>&nbsp; Part of application for [Gorilla Grant](#funding-awards)

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=DTHFuC0Lw0Y" aria-label="Play video: Part of application for Gorilla Grant" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/DTHFuC0Lw0Y.webp" width="960" height="540" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry">

### <span style='color:grey; font-size:70%;'>2019 ·</span>&nbsp; Part of application for [Software Sustainability Institute Fellowship](#funding-awards)

<div class="multimedia-video">
<a class="video-placeholder" href="https://www.youtube.com/watch?v=F-MQ8BYwLn4" aria-label="Play video: Part of application for Software Sustainability Institute Fellowship" style="position:absolute; top:0; left:0; width:95%; height:95%;"><img src="/img/videos/F-MQ8BYwLn4.webp" width="480" height="270" alt="" loading="lazy" decoding="async"></a>
</div>

</div>

<div class="multimedia-entry bg-alt">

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
