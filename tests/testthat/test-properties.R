# Property-based tests (issue #14). Each test states a rule from the projection
# invariants in AGENTS.md, and hedgehog checks it against randomly generated
# inputs. A failure reports the smallest counterexample hedgehog can find.
#
# The number of cases per property follows `options(hedgehog.tests = )`
# (hedgehog's default is 100). Raise it locally for a longer search.

skip_if_not_installed("hedgehog")

# Grade labels for a school with `g` grades: K, 1, 2, ...
prop_grades <- function(g) c("K", as.character(seq_len(g - 1)))

# A consecutive-grade ratios table for the given labels.
prop_ratios <- function(grades, ratio) {
  data.frame(
    grade_from = grades[-length(grades)],
    grade_to = grades[-1],
    ratio = ratio
  )
}

# The output enrollment as a grade-by-year matrix.
prop_matrix <- function(p, g) matrix(p$enrollment, nrow = g)

# A school with 2-8 grades projected 1-6 years. Entry values are positive so a
# projected year always has a positive total.
gen_projection <- hedgehog::generate(
  for (d in list(
    g = hedgehog::gen.element(2:8),
    h = hedgehog::gen.element(1:6)
  )) {
    list(
      base = hedgehog::gen.c(of = d$g, hedgehog::gen.unif(0, 2000)),
      ratio = hedgehog::gen.c(of = d$g - 1, hedgehog::gen.unif(0, 1.5)),
      entry = hedgehog::gen.c(of = d$h, hedgehog::gen.unif(1, 500))
    )
  }
)

# A projection run with a swing period, recovery targets and free years after.
gen_swing <- hedgehog::generate(
  for (d in list(
    g = hedgehog::gen.element(2:8),
    s = hedgehog::gen.element(0:3),
    r = hedgehog::gen.element(0:3),
    after = hedgehog::gen.element(0:2)
  )) {
    list(
      base = hedgehog::gen.c(of = d$g, hedgehog::gen.unif(1, 2000)),
      ratio = hedgehog::gen.c(of = d$g - 1, hedgehog::gen.unif(0, 1.5)),
      swing_years = hedgehog::gen.pure(d$s),
      recovery = if (d$r == 0) {
        hedgehog::gen.pure(numeric(0))
      } else {
        hedgehog::gen.c(of = d$r, hedgehog::gen.unif(0, 10000))
      },
      entry = hedgehog::gen.c(
        of = max(d$s + d$r + d$after, 1),
        hedgehog::gen.unif(1, 500)
      )
    )
  }
)

test_that("output has one row per grade and projected year", {
  hedgehog::forall(
    gen_projection,
    function(base, ratio, entry) {
      grades <- prop_grades(length(base))
      p <- project_enrollment(
        stats::setNames(base, grades),
        prop_ratios(grades, ratio),
        horizon = length(entry),
        entry = entry,
        start_year = 2020L
      )
      expect_identical(names(p), c("year", "grade", "enrollment"))
      expect_identical(
        p$year,
        rep(2020L + seq_along(entry), each = length(grades))
      )
      expect_identical(p$grade, rep(grades, times = length(entry)))
    },
    curry = TRUE
  )
})

test_that("projections are never negative", {
  hedgehog::forall(
    gen_projection,
    function(base, ratio, entry) {
      grades <- prop_grades(length(base))
      p <- project_enrollment(
        stats::setNames(base, grades),
        prop_ratios(grades, ratio),
        horizon = length(entry),
        entry = entry
      )
      expect_true(all(p$enrollment >= 0))
    },
    curry = TRUE
  )
})

test_that("each grade is its feeder grade from last year times the ratio", {
  hedgehog::forall(
    gen_projection,
    function(base, ratio, entry) {
      g <- length(base)
      grades <- prop_grades(g)
      p <- project_enrollment(
        stats::setNames(base, grades),
        prop_ratios(grades, ratio),
        horizon = length(entry),
        entry = entry
      )
      out <- prop_matrix(p, g)
      before <- unname(cbind(base, out[, -ncol(out), drop = FALSE]))
      expect_identical(out[1, ], entry)
      expect_equal(out[-1, , drop = FALSE], ratio * before[-g, , drop = FALSE])
    },
    curry = TRUE
  )
})

test_that("a step total rescales grades to the target, keeping proportions", {
  hedgehog::forall(
    list(
      base = gen_projection,
      total = hedgehog::gen.unif(0, 10000)
    ),
    function(base, total) {
      g <- length(base$base)
      grades <- prop_grades(g)
      m <- progression_matrix(prop_ratios(grades, base$ratio), grades)
      start <- stats::setNames(base$base, grades)
      p <- project_enrollment(
        start,
        schedule = list(list(
          matrix = m,
          entry = base$entry[[1]],
          total = total
        ))
      )
      unscaled <- unname(drop(m %*% start))
      unscaled[[1]] <- base$entry[[1]]

      expect_equal(sum(p$enrollment), total)
      expect_equal(
        p$enrollment * sum(unscaled),
        unscaled * total
      )
    },
    curry = TRUE
  )
})

test_that("swing years keep the base total and recovery years hit targets", {
  hedgehog::forall(
    gen_swing,
    function(base, ratio, swing_years, recovery, entry) {
      g <- length(base)
      grades <- prop_grades(g)
      start <- stats::setNames(base, grades)
      ratios <- prop_ratios(grades, ratio)
      s <- swing_schedule(
        ratios,
        horizon = length(entry),
        swing_years = swing_years,
        recovery = recovery,
        entry = entry,
        grade_order = grades
      )
      p <- project_enrollment(start, schedule = s)
      out <- prop_matrix(p, g)
      totals <- colSums(out)
      targets <- c(rep(sum(base), swing_years), recovery)
      n_targets <- length(targets)

      expect_equal(totals[seq_len(n_targets)], targets)

      # Years after the last target are not rescaled: they progress from the
      # previous year's grades with the supplied entry value.
      later <- setdiff(seq_along(entry), seq_len(n_targets))
      m <- progression_matrix(ratios, grades)
      for (h in later) {
        prev <- if (h == 1) start else out[, h - 1]
        expected <- drop(m %*% prev)
        expected[[1]] <- entry[[h]]
        expect_equal(out[, h], unname(expected))
      }
    },
    curry = TRUE
  )
})

# Counts and targets span 300 orders of magnitude, far beyond any real school.
# The range stops at 1e-150 and 1e150 so that `total / sum(n)` keeps full
# precision. Below about 2e-308 the factor itself loses digits, and the rescaled
# sum can miss the target.
test_that("rescaling hits the target across extreme magnitudes", {
  gen_magnitude <- hedgehog::gen.with(
    hedgehog::gen.unif(-150, 150),
    function(e) 10^e
  )
  hedgehog::forall(
    list(
      n = hedgehog::gen.c(gen_magnitude, from = 1, to = 20),
      total = gen_magnitude
    ),
    function(n, total) {
      scaled <- rescale_to_total(total, n, 2020L)
      expect_true(all(scaled >= 0))
      expect_lt(abs(sum(scaled) - total) / total, 1e-12)
    }
  )
})
