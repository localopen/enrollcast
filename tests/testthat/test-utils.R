test_that("resolve_grade_order sorts numeric grades numerically", {
  expect_identical(resolve_grade_order(c(10, 2, 1)), c("1", "2", "10"))
})

test_that("summarise_ratios returns NA_real_ for all-NA rows", {
  R <- matrix(NA_real_, nrow = 1, ncol = 2, dimnames = list("1", NULL))
  methods <- c("mean", "median", "geometric", "last", "weighted")
  for (method in methods) {
    weights <- if (method == "weighted") c(1, 1) else NULL
    expect_identical(
      summarise_ratios(R, method, weights),
      c("1" = NA_real_)
    )
  }
})

test_that("summarise_ratios geometric warns only where the result is 0", {
  R <- rbind(
    "1" = c(0.9, 0, 1),
    "2" = c(0.9, 0.8, 1),
    "3" = c(Inf, 0, 1),
    "4" = c(NA, 0, 1),
    "5" = c(NaN, 0, 1),
    "6" = c(NA, 0.9, Inf),
    "7" = c(NA_real_, NA, NaN)
  )
  grade_order <- c("K", 1:7)
  warning <- expect_warning(
    res <- summarise_ratios(R, "geometric", grade_order = grade_order),
    class = "enrollcast_warning_geometric_zero"
  )
  expect_equal(res[c("1", "4", "5")], c("1" = 0, "4" = 0, "5" = 0))
  expect_equal(res[["2"]], 0.72^(1 / 3))
  expect_true(is.na(res[["3"]]))
  expect_identical(res[["6"]], Inf)
  expect_true(is.na(res[["7"]]))
  expect_match(
    conditionMessage(warning),
    '"K -> 1", "3 -> 4", and "4 -> 5"',
    fixed = TRUE
  )
  expect_no_warning(
    summarise_ratios(
      R[c("2", "3", "6", "7"), ],
      "geometric",
      grade_order = c("1", "2", "3", "6", "7")
    )
  )
})

test_that("summarise_ratios geometric names grades without a grade order", {
  R <- matrix(c(0.9, 0), nrow = 1, dimnames = list("1", NULL))
  expect_enrollcast_warning(
    invisible(summarise_ratios(R, "geometric")),
    class = "enrollcast_warning_geometric_zero"
  )
  w <- expect_warning(
    res <- summarise_ratios(unname(R), "geometric"),
    class = "enrollcast_warning_geometric_zero"
  )
  expect_match(conditionMessage(w), 'pair: "1"', fixed = TRUE)
  expect_identical(res, 0)
})

test_that("weighted summaries return NA when observations have zero weight", {
  R <- matrix(c(NA_real_, 0.9), nrow = 1, dimnames = list("1", NULL))
  expect_identical(
    summarise_ratios(R, "weighted", weights = c(0, 1)),
    c("1" = NA_real_)
  )
})

test_that("base_year rejects invalid years", {
  invalid <- list(c(2022, 2023), "spring", NA_real_, Inf, 2023.5)
  for (year in invalid) {
    base <- data.frame(
      year = year,
      grade = rep("K", length(year)),
      enrollment = rep(120, length(year))
    )
    expect_error(base_year(base), class = "enrollcast_error_base_year")
  }
  expect_snapshot(
    base_year(data.frame(
      year = c(2022, 2023),
      grade = c("K", "1"),
      enrollment = c(1, 2)
    )),
    error = TRUE
  )
})

test_that("as_entry_vector accepts a data frame value column", {
  expect_identical(
    as_entry_vector(data.frame(enrollment = c(130, 140)), 2),
    c(130, 140)
  )
  expect_identical(
    as_entry_vector(data.frame(value = c(130, 140)), 2),
    c(130, 140)
  )
})

test_that("check_columns errors on missing columns", {
  df <- data.frame(a = 1, b = 2)
  expect_enrollcast_error(
    check_columns(df, c("a", "c"), "df"),
    class = "enrollcast_error_missing_columns"
  )
})

test_that("resolve_grade_order errors when grade_order omits a grade", {
  expect_enrollcast_error(
    resolve_grade_order(c("K", "1", "2"), grade_order = c("K", "1")),
    class = "enrollcast_error_grade_order_incomplete"
  )
})

