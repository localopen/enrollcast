test_that("project_enrollment returns the canonical ordered projection", {
  base <- proj_base()[c(3, 1, 2), ]
  p <- project_enrollment(
    base,
    proj_ratios(),
    horizon = 2,
    entry = c(130, 140),
    start_year = 2023
  )
  expect_named(p, c("year", "grade", "enrollment"))
  expect_identical(
    p[c("year", "grade")],
    data.frame(
      year = rep(c(2024, 2025), each = 3),
      grade = rep(c("K", "1", "2"), times = 2)
    )
  )
  expect_type(p$enrollment, "double")
  expect_equal(
    p$enrollment,
    c(130, 111, 0.96783626 * 99, 140, 120.25, 0.96783626 * 111),
    tolerance = 1e-6
  )
})

test_that("omitting entry holds the entry grade constant", {
  p <- suppressWarnings(
    project_enrollment(proj_base(), proj_ratios(), horizon = 2)
  )
  expect_identical(p$enrollment[p$grade == "K"], c(120, 120))
})

test_that("start_year is derived from a base data frame carrying a year", {
  base <- data.frame(
    year = 2023,
    grade = c("K", "1", "2"),
    enrollment = c(120, 99, 91)
  )
  p <- project_enrollment(base, proj_ratios(), horizon = 1, entry = 130)
  expect_identical(unique(p$year), 2024)
})

test_that("without any year, output years are 1..horizon", {
  p <- project_enrollment(
    proj_base(),
    proj_ratios(),
    horizon = 2,
    entry = c(130, 140)
  )
  expect_identical(unique(p$year), 1:2)
})

test_that("a named numeric vector works as base", {
  v <- c(K = 120, `1` = 99, `2` = 91)
  p <- project_enrollment(
    v,
    proj_ratios(),
    horizon = 1,
    entry = 130,
    start_year = 2023
  )
  expect_equal(p$enrollment[p$grade == "1"], 111)
})

test_that("omitting entry warns", {
  expect_snapshot(
    invisible(project_enrollment(proj_base(), proj_ratios(), horizon = 2))
  )
  expect_warning(
    project_enrollment(proj_base(), proj_ratios(), horizon = 2),
    class = "enrollcast_warning_entry_missing"
  )
})

test_that("entry length must equal horizon", {
  expect_enrollcast_error(
    project_enrollment(
      proj_base(),
      proj_ratios(),
      horizon = 3,
      entry = c(130, 140)
    ),
    class = "enrollcast_error_entry_length"
  )
})

test_that("horizon must be a positive integer", {
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = 0, entry = 1),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = 1.5, entry = 1),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(
      proj_base(),
      proj_ratios(),
      horizon = .Machine$integer.max + 1,
      entry = 1
    ),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = NA_real_),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = Inf),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = "1"),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = c(1, 2)),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = NULL),
    class = "enrollcast_error_horizon"
  )
  expect_enrollcast_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = matrix(0)),
    class = "enrollcast_error_horizon"
  )
  expect_error(
    project_enrollment(proj_base(), proj_ratios(), horizon = NaN),
    class = "enrollcast_error_horizon"
  )
})

test_that("entry accepts a data frame", {
  p <- project_enrollment(
    proj_base(),
    proj_ratios(),
    horizon = 2,
    entry = data.frame(enrollment = c(130, 140)),
    start_year = 2023
  )
  expect_identical(p$enrollment[p$year == 2024 & p$grade == "K"], 130)
  expect_identical(p$enrollment[p$year == 2025 & p$grade == "K"], 140)
})

test_that("projection carries state across three years", {
  p <- project_enrollment(
    proj_base(),
    proj_ratios(),
    horizon = 3,
    entry = c(130, 140, 150),
    start_year = 2023
  )
  expect_identical(unique(p$year), c(2024, 2025, 2026))
  expect_equal(p$enrollment[p$year == 2026 & p$grade == "1"], 0.925 * 140)
})

test_that("base enrollment cannot contain NA", {
  v <- c(K = NA_real_, `1` = 99, `2` = 91)
  expect_enrollcast_error(
    project_enrollment(v, proj_ratios(), horizon = 1, entry = 130),
    class = "enrollcast_error_base_values"
  )
})

