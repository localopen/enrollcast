test_that("progression_ratios returns the canonical ordered structure", {
  fx <- enrollcast_fixture()
  r <- progression_ratios(fx[c(9, 2, 7, 1, 5, 3, 8, 4, 6), ])

  expect_named(r, c("grade_from", "grade_to", "ratio"))
  expect_identical(
    r[c("grade_from", "grade_to")],
    data.frame(
      grade_from = c("K", "1"),
      grade_to = c("1", "2")
    )
  )
  expect_type(r$ratio, "double")
  expect_equal(r$ratio, c(0.925, (88 / 90 + 91 / 95) / 2))
})

test_that("data must be a data frame or subclass", {
  fx <- enrollcast_fixture()
  invalid <- list(
    as.list(fx),
    as.matrix(fx),
    c(year = 2021, grade = 1, enrollment = 100),
    NULL
  )
  for (data in invalid) {
    expect_error(
      progression_ratios(data),
      class = "enrollcast_error_data_type"
    )
  }
  expect_snapshot(progression_ratios(as.list(fx)), error = TRUE)

  subclass <- structure(fx, class = c("enrollcast_test_df", "data.frame"))
  expect_equal(
    progression_ratios(subclass),
    progression_ratios(fx)
  )
})

test_that("geometric, median, and last methods work", {
  fx <- enrollcast_fixture()
  expect_equal(
    progression_ratios(fx, method = "geometric")$ratio[1],
    sqrt(0.95 * 0.9)
  )
  expect_equal(progression_ratios(fx, method = "median")$ratio[1], 0.925)
  expect_equal(progression_ratios(fx, method = "last")$ratio, c(0.9, 91 / 95))
})

test_that("geometric warns and returns 0 when a transition ratio is 0", {
  fx <- enrollcast_fixture()
  fx$enrollment[fx$grade == "1" & fx$year == 2022] <- 0
  # Drop grade 2 so that the empty grade 1 has no grade to feed.
  fx <- fx[fx$grade != "2", ]
  expect_enrollcast_warning(
    progression_ratios(fx, method = "geometric"),
    class = "enrollcast_warning_geometric_zero"
  )
  expect_no_warning(progression_ratios(fx, method = "mean"))
  # "last" can also give 0, but that isn't a geometric mean.
  latest_empty <- enrollcast_fixture()
  latest_empty$enrollment[
    latest_empty$grade == "1" & latest_empty$year == 2023
  ] <- 0
  expect_no_warning(progression_ratios(latest_empty, method = "last"))
  # The transition with the 0 is outside the window.
  expect_no_warning(progression_ratios(fx, method = "geometric", n_years = 1))
})

test_that("geometric names all affected grades in one warning", {
  grades <- c("K", 1:12)
  history <- data.frame(
    year = rep(2021:2023, each = 13),
    grade = factor(rep(grades, 3), levels = grades),
    enrollment = c(rep(100, 13), 95, rep(90, 12), 95, rep(0, 12))
  )
  expect_no_warning(
    expect_warning(
      r <- progression_ratios(history, method = "geometric"),
      class = "enrollcast_warning_geometric_zero"
    )
  )
  expect_identical(r$ratio, rep(0, 12))
  expect_snapshot(invisible(progression_ratios(history, method = "geometric")))
})

test_that("weighted method uses most-recent-first weights", {
  r <- progression_ratios(
    enrollcast_fixture(),
    method = "weighted",
    weights = c(2, 1)
  )
  expect_equal(r$ratio[1], (0.9 * 2 + 0.95 * 1) / 3)
})

test_that("n_years restricts to the most recent transitions", {
  r <- progression_ratios(enrollcast_fixture(), n_years = 1)
  expect_equal(r$ratio, c(0.9, 91 / 95))
})

test_that("column names are overridable", {
  fx <- enrollcast_fixture()
  names(fx) <- c("yr", "gr", "n")
  r <- progression_ratios(fx, year = "yr", grade = "gr", enrollment = "n")
  expect_equal(r$ratio[1], 0.925)
})