test_that("resolve_grade_order warns when guessing character order", {
  expect_enrollcast_warning(
    resolve_grade_order(c("K", "1", "2")),
    class = "enrollcast_warning_grade_order_guessed"
  )
})

test_that("resolve_grade_order warns when grade_order has absent grades", {
  expect_snapshot(
    invisible(resolve_grade_order(
      c("K", "1", "2"),
      grade_order = c("K", "1", "2", "3")
    ))
  )
  res <- suppressWarnings(
    resolve_grade_order(c("K", "1", "2"), grade_order = c("K", "1", "2", "3"))
  )
  expect_identical(res, c("K", "1", "2"))
  expect_warning(
    resolve_grade_order(c("K", "1", "2"), grade_order = c("K", "1", "2", "3")),
    class = "enrollcast_warning_grade_order_extra"
  )
})

test_that("summarise_ratios weighted errors on length mismatch", {
  R <- matrix(c(0.95, 0.9), nrow = 1, dimnames = list("1", c("2022", "2023")))
  expect_enrollcast_error(
    summarise_ratios(R, "weighted", weights = c(1, 2, 3)),
    class = "enrollcast_error_weights_length"
  )
})

test_that("as_base_vector errors on missing grade", {
  expect_enrollcast_error(
    as_base_vector(c(K = 120, `1` = 99), c("K", "1", "2")),
    class = "enrollcast_error_base_incomplete"
  )
})

test_that("as_base_vector warns on extra grades", {
  v <- c(K = 120, `1` = 99, `2` = 91, `3` = 50)
  expect_snapshot(invisible(as_base_vector(v, c("K", "1", "2"))))
  expect_warning(
    as_base_vector(v, c("K", "1", "2")),
    class = "enrollcast_warning_base_extra"
  )
})

test_that("as_base_vector errors on negative enrollment", {
  expect_enrollcast_error(
    as_base_vector(c(K = -1, `1` = 99, `2` = 91), c("K", "1", "2")),
    class = "enrollcast_error_base_negative"
  )
})

test_that("as_base_vector rejects invalid enrollment values", {
  invalid <- list(
    c(K = NA_real_, `1` = 99, `2` = 91),
    c(K = Inf, `1` = 99, `2` = 91),
    c(K = 120, `1` = 99, `2` = 91, extra = Inf),
    data.frame(grade = c("K", "1", "2"), enrollment = c("120", "99", "91"))
  )
  for (base in invalid) {
    expect_error(
      as_base_vector(base, c("K", "1", "2")),
      class = "enrollcast_error_base_values"
    )
  }
  expect_snapshot(
    as_base_vector(c(K = NA_real_, `1` = 99, `2` = 91), c("K", "1", "2")),
    error = TRUE
  )
})

test_that("as_base_vector rejects duplicate or missing grade names", {
  invalid <- list(
    data.frame(grade = c("K", "K", "2"), enrollment = c(120, 99, 91)),
    data.frame(grade = c("K", NA, "2"), enrollment = c(120, 99, 91)),
    setNames(c(120, 99, 91), c("K", "K", "2")),
    setNames(c(120, 99, 91), c("K", NA, "2"))
  )
  for (base in invalid) {
    expect_error(
      as_base_vector(base, c("K", "1", "2")),
      class = "enrollcast_error_base_grade_names"
    )
  }
  expect_snapshot(
    as_base_vector(
      setNames(c(120, 99, 91), c("K", "K", "2")),
      c("K", "1", "2")
    ),
    error = TRUE
  )
})

test_that("as_entry_vector errors on negative values", {
  expect_enrollcast_error(
    as_entry_vector(c(130, -5), 2),
    class = "enrollcast_error_entry_negative"
  )
})

test_that("as_entry_vector rejects invalid values without coercion", {
  invalid <- list(
    c(130, NA_real_),
    c(130, Inf),
    data.frame(enrollment = c("130", "140")),
    data.frame(value = c(130, NA_real_))
  )
  for (entry in invalid) {
    expect_error(
      as_entry_vector(entry, 2),
      class = "enrollcast_error_entry_values"
    )
  }
  expect_snapshot(as_entry_vector(c(130, NA_real_), 2), error = TRUE)
})