test_that("start_year must be one finite integer", {
  invalid <- list(c(2022, 2023), "2023", NA_real_, Inf, 2023.5)
  for (start_year in invalid) {
    expect_error(
      project_enrollment(
        proj_base(),
        proj_ratios(),
        horizon = 1,
        entry = 130,
        start_year = start_year
      ),
      class = "enrollcast_error_start_year",
      info = sprintf("start_year: %s", toString(start_year))
    )
  }
  expect_snapshot(
    project_enrollment(
      proj_base(),
      proj_ratios(),
      horizon = 1,
      entry = 130,
      start_year = 2023.5
    ),
    error = TRUE
  )
})

test_that("start_year must be within the R integer range", {
  expect_enrollcast_error(
    project_enrollment(
      proj_base(),
      proj_ratios(),
      horizon = 1,
      entry = 130,
      start_year = .Machine$integer.max + 1
    ),
    class = "enrollcast_error_start_year"
  )

  expect_error(
    project_enrollment(
      proj_base(),
      proj_ratios(),
      horizon = 1,
      entry = 130,
      start_year = .Machine$integer.max
    ),
    class = "enrollcast_error_start_year"
  )

  base <- transform(proj_base(), year = .Machine$integer.max + 1)
  expect_error(
    project_enrollment(base, proj_ratios(), horizon = 1, entry = 130),
    class = "enrollcast_error_base_year"
  )

  base <- transform(proj_base(), year = .Machine$integer.max)
  expect_enrollcast_error(
    project_enrollment(base, proj_ratios(), horizon = 1, entry = 130),
    class = "enrollcast_error_base_year"
  )
})

test_that("invalid base years do not fall back to relative years", {
  base <- transform(proj_base(), year = "spring")
  expect_enrollcast_error(
    project_enrollment(base, proj_ratios(), horizon = 1, entry = 130),
    class = "enrollcast_error_base_year"
  )
})

test_that("a constant schedule reproduces the ratios path", {
  r <- proj_ratios()
  m <- progression_matrix(r)
  entry <- c(130, 140)
  sched <- lapply(entry, function(e) list(matrix = m, entry = e))
  p_sched <- project_enrollment(
    proj_base(),
    schedule = sched,
    start_year = 2023
  )
  p_ratio <- project_enrollment(
    proj_base(),
    r,
    horizon = 2,
    entry = entry,
    start_year = 2023
  )
  expect_identical(p_sched, p_ratio)
})

test_that("schedule path realigns a reordered base", {
  m <- progression_matrix(proj_ratios())
  sched <- list(list(matrix = m, entry = 130))
  reordered <- c(`2` = 91, K = 120, `1` = 99)
  p <- project_enrollment(reordered, schedule = sched, start_year = 2023)
  # 0.925 * 120, correctly aligned
  expect_equal(p$enrollment[p$grade == "1"], 111)
})

test_that("hand-built identity+diag schedule runs", {
  m <- progression_matrix(proj_ratios())
  ident <- diag(3)
  dimnames(ident) <- dimnames(m)
  scale <- diag(rep(1.1, 3))
  dimnames(scale) <- dimnames(m)
  sched <- list(
    list(matrix = ident, entry = NULL),
    list(matrix = scale, entry = NULL)
  )
  p <- project_enrollment(c(K = 80, `1` = 66, `2` = 60), schedule = sched)
  expect_identical(p$enrollment[p$year == 1 & p$grade == "K"], 80)
  expect_equal(p$enrollment[p$year == 2 & p$grade == "K"], 88)
})

test_that("schedule and ratios are mutually exclusive", {
  m <- progression_matrix(proj_ratios())
  sched <- list(list(matrix = m, entry = 130))
  expect_enrollcast_error(
    project_enrollment(proj_base(), ratios = proj_ratios(), schedule = sched),
    class = "enrollcast_error_conflicting_args"
  )
})

test_that("project_enrollment needs ratios or a schedule", {
  expect_enrollcast_error(
    project_enrollment(proj_base(), horizon = 2),
    class = "enrollcast_error_missing_input"
  )
})

test_that("horizon must match schedule length when both are given", {
  m <- progression_matrix(proj_ratios())
  sched <- list(list(matrix = m, entry = 130))
  expect_enrollcast_error(
    project_enrollment(proj_base(), schedule = sched, horizon = 2),
    class = "enrollcast_error_horizon_schedule_mismatch"
  )
})

test_that("explicit schedule horizon is validated before comparison", {
  m <- progression_matrix(proj_ratios())
  sched <- list(list(matrix = m, entry = 130))
  for (horizon in list(NA_real_, Inf, 1.5, "1")) {
    expect_error(
      project_enrollment(proj_base(), schedule = sched, horizon = horizon),
      class = "enrollcast_error_horizon"
    )
  }
})