test_that("column selectors are distinct non-missing character scalars", {
  fx <- enrollcast_fixture()
  invalid <- list(
    list(year = NA_character_, grade = "grade", enrollment = "enrollment"),
    list(year = c("year", "yr"), grade = "grade", enrollment = "enrollment"),
    list(year = 1, grade = "grade", enrollment = "enrollment"),
    list(year = "year", grade = "year", enrollment = "enrollment")
  )
  for (args in invalid) {
    expect_error(
      do.call(progression_ratios, c(list(data = fx), args)),
      class = "enrollcast_error_column_selector"
    )
  }
  expect_enrollcast_error(
    progression_ratios(fx, year = "year", grade = "year"),
    class = "enrollcast_error_column_selector"
  )
})

test_that("non-numeric enrollment is rejected", {
  fx <- enrollcast_fixture()
  fx$enrollment <- as.character(fx$enrollment)
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_enrollment_type"
  )
})

test_that("missing columns are reported", {
  expect_enrollcast_error(
    progression_ratios(data.frame(a = 1)),
    class = "enrollcast_error_missing_columns"
  )
})

test_that("non-consecutive years yield no transitions", {
  fx <- enrollcast_fixture()
  fx <- fx[fx$year != 2022, ]
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_no_transitions"
  )
})

test_that("partial year gaps warn and use only adjacent transitions", {
  history <- data.frame(
    year = rep(c(2020, 2021, 2023, 2024), each = 3),
    grade = factor(
      rep(c("K", "1", "2"), times = 4),
      levels = c("K", "1", "2")
    ),
    enrollment = c(
      100,
      80,
      60,
      110,
      90,
      70,
      200,
      150,
      100,
      220,
      165,
      120
    )
  )

  expect_snapshot(invisible(progression_ratios(history)))
  expect_warning(
    progression_ratios(history),
    class = "enrollcast_warning_year_gaps"
  )
  ratios <- suppressWarnings(progression_ratios(history))
  expect_equal(ratios$ratio, c((0.9 + 0.825) / 2, (0.875 + 0.8) / 2))

  recent <- suppressWarnings(progression_ratios(history, n_years = 1))
  expect_equal(recent$ratio, c(0.825, 0.8))
  expect_no_warning(progression_ratios(enrollcast_fixture()))
})

test_that("multiple year gaps are reported in one warning", {
  history <- data.frame(
    year = rep(c(2020, 2022, 2023, 2025, 2026), each = 3),
    grade = factor(
      rep(c("K", "1", "2"), times = 5),
      levels = c("K", "1", "2")
    ),
    enrollment = seq_len(15) + 100
  )

  expect_no_warning(
    expect_warning(
      progression_ratios(history),
      class = "enrollcast_warning_year_gaps"
    )
  )
  expect_snapshot(invisible(progression_ratios(history)))
})

test_that("duplicate grade-year rows are rejected", {
  fx <- rbind(enrollcast_fixture(), enrollcast_fixture()[1, ])
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_duplicate_rows"
  )
})

test_that("negative enrollment is rejected", {
  fx <- enrollcast_fixture()
  fx$enrollment[1] <- -5
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_enrollment_negative"
  )
})

test_that("non-finite historical enrollment is rejected but NA is allowed", {
  for (value in c(NaN, Inf, -Inf)) {
    fx <- enrollcast_fixture()
    fx$enrollment[1] <- value
    expect_error(
      progression_ratios(fx),
      class = "enrollcast_error_enrollment_nonfinite"
    )
  }
  fx <- enrollcast_fixture()
  fx$enrollment[1] <- Inf
  expect_snapshot(progression_ratios(fx), error = TRUE)

  fx$enrollment[1] <- NA_real_
  expect_no_error(progression_ratios(fx))
})

test_that("fewer than two grades is rejected", {
  fx <- enrollcast_fixture()
  fx <- fx[fx$grade == "K", ]
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_too_few_grades"
  )
})

test_that("all-missing grades are rejected as missing", {
  fx <- enrollcast_fixture()
  fx$grade <- NA_character_
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_grade_na"
  )
})