test_that("summarise_ratios last warns only where an older ratio is used", {
  R <- rbind(
    "1" = c(0.7, 0.8, NA),
    "2" = c(0.7, NA, NaN),
    "3" = c(0.7, NA, 0.9),
    "4" = c(0.7, 0.8, Inf),
    "5" = c(NaN, NA, NA),
    "6" = c(0.7, Inf, NA),
    "7" = c(0.7, 0.8, 0)
  )
  colnames(R) <- 2021:2023
  warning <- expect_warning(
    res <- summarise_ratios(R, "last", grade_order = c("K", 1:7)),
    class = "enrollcast_warning_last_fallback"
  )
  expect_identical(
    unname(res),
    c(0.8, 0.7, 0.9, Inf, NA, Inf, 0)
  )
  expect_match(
    conditionMessage(warning),
    '2021 -> 2022 for "K -> 1" and "5 -> 6"',
    fixed = TRUE
  )
  expect_match(
    conditionMessage(warning),
    '2020 -> 2021 for "1 -> 2"',
    fixed = TRUE
  )
  expect_no_warning(summarise_ratios(R[c("3", "4", "5", "7"), ], "last"))
})

test_that("summarise_ratios last works without column names or grade order", {
  R <- matrix(c(0.9, NA), nrow = 1)
  expect_enrollcast_warning(
    summarise_ratios(R, "last"),
    class = "enrollcast_warning_last_fallback"
  )
  expect_no_warning(
    expect_identical(summarise_ratios(R[, 2:1, drop = FALSE], "last"), 0.9)
  )
})

test_that("summarise_ratios last lists every grade pair when >20 share a transition", {
  grade_order <- replace(paste0("G", 0:26), 12, "{G11}")
  shared_values <- 0.5 + 1:25 / 100
  R <- rbind(cbind(0.4, shared_values, NA_real_), c(0.3, NA_real_, NA_real_))
  dimnames(R) <- list(grade_order[-1], 2021:2023)

  expect_no_warning(
    w <- expect_warning(
      res <- summarise_ratios(R, "last", grade_order = grade_order),
      class = "enrollcast_warning_last_fallback"
    )
  )
  expect_identical(unname(res), c(shared_values, 0.3))

  # The quoted grade pairs listed after "Used <transition> for".
  listed_for <- function(transition) {
    msg <- gsub("[[:space:]]+", " ", conditionMessage(w))
    group <- sub(paste0(".*Used ", transition, " for "), "", msg)
    group <- sub(" (Used|! Used|i If) .*", "", group)
    gsub('"', "", regmatches(group, gregexpr('"[^"]+"', group))[[1]])
  }
  pairs <- paste(grade_order[-27], "->", grade_order[-1])
  expect_identical(listed_for("2021 -> 2022"), pairs[1:25])
  expect_identical(listed_for("2020 -> 2021"), pairs[26])
  # The newest transition is listed first.
  expect_match(conditionMessage(w), "Used 2021 -> 2022.*Used 2020 -> 2021")
})

test_that("summarise_ratios weighted errors when weights are missing", {
  R <- matrix(c(0.95, 0.9), nrow = 1, dimnames = list("1", c("2022", "2023")))
  expect_enrollcast_error(
    summarise_ratios(R, "weighted"),
    class = "enrollcast_error_weights_missing"
  )
})

test_that("as_base_vector errors on an invalid base type", {
  expect_enrollcast_error(
    as_base_vector(c(1, 2, 3), c("K", "1", "2")),
    class = "enrollcast_error_base_type"
  )
})

test_that("as_entry_vector errors on a data frame without a value column", {
  expect_enrollcast_error(
    as_entry_vector(data.frame(x = 1:2), 2),
    class = "enrollcast_error_entry_no_value_col"
  )
})

test_that("as_entry_vector errors on an unsupported entry type", {
  expect_enrollcast_error(
    as_entry_vector("oops", 2),
    class = "enrollcast_error_entry_type"
  )
})