test_that("schedule matrices must contain valid numeric values", {
  valid <- progression_matrix(proj_ratios())
  expect_snapshot(
    project_enrollment(
      proj_base(),
      schedule = list(list(matrix = replace(valid, 1, Inf)))
    ),
    error = TRUE
  )
  invalid <- list(
    matrix(TRUE, 3, 3, dimnames = dimnames(valid)),
    matrix("1", 3, 3, dimnames = dimnames(valid)),
    replace(valid, 1, Inf),
    replace(valid, 1, -Inf),
    replace(valid, 1, -1)
  )
  for (m in invalid) {
    expect_error(
      project_enrollment(proj_base(), schedule = list(list(matrix = m))),
      class = "enrollcast_error_step_values"
    )
  }
})

test_that("schedule matrices allow NA coefficients", {
  valid <- progression_matrix(proj_ratios())
  missing <- valid
  missing["2", "1"] <- NA_real_
  schedule <- list(list(matrix = missing, entry = 130))

  expect_warning(
    project_enrollment(proj_base(), schedule = schedule),
    class = "enrollcast_warning_schedule_na"
  )
  result <- suppressWarnings(
    project_enrollment(proj_base(), schedule = schedule)
  )

  expect_true(is.na(result$enrollment[result$grade == "2"]))
  expect_snapshot(
    invisible(project_enrollment(proj_base(), schedule = schedule))
  )
})

test_that("schedule matrices allow NaN coefficients", {
  valid <- progression_matrix(proj_ratios())
  undefined <- valid
  undefined["2", "1"] <- NaN

  expect_warning(
    project_enrollment(
      proj_base(),
      schedule = list(list(matrix = undefined, entry = 130))
    ),
    class = "enrollcast_warning_schedule_na"
  )
  result <- suppressWarnings(project_enrollment(
    proj_base(),
    schedule = list(list(matrix = undefined, entry = 130))
  ))

  expect_true(is.na(result$enrollment[result$grade == "2"]))
})

test_that("schedule matrices allow missing coefficients with one warning", {
  valid <- progression_matrix(proj_ratios())
  missing <- valid
  missing["2", "1"] <- NA_real_
  undefined <- valid
  undefined["2", "1"] <- NaN
  schedule <- list(
    list(matrix = missing, entry = 130),
    list(matrix = undefined, entry = 140)
  )

  expect_no_warning(
    expect_warning(
      project_enrollment(proj_base(), schedule = schedule),
      class = "enrollcast_warning_schedule_na"
    )
  )
  expect_snapshot(
    invisible(project_enrollment(proj_base(), schedule = schedule))
  )
})

test_that("schedule structural errors pre-empt missing-value warnings", {
  valid <- progression_matrix(proj_ratios())
  missing <- valid
  missing["2", "1"] <- NA_real_
  inconsistent <- valid
  dimnames(inconsistent) <- list(
    c("PK", "K", "1"),
    c("PK", "K", "1")
  )
  schedule <- list(
    list(matrix = missing, entry = 130),
    list(matrix = inconsistent, entry = 140)
  )

  expect_no_warning(
    expect_error(
      check_schedule(schedule),
      class = "enrollcast_error_schedule_inconsistent"
    )
  )
})

test_that("swing schedules preserve missing ratios through projection", {
  ratios <- proj_ratios()
  ratios$ratio[2] <- NA_real_
  direct <- suppressWarnings(
    project_enrollment(
      proj_base(),
      ratios,
      horizon = 2,
      entry = c(130, 140)
    )
  )

  expect_warning(
    swing_schedule(
      ratios,
      horizon = 2,
      swing_years = 0,
      recovery = numeric(0),
      entry = c(130, 140)
    ),
    class = "enrollcast_warning_ratio_na"
  )
  schedule <- suppressWarnings(swing_schedule(
    ratios,
    horizon = 2,
    swing_years = 0,
    recovery = numeric(0),
    entry = c(130, 140)
  ))
  expect_warning(
    project_enrollment(proj_base(), schedule = schedule),
    class = "enrollcast_warning_schedule_na"
  )
  scheduled <- suppressWarnings(
    project_enrollment(proj_base(), schedule = schedule)
  )

  expect_equal(scheduled, direct)
  expect_true(all(is.na(scheduled$enrollment[scheduled$grade == "2"])))
})