test_that("non-numeric year is rejected", {
  fx <- enrollcast_fixture()
  fx$year <- as.character(fx$year)
  fx$year[1] <- "spring"
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_year_type"
  )
})

test_that("years must coerce to finite integers", {
  for (value in c(NA_character_, "Inf", "-Inf", "2021.5")) {
    fx <- enrollcast_fixture()
    fx$year <- as.character(fx$year)
    fx$year[1] <- value
    expect_error(progression_ratios(fx), class = "enrollcast_error_year_type")
  }
  fx <- enrollcast_fixture()
  fx$year <- as.character(fx$year)
  fx$year[1] <- "2021.5"
  expect_snapshot(progression_ratios(fx), error = TRUE)
})

test_that("duplicate grade-year rows are detected after year coercion", {
  fx <- enrollcast_fixture()
  extra <- fx[1, ]
  fx$year <- as.character(fx$year)
  extra$year <- "02021"
  expect_error(
    progression_ratios(rbind(fx, extra)),
    class = "enrollcast_error_duplicate_rows"
  )
})

test_that("grade_order overrides factor levels", {
  fx <- enrollcast_fixture()
  fx$grade <- as.character(fx$grade)
  r <- progression_ratios(fx, grade_order = c("K", "1", "2"))
  expect_identical(r$grade_from, c("K", "1"))
  expect_equal(r$ratio[1], 0.925)
})

test_that("grade_order rejects missing and duplicate grades", {
  expect_error(
    progression_ratios(enrollcast_fixture(), grade_order = c("K", "1", NA)),
    class = "enrollcast_error_grade_order_na"
  )
  expect_error(
    progression_ratios(
      enrollcast_fixture(),
      grade_order = c("K", "1", "2", "2")
    ),
    class = "enrollcast_error_grade_order_duplicate"
  )
})

test_that("weights are accepted only by the weighted method", {
  expect_enrollcast_error(
    progression_ratios(enrollcast_fixture(), method = "mean", weights = 1:2),
    class = "enrollcast_error_weights_unused"
  )
})

test_that("weighted method validates weight values", {
  invalid <- list("weights", c(1, NA), c(1, Inf), c(1, -1))
  for (weights in invalid) {
    expect_error(
      progression_ratios(
        enrollcast_fixture(),
        method = "weighted",
        weights = weights
      ),
      class = "enrollcast_error_weights_values",
      info = sprintf("weights: %s", toString(weights))
    )
  }
  expect_snapshot(
    progression_ratios(
      enrollcast_fixture(),
      method = "weighted",
      weights = c(1, -1)
    ),
    error = TRUE
  )
})

test_that("weighted method requires a positive weight sum", {
  expect_enrollcast_error(
    progression_ratios(
      enrollcast_fixture(),
      method = "weighted",
      weights = c(0, 0)
    ),
    class = "enrollcast_error_weights_sum"
  )
})

test_that("missing transitions are dropped for averaging methods", {
  fx <- enrollcast_fixture()
  fx <- fx[!(fx$grade == "1" & fx$year == 2022), ]
  r <- progression_ratios(fx)
  expect_equal(r$ratio[1], 99 / 110)
  expect_equal(r$ratio[2], 88 / 90)
})

test_that("last method skips a missing most-recent transition", {
  fx <- enrollcast_fixture()
  fx <- fx[!(fx$grade == "1" & fx$year == 2023), ]
  expect_enrollcast_warning(
    progression_ratios(fx, method = "last"),
    class = "enrollcast_warning_last_fallback"
  )
  r <- suppressWarnings(progression_ratios(fx, method = "last"))
  expect_equal(r$ratio[1], 95 / 100)
  expect_equal(r$ratio[2], 91 / 95)
  for (method in c("mean", "geometric", "median")) {
    expect_no_warning(progression_ratios(fx, method = method))
  }
  expect_no_warning(
    progression_ratios(fx, method = "weighted", weights = c(2, 1))
  )
})

