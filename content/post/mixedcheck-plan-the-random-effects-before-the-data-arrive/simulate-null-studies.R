# Simulate priming studies in which priming has no effect on average, although
# participants and words differ in it, and analyse each study with random
# intercepts alone and with the five rungs of the plan that mixedcheck writes
# for the design. The results are the data of Figure 1.
#
# Run in this folder with: Rscript simulate-null-studies.R
# It needs the packages mixedcheck, lme4 and lmerTest and writes
# null-studies.csv. Each study sets its own seed, so the results do not depend
# on the number of cores.

library(mixedcheck)
n_studies <- 500
cores <- if (.Platform$OS.type == 'windows') 1L else 4L

# The layout: 30 participants by 24 words, in two counterbalanced lists.
layout <- expand.grid(
  item = sprintf('w%02d', 1:24), subject = sprintf('s%02d', 1:30),
  stringsAsFactors = FALSE
)[, c('subject', 'item')]
subject_n <- as.integer(substring(layout$subject, 2))
item_n <- as.integer(substring(layout$item, 2))
layout$list <- ifelse(subject_n %% 2 == 1, 'A', 'B')
layout$prime <- ifelse((item_n %% 2 == 1) == (layout$list == 'A'),
                       'related', 'unrelated')

# Word frequency and participants' vocabulary, both standardised.
set.seed(90210)
layout$freq <- round(rnorm(24), 2)[item_n]
layout$vocab <- round(rnorm(30), 2)[subject_n]

# No response has been recorded yet.
layout$RT <- NA_real_

design <- declaration(
  units = list(
    declare_unit('subject', 'subject', role = 'participant'),
    declare_unit('item', 'item', role = 'item')
  ),
  crossings = list(declare_crossing(c('subject', 'item'), list_column = 'list')),
  observation = declare_observation(key = c('subject', 'item')),
  assignment = list(
    declare_assignment('prime', 'subject', randomised = TRUE, level = 'within_unit')
  ),
  variables = list(
    RT = declare_variable('outcome', measurement = 'positive_duration'),
    prime = declare_variable('assigned'),
    freq = declare_variable('baseline_covariate', measurement = 'continuous'),
    vocab = declare_variable('baseline_covariate', measurement = 'continuous')
  ),
  estimands = list(declare_estimand('priming', 'prime', kind = 'total_effect')),
  features = c('crossed_experiment', 'counterbalanced', 'trial_level'),
  goal = 'confirmatory'
)

plan <- design_plan(
  layout,
  'log(RT) ~ prime + freq + vocab + (1 | subject) + (1 | item)',
  design,
  coding = list(prime = list(contrast = 'simple'))
)

# The formulas that the plan writes for lme4, after the model with random
# intercepts alone.
lme4_rungs <- plan$bindings[[1]]$binding$rungs
models <- c(
  'log(`RT`) ~ 1 + `prime[unrelated]` + `freq` + `vocab` + (1 | `subject`) + (1 | `item`)',
  vapply(lme4_rungs, function(rung) rung$encoding, character(1))
)
names(models) <- c('Intercepts only', paste('Rung', seq_along(lme4_rungs) - 1))

trials <- layout
trials[['prime[unrelated]']] <- ifelse(layout$prime == 'unrelated', 0.5, -0.5)

analyse_null_study <- function(study) {
  set.seed(5000 + study)
  subject_intercept <- rnorm(30, 0, 0.12)[subject_n]
  subject_slope <- rnorm(30, 0, 0.08)[subject_n]
  item_intercept <- rnorm(24, 0, 0.08)[item_n]
  item_slope <- rnorm(24, 0, 0.05)[item_n]
  trials$RT <- exp(
    6 - 0.03 * trials$freq - 0.02 * trials$vocab +
      subject_intercept + item_intercept +
      (subject_slope + item_slope) * trials[['prime[unrelated]']] +
      rnorm(nrow(trials), 0, 0.30)
  )
  results <- lapply(names(models), function(model) {
    fit <- suppressMessages(suppressWarnings(
      lmerTest::lmer(as.formula(models[[model]]), data = trials)
    ))
    estimates <- coef(summary(fit))['`prime[unrelated]`', ]
    data.frame(
      study = study, model = model,
      estimate = signif(estimates[['Estimate']], 5),
      se = signif(estimates[['Std. Error']], 5),
      p = signif(estimates[['Pr(>|t|)']], 5),
      singular = lme4::isSingular(fit)
    )
  })
  do.call(rbind, results)
}

studies <- parallel::mclapply(seq_len(n_studies), analyse_null_study, mc.cores = cores)
write.csv(do.call(rbind, studies), 'null-studies.csv', row.names = FALSE)