test_that("schedule matrix grade names must be present and unique", {
  valid <- progression_matrix(proj_ratios())
  missing_colnames <- valid
  colnames(missing_colnames) <- NULL
  duplicate <- valid
  dimnames(duplicate) <- list(c("K", "K", "2"), c("K", "K", "2"))
  empty <- valid
  dimnames(empty) <- list(c("K", "", "2"), c("K", "", "2"))
  for (m in list(missing_colnames, duplicate, empty)) {
    expect_error(
      project_enrollment(proj_base(), schedule = list(list(matrix = m))),
      class = "enrollcast_error_step_dimnames"
    )
  }
})

test_that("schedule accepts list subclasses", {
  m <- progression_matrix(proj_ratios())
  ordinary <- list(list(matrix = m, entry = 130))
  subclassed <- structure(
    list(structure(list(matrix = m, entry = 130), class = "schedule_step")),
    class = "projection_schedule"
  )
  expect_identical(
    project_enrollment(proj_base(), schedule = subclassed),
    project_enrollment(proj_base(), schedule = ordinary)
  )
})

# --- Internal helper tests ---

test_that("check_step rejects a non-list step", {
  expect_enrollcast_error(
    check_step("not a list"),
    class = "enrollcast_error_step_shape"
  )
})

test_that("check_step rejects a non-square matrix", {
  m <- progression_matrix(proj_ratios())
  expect_enrollcast_error(
    check_step(list(matrix = m[, 1, drop = FALSE])),
    class = "enrollcast_error_step_not_square"
  )
})

test_that("check_step rejects a matrix with no row names", {
  m <- matrix(c(1, 0, 0.9, 0), nrow = 2, ncol = 2)
  colnames(m) <- c("K", "1")
  expect_enrollcast_error(
    check_step(list(matrix = m)),
    class = "enrollcast_error_step_dimnames"
  )
})

test_that("check_step rejects a matrix with mismatched row and col names", {
  m <- matrix(c(1, 0, 0.9, 0), nrow = 2, ncol = 2)
  rownames(m) <- c("K", "1")
  colnames(m) <- c("K", "2")
  expect_enrollcast_error(
    check_step(list(matrix = m)),
    class = "enrollcast_error_step_dimnames"
  )
})

test_that("check_step rejects an invalid step entry", {
  m <- progression_matrix(proj_ratios())
  expect_enrollcast_error(
    check_step(list(matrix = m, entry = c(1, 2))),
    class = "enrollcast_error_step_entry"
  )
  for (entry in list(NA_real_, Inf, -1)) {
    expect_error(
      check_step(list(matrix = m, entry = entry)),
      class = "enrollcast_error_step_entry"
    )
  }
})

test_that("check_schedule rejects a non-list schedule", {
  expect_enrollcast_error(
    check_schedule(42),
    class = "enrollcast_error_schedule_shape"
  )
})

test_that("check_schedule rejects an empty list", {
  expect_enrollcast_error(
    check_schedule(list()),
    class = "enrollcast_error_schedule_shape"
  )
})

test_that("check_schedule rejects inconsistent grade dimnames", {
  m1 <- progression_matrix(proj_ratios())
  m2 <- matrix(
    c(0, 0, 0.9, 0, 0, 0.95, 0, 0, 0),
    nrow = 3,
    ncol = 3
  )
  rownames(m2) <- c("PK", "K", "1")
  colnames(m2) <- c("PK", "K", "1")
  sched <- list(
    list(matrix = m1, entry = NULL),
    list(matrix = m2, entry = NULL)
  )
  expect_enrollcast_error(
    check_schedule(sched),
    class = "enrollcast_error_schedule_inconsistent"
  )
})

test_that("schedule totals rescale after entry and feed the next step", {
  m <- progression_matrix(fixture_ratios())
  schedule <- list(
    list(matrix = m, entry = 80, total = 100),
    list(matrix = m, entry = 90, total = 300),
    list(matrix = m, entry = 100)
  )
  p <- project_enrollment(proj_base(), schedule = schedule)
  base <- stats::setNames(proj_base()$enrollment, proj_base()$grade)
  expect_equal(
    p$enrollment,
    as.vector(reference_carry(
      base,
      rep(list(m), 3),
      c(80, 90, 100),
      c(100, 300, NA)
    ))
  )
  expect_equal(sum(p$enrollment[p$year == 2]), 300)
  # A step without a total applies no adjustment, so its entry is as supplied.
  expect_equal(p$enrollment[p$year == 3][[1]], 100)
})