test_that("last returns NA, as its warning says, when n_years = 1", {
  fx <- enrollcast_fixture()
  fx <- fx[!(fx$grade == "1" & fx$year == 2023), ]
  expect_no_warning(
    r <- progression_ratios(fx, method = "last", n_years = 1)
  )
  expect_identical(is.na(r$ratio), c(TRUE, FALSE))
  expect_equal(r$ratio[2], 91 / 95)

  p <- suppressWarnings(
    project_enrollment(proj_base(), r, horizon = 2, entry = c(100, 100))
  )
  missing <- p[is.na(p$enrollment), ]
  expect_identical(missing$grade[missing$year == min(p$year)], "1")
  expect_setequal(missing$grade[missing$year == max(p$year)], c("1", "2"))
})

test_that("last only falls back to transitions within n_years", {
  history <- data.frame(
    year = rep(2020:2023, each = 2),
    grade = rep(1:2, 4),
    enrollment = c(100, 90, 100, 80, 100, NA, 100, NA)
  )
  expect_warning(
    r <- progression_ratios(history, method = "last", n_years = 3),
    class = "enrollcast_warning_last_fallback"
  )
  expect_equal(r$ratio, 0.8)
  expect_no_warning(
    r <- progression_ratios(history, method = "last", n_years = 2)
  )
  expect_true(is.na(r$ratio))
})

test_that("last falls back past NaN but not past Inf", {
  fx <- enrollcast_fixture()
  fx$enrollment[fx$grade == "K" & fx$year == 2022] <- 0
  # A positive grade 1 count over an empty kindergarten is Inf.
  expect_no_warning(
    expect_warning(
      r <- progression_ratios(fx, method = "last"),
      class = "enrollcast_warning_undefined_ratios"
    )
  )
  expect_identical(r$ratio[1], Inf)

  fx$enrollment[fx$grade == "1" & fx$year == 2023] <- 0
  expect_warning(
    expect_warning(
      r <- progression_ratios(fx, method = "last"),
      class = "enrollcast_warning_undefined_ratios"
    ),
    class = "enrollcast_warning_last_fallback"
  )
  expect_equal(r$ratio, c(95 / 100, 91 / 95))
  expect_snapshot(progression_ratios(fx, method = "last"))
})

test_that("last treats the newest adjacent pair of years as the latest", {
  history <- data.frame(
    year = rep(c(2018, 2019, 2021, 2022, 2024), each = 2),
    grade = rep(1:2, 5),
    enrollment = c(100, 90, 100, 80, 100, 70, 100, 60, 100, 50)
  )
  expect_no_warning(
    expect_warning(
      r <- progression_ratios(history, method = "last"),
      class = "enrollcast_warning_year_gaps"
    )
  )
  expect_equal(r$ratio, 0.6)

  history$enrollment[history$grade == 2 & history$year == 2022] <- NA
  expect_warning(
    expect_warning(
      r <- progression_ratios(history, method = "last"),
      class = "enrollcast_warning_year_gaps"
    ),
    class = "enrollcast_warning_last_fallback"
  )
  expect_equal(r$ratio, 0.8)
  expect_snapshot(progression_ratios(history, method = "last"))
})

test_that("last names all affected grades in one warning", {
  grades <- c("K", 1:12)
  history <- data.frame(
    year = rep(2020:2023, each = 13),
    grade = factor(rep(grades, 4), levels = grades),
    enrollment = c(rep(100, 13), rep(90, 13), rep(81, 13), rep(NA, 13))
  )
  # Grades 1 and 2 have no 2022 count either, so they fall back further.
  history$enrollment[
    history$grade %in% c("1", "2") & history$year == 2022
  ] <- NA
  expect_no_warning(
    expect_warning(
      r <- progression_ratios(history, method = "last"),
      class = "enrollcast_warning_last_fallback"
    )
  )
  expect_equal(r$ratio, rep(0.9, 12))
  expect_snapshot(invisible(progression_ratios(history, method = "last")))
})

