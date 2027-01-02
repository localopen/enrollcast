# Changelog

## enrollcast (development version)

- The vignette, help pages, and README are rewritten in plainer
  language.
- The vignette explains what a projection can and can’t tell you, and
  how to check one against past enrollment.
- [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
  help explains how to choose a `method`, what `n_years` counts, and how
  to order `weights`.
- The package help page lists the steps in a projection, and the website
  groups the help pages by task.
- Error messages for projection horizons, swing and recovery lengths,
  matrix grade order, and column selectors are clearer.
- The getting-started vignette shows how to project both sectors in the
  shipped synthetic data and plot observed and projected totals. A
  separate `swing-schedules` vignette covers temporary moves, recovery,
  and migration from 0.1.0.
- [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
  now warns when `method = "geometric"` gives 0 because a transition has
  a ratio of 0. The warning names the grades affected. The result is
  still 0.
- [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
  now warns when `method = "last"` uses an older ratio because the
  latest one is missing or `NaN`. The warning names the grades affected
  and the years used. The result is unchanged.
- When a grade with no students makes a ratio infinite or `NaN`,
  [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
  now names the grades and years in its warning and suggests what to do.
  Its help explains how each `method` treats these ratios.
- Errors for `ratios` rows that don’t form a single chain of grades now
  say how to fix the rows. They used to suggest `grade_order`, which
  can’t fix them.
- [`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
  now warns when every `recovery` value is above 0 and below 5, because
  these may be multipliers left over from 0.1.0. The warning shows how
  to convert them to yearly school totals. The schedule itself is
  unchanged.
- enrollcast now needs cli 3.6.1 and rlang 1.1.1 or later.

## enrollcast 0.2.0

CRAN release: 2026-10-24

- [`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
  now moves classes up and adds a new entry class every year, including
  swing and recovery years
  ([\#8](https://github.com/localopen/enrollcast/issues/8)). Swing years
  are rescaled to the base total and recovery years to the totals you
  supply, and the rescaled grades are the ones that move up the next
  year. After recovery nothing is rescaled: the projection continues
  from the recovered grades with the supplied entry values.
- Breaking:
  [`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)’s
  `recovery` now takes annual school totals instead of multipliers,
  grade-specific recovery matrices are no longer accepted, and `entry`
  must cover the whole horizon. The vignette shows how to convert older
  calls.
- [`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)’s
  `ratios` can be a list with one ratios table or projection matrix per
  year, for ratios that change or grades that open later.
- Schedule steps accept an optional `total` that rescales that year’s
  grades; `"base"` means the base-year total. The rescaled grades carry
  into the next step.

## enrollcast 0.1.0

CRAN release: 2026-08-26

- Initial CRAN release.
- [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
  computes progression ratios from historical grade-level enrollment,
  with mean, geometric, median, last, and weighted summaries. It warns
  about calendar-year gaps across the complete supplied history before
  `n_years` selects the most recent transitions.
- [`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md)
  places ratios on the sub-diagonal of a square projection matrix,
  leaving the entry-grade row at zero.
- [`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
  advances a base enrollment vector over an arbitrary horizon, from
  either ratios or a prebuilt schedule, overwriting the exogenous entry
  grade each year. Missing schedule coefficients are preserved with an
  aggregate warning rather than imputed.
- [`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
  builds per-year schedules that hold enrollment flat during swing
  years, apply recovery multipliers, then resume normal projection.