test_that("step totals are validated before projection", {
  m <- progression_matrix(fixture_ratios())
  expect_enrollcast_error(
    project_enrollment(
      proj_base(),
      schedule = list(list(matrix = m, entry = 130, total = Inf))
    ),
    class = "enrollcast_error_step_total"
  )
  for (total in list(
    NA_real_,
    NaN,
    -1,
    c(200, 300),
    TRUE,
    "200",
    "other",
    list(200)
  )) {
    expect_error(
      project_enrollment(
        proj_base(),
        schedule = list(list(matrix = m, entry = 130, total = total))
      ),
      class = "enrollcast_error_step_total"
    )
  }
})

test_that("a zero target empties the year and only later entry classes remain", {
  m <- progression_matrix(fixture_ratios())
  s <- swing_schedule(
    fixture_ratios(),
    horizon = 3,
    swing_years = 0,
    recovery = c(0, 300),
    entry = c(130, 140, 150)
  )
  p <- project_enrollment(proj_base(), schedule = s)
  expect_equal(p$enrollment[p$year == 1], c(0, 0, 0))
  # Only the new entry class is left to rescale to the next target.
  expect_equal(p$enrollment[p$year == 2], c(300, 0, 0))
  expect_equal(p$enrollment[p$year == 3], c(150, unname(m[2, 1]) * 300, 0))

  s[[2]]$total <- NULL
  p <- project_enrollment(proj_base(), schedule = s)
  expect_equal(p$enrollment[p$year == 2], c(140, 0, 0))
})

test_that("zero projections accept zero targets with an adjustment of one", {
  base <- c(K = 0, `1` = 0, `2` = 0)
  s <- swing_schedule(
    fixture_ratios(),
    horizon = 2,
    swing_years = 1,
    recovery = numeric(0),
    entry = c(0, 20)
  )
  p <- project_enrollment(base, schedule = s)
  expect_equal(p$enrollment, c(0, 0, 0, 20, 0, 0))
})

test_that("positive targets on a zero projection fail cleanly", {
  base <- c(K = 0, `1` = 0, `2` = 0)
  s <- swing_schedule(
    fixture_ratios(),
    horizon = 1,
    swing_years = 0,
    recovery = 100,
    entry = 0
  )
  expect_enrollcast_error(
    project_enrollment(base, schedule = s, start_year = 2026),
    class = "enrollcast_error_projection_total"
  )
})

test_that("targets do not hide missing or infinite projected totals", {
  ratios <- fixture_ratios()
  ratios$ratio[2] <- NA_real_
  s <- suppressWarnings(swing_schedule(
    ratios,
    horizon = 1,
    swing_years = 0,
    recovery = 300,
    entry = 130
  ))
  expect_enrollcast_error(
    suppressWarnings(project_enrollment(proj_base(), schedule = s)),
    class = "enrollcast_error_projection_total"
  )

  m <- progression_matrix(fixture_ratios())
  m[2, 1] <- 2
  expect_error(
    project_enrollment(
      c(K = .Machine$double.xmax, `1` = 0, `2` = 0),
      schedule = list(list(matrix = m, entry = 0, total = 300))
    ),
    class = "enrollcast_error_projection_total"
  )
  # Named values keep the snapshot portable: R parses 1e-300 slightly
  # differently on macOS arm64, which changes how the literal deparses.
  tiny <- 1e-300
  huge <- 1e300
  expect_enrollcast_error(
    project_enrollment(
      c(K = 0, `1` = 0, `2` = 0),
      schedule = list(list(matrix = m, entry = tiny, total = huge))
    ),
    class = "enrollcast_error_projection_total"
  )
  # The factor underflowing to zero must not silently empty the school.
  expect_enrollcast_error(
    project_enrollment(
      c(K = huge, `1` = 0, `2` = 0),
      schedule = list(list(matrix = m, entry = 0, total = tiny))
    ),
    class = "enrollcast_error_projection_total"
  )
  # Each per-grade product can underflow even when the factor does not.
  smallest <- 5e-324
  expect_enrollcast_error(
    project_enrollment(
      c(K = 0.5, `1` = 0, `2` = 0),
      schedule = list(list(matrix = m / 2, entry = 0.5, total = smallest))
    ),
    class = "enrollcast_error_projection_total"
  )
})