test_that("n_years must be a positive integer", {
  expect_enrollcast_error(
    progression_ratios(enrollcast_fixture(), n_years = 0),
    class = "enrollcast_error_n_years"
  )
})

test_that("zero feeder enrollment warns about non-finite ratios", {
  fx <- enrollcast_fixture()
  fx$enrollment[fx$grade == "K" & fx$year == 2022] <- 0
  expect_enrollcast_warning(
    progression_ratios(fx),
    class = "enrollcast_warning_undefined_ratios"
  )
})

test_that("finite enrollment overflow warns without asserting zero enrollment", {
  history <- data.frame(
    year = rep(2021:2022, each = 2),
    grade = factor(rep(c("K", "1"), 2), levels = c("K", "1")),
    enrollment = c(1e-300, 1, 1, 1e300)
  )
  expect_enrollcast_warning(
    progression_ratios(history),
    class = "enrollcast_warning_undefined_ratios"
  )
  r <- suppressWarnings(progression_ratios(history))
  expect_identical(r$ratio, Inf)
})

test_that("an undefined ratio names its grades and years", {
  # Positive / 0 is Inf; 0 / 0 is NaN.
  fx <- enrollcast_fixture()
  fx$enrollment[fx$grade == "K" & fx$year == 2021] <- 0
  expect_enrollcast_warning(
    progression_ratios(fx),
    class = "enrollcast_warning_undefined_ratios"
  )

  fx$enrollment[fx$grade == "1" & fx$year == 2022] <- 0
  fx$enrollment[fx$grade == "2" & fx$year == 2023] <- 0
  expect_enrollcast_warning(
    progression_ratios(fx),
    class = "enrollcast_warning_undefined_ratios"
  )
  # NaN is ignored, so each result is the other year's ratio.
  r <- suppressWarnings(progression_ratios(fx))
  expect_equal(r$ratio, c(99 / 110, 88 / 90))
})

test_that("only infinite ratios mention progression_matrix()", {
  has_hint <- function(ratio) {
    ratio_matrix <- matrix(
      c(ratio, 1),
      nrow = 1,
      dimnames = list("1", c("2022", "2023"))
    )
    w <- expect_warning(
      warn_undefined_ratios(ratio_matrix, c("K", "1")),
      class = "enrollcast_warning_undefined_ratios"
    )
    grepl("progression_matrix()", conditionMessage(w), fixed = TRUE)
  }
  expect_true(has_hint(Inf))
  expect_false(has_hint(NaN))
})

test_that("the suggested n_years is the largest that avoids the warning", {
  history <- data.frame(
    year = rep(2018:2023, each = 2),
    grade = factor(rep(c("K", "1"), 6), levels = c("K", "1")),
    enrollment = c(0, 90, 100, 91, 0, 92, 102, 93, 103, 94, 104, 95)
  )
  # K is empty in 2018 and 2020, so only the last two transitions are usable.
  expect_enrollcast_warning(
    progression_ratios(history),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_warning(
    progression_ratios(history, n_years = 3),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_no_warning(progression_ratios(history, n_years = 2))
  r <- progression_ratios(history, n_years = 2)
  expect_equal(r$ratio, mean(c(94 / 102, 95 / 103)))

  # An empty feeder in the latest transition can't be dropped with n_years.
  history$enrollment[history$year == 2022 & history$grade == "K"] <- 0
  w <- expect_warning(
    progression_ratios(history),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_no_match(conditionMessage(w), "n_years")
})

test_that("undefined ratios show the right years when a year is missing", {
  history <- data.frame(
    year = rep(c(2015, 2016, 2019, 2020, 2021), each = 2),
    grade = factor(rep(c("K", "1"), 5), levels = c("K", "1")),
    enrollment = c(100, 90, 101, 91, 0, 92, 102, 93, 103, 94)
  )
  w <- expect_warning(
    suppressWarnings(
      progression_ratios(history),
      classes = "enrollcast_warning_year_gaps"
    ),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_match(conditionMessage(w), "K -> 1 (2019 -> 2020)", fixed = TRUE)
  expect_match(conditionMessage(w), "n_years = 1", fixed = TRUE)
})

test_that("n_years isn't suggested if it would leave a grade with no ratio", {
  history <- data.frame(
    year = rep(2020:2023, each = 2),
    grade = factor(rep(c("K", "1"), 4), levels = c("K", "1")),
    enrollment = c(100, 80, 0, 90, 100, 95, 100, NA)
  )
  w <- expect_warning(
    progression_ratios(history),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_no_match(conditionMessage(w), "n_years")
})

test_that("n_years is suggested only if every pair with a ratio keeps one", {
  suggested <- function(ratio_matrix) {
    dimnames(ratio_matrix) <- list(
      seq_len(nrow(ratio_matrix)),
      2020 + seq_len(ncol(ratio_matrix))
    )
    w <- expect_warning(
      warn_undefined_ratios(ratio_matrix, 0:nrow(ratio_matrix)),
      class = "enrollcast_warning_undefined_ratios"
    )
    found <- regmatches(
      conditionMessage(w),
      regexpr("n_years = [0-9]+", conditionMessage(w))
    )
    if (length(found) == 0) "none" else found
  }
  # One of two pairs would lose its only ratio.
  expect_identical(suggested(rbind(c(Inf, 1), c(1, NA))), "none")
  expect_identical(suggested(rbind(c(Inf, NA), c(1, 1))), "none")
  # A pair that never had a ratio has nothing to lose.
  expect_identical(suggested(rbind(c(Inf, 1), c(NA, NA))), "n_years = 1")
  # Any later transition will do, not only the latest.
  expect_identical(suggested(rbind(c(Inf, 1, 1), c(1, 1, NA))), "n_years = 2")
  expect_identical(suggested(matrix(NaN, 1, 1)), "none")
})

test_that("n_years advice is suppressed for weighted summaries", {
  fx <- enrollcast_fixture()
  fx$enrollment[fx$grade == "K" & fx$year == 2021] <- 0
  w <- expect_warning(
    progression_ratios(fx, method = "weighted", weights = c(2, 1)),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_no_match(conditionMessage(w), "n_years")
  expect_no_warning(
    progression_ratios(fx, method = "weighted", weights = 2, n_years = 1)
  )
  w <- expect_warning(
    progression_ratios(fx),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_match(conditionMessage(w), "n_years = 1", fixed = TRUE)
  expect_no_match(conditionMessage(w), "weight")
})

test_that("zero weights can invalidate weighted n_years advice", {
  history <- data.frame(
    year = rep(2020:2023, each = 3),
    grade = factor(
      rep(c("K", "1", "2"), 4),
      levels = c("K", "1", "2")
    ),
    enrollment = c(
      0,
      80,
      60,
      100,
      90,
      70,
      100,
      95,
      80,
      100,
      100,
      NA
    )
  )
  w <- expect_warning(
    r <- progression_ratios(
      history,
      method = "weighted",
      weights = c(1, 0, 1)
    ),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_no_match(conditionMessage(w), "n_years")
  expect_equal(r$ratio, c(Inf, 70 / 80))

  # The suggested two-year window would give the only observed ratio for 1 -> 2
  # zero weight, because its latest ratio is missing.
  expect_no_warning(
    recent <- progression_ratios(
      history,
      method = "weighted",
      weights = c(1, 0),
      n_years = 2
    )
  )
  expect_equal(recent$ratio[1], 1)
  expect_identical(is.na(recent$ratio), c(FALSE, TRUE))
})

test_that("long lists of undefined ratios are cut after five", {
  undefined_ratios <- function(n) {
    # Two rows, so the listed order must go by grade and then by year.
    ratio_matrix <- matrix(
      1,
      nrow = 2,
      ncol = 4,
      dimnames = list(c("1", "2"), 2021:2024)
    )
    ratio_matrix[seq_len(n)] <- Inf
    ratio_matrix
  }
  expect_snapshot({
    warn_undefined_ratios(undefined_ratios(5), c("K", "1", "2"))
    warn_undefined_ratios(undefined_ratios(6), c("K", "1", "2"))
    warn_undefined_ratios(undefined_ratios(8), c("K", "1", "2"))
  })
})

test_that("grade labels are shown literally in the undefined-ratio warning", {
  ratio_matrix <- matrix(Inf, dimnames = list("{.val 1}", "2022"))
  w <- expect_warning(
    warn_undefined_ratios(ratio_matrix, c("{stop()}", "{.val 1}")),
    class = "enrollcast_warning_undefined_ratios"
  )
  expect_match(
    gsub("\\s+", " ", conditionMessage(w)),
    "{stop()} -> {.val 1} (2021 -> 2022)",
    fixed = TRUE
  )
})

test_that("infinite ratios affect each method as documented", {
  ratio <- function(x, method, weights = NULL) {
    summarise_ratios(matrix(x, nrow = 1), method, weights)
  }
  expect_identical(ratio(c(Inf, 0.9), "mean"), Inf)
  expect_identical(ratio(c(0.9, Inf), "median"), Inf)
  expect_identical(ratio(c(0.9, Inf, 1), "median"), 1)
  expect_identical(ratio(c(0.9, Inf), "geometric"), Inf)
  expect_identical(ratio(c(0.9, Inf), "last"), Inf)
  expect_identical(ratio(c(Inf, 0.9), "last"), 0.9)
  # Weights run newest first, so the second one belongs to the Inf ratio.
  expect_identical(ratio(c(Inf, 0.9), "weighted", c(1, 0.1)), Inf)
  expect_equal(ratio(c(Inf, 0.9), "weighted", c(1, 0)), 0.9)
})

test_that("progression_ratios errors on an unmatched (NA) grade", {
  fx <- enrollcast_fixture()
  fx$grade <- as.character(fx$grade)
  fx$grade[1] <- NA
  expect_enrollcast_error(
    progression_ratios(fx),
    class = "enrollcast_error_grade_na"
  )
})

test_that("character and factor years are ordered numerically", {
  ref <- progression_ratios(enrollcast_fixture())$ratio
  # Relabel years so lexical order ("10", "11", "9") differs from numeric order.
  remap <- c("2021" = "9", "2022" = "10", "2023" = "11")

  fx_chr <- enrollcast_fixture()
  fx_chr$year <- unname(remap[as.character(fx_chr$year)])
  expect_equal(progression_ratios(fx_chr)$ratio, ref)

  fx_fac <- enrollcast_fixture()
  fx_fac$year <- factor(
    unname(remap[as.character(fx_fac$year)]),
    levels = c("11", "9", "10")
  )
  expect_equal(progression_ratios(fx_fac)$ratio, ref)
})

test_that("an ordered grade factor is honoured without re-resolving order", {
  fx <- enrollcast_fixture()
  fx$grade <- ordered(as.character(fx$grade), levels = c("K", "1", "2"))
  expect_no_warning({
    r <- progression_ratios(fx)
  })
  expect_identical(r$grade_from, c("K", "1"))
  expect_equal(r$ratio[1], 0.925)
})

test_that("grade_order overrides ordered factor levels", {
  fx <- enrollcast_fixture()
  fx$grade <- ordered(as.character(fx$grade), levels = c("K", "1", "2"))
  r <- progression_ratios(fx, grade_order = c("2", "1", "K"))
  expect_identical(r$grade_from, c("2", "1"))
  expect_identical(r$grade_to, c("1", "K"))
})

test_that("unused levels in an ordered grade factor are dropped", {
  fx <- enrollcast_fixture()
  fx$grade <- ordered(
    as.character(fx$grade),
    levels = c("K", "1", "2", "3", "4")
  )
  expect_no_warning({
    r <- progression_ratios(fx)
  })
  expect_identical(r$grade_from, c("K", "1"))
  expect_identical(r$grade_to, c("1", "2"))
})

test_that("sparse history does not warn about missing grade-year cells", {
  fx <- enrollcast_fixture()
  fx <- fx[!(fx$grade == "1" & fx$year == 2022), ]
  expect_no_warning(progression_ratios(fx))
})
