check_enrollment_selectors <- function(
  data,
  year,
  grade,
  enrollment,
  call = rlang::caller_env()
) {
  selectors <- list(year = year, grade = grade, enrollment = enrollment)
  valid_selectors <- vapply(selectors, rlang::is_string, logical(1))
  if (!all(valid_selectors) || anyDuplicated(unlist(selectors))) {
    ec_abort(
      paste0(
        "{.arg year}, {.arg grade}, and {.arg enrollment} ",
        "must each be a single string naming a different column of {.arg data}."
      ),
      class = "enrollcast_error_column_selector",
      call = call
    )
  }
  check_columns(data, c(year, grade, enrollment), "data", call = call)
}

check_enrollment_values <- function(
  data,
  enrollment,
  call = rlang::caller_env()
) {
  enrollment_values <- data[[enrollment]]
  if (!is.numeric(enrollment_values)) {
    ec_abort(
      c(
        "The {.field {enrollment}} column of {.arg data} must be numeric.",
        "x" = "{.field {enrollment}} is {.cls {class(enrollment_values)}}."
      ),
      class = "enrollcast_error_enrollment_type",
      call = call
    )
  }

  invalid_enrollment <- is.infinite(enrollment_values) |
    is.nan(enrollment_values)
  if (any(invalid_enrollment)) {
    ec_abort(
      c(
        paste0(
          "The {.field {enrollment}} column of {.arg data} ",
          "must contain finite values or {.val {NA}}."
        ),
        "x" = "Found {sum(invalid_enrollment)} non-finite value{?s}."
      ),
      class = "enrollcast_error_enrollment_nonfinite",
      call = call
    )
  }

  negative_enrollment <- enrollment_values < 0
  if (any(negative_enrollment, na.rm = TRUE)) {
    ec_abort(
      c(
        "The {.field {enrollment}} column of {.arg data} must be non-negative.",
        "x" = paste0(
          "Found {sum(negative_enrollment, na.rm = TRUE)} ",
          "negative value{?s}."
        )
      ),
      class = "enrollcast_error_enrollment_negative",
      call = call
    )
  }
}

check_enrollment_grades <- function(data, grade, call = rlang::caller_env()) {
  grade_values <- data[[grade]]
  missing_grades <- is.na(grade_values)
  if (any(missing_grades)) {
    ec_abort(
      c(
        paste0(
          "The {.field {grade}} column of {.arg data} ",
          "must not contain missing values."
        ),
        "x" = "Found {sum(missing_grades)} missing value{?s}."
      ),
      class = "enrollcast_error_grade_na",
      call = call
    )
  }

  grade_count <- length(unique(as.character(grade_values)))
  if (grade_count < 2) {
    ec_abort(
      c(
        paste0(
          "{.arg data} must contain at least 2 ",
          "grades to compute progression ratios."
        ),
        "x" = paste0(
          "The {.field {grade}} column has ",
          "{grade_count} grade{?s}."
        )
      ),
      class = "enrollcast_error_too_few_grades",
      call = call
    )
  }
}

coerce_enrollment_year <- function(data, year, call = rlang::caller_env()) {
  yr <- suppressWarnings(as.numeric(as.character(data[[year]])))
  invalid_year <- !is.finite(yr) | yr %% 1 != 0
  if (any(invalid_year)) {
    ec_abort(
      c(
        paste0(
          "The {.field {year}} column of {.arg data} ",
          "must be coercible to finite integers."
        ),
        "x" = "Found {sum(invalid_year)} invalid value{?s}."
      ),
      class = "enrollcast_error_year_type",
      call = call
    )
  }
  yr
}

# Validate inputs and return cleaned pieces (grades, enrollment, order, years).
prepare_enrollment <- function(
  data,
  year,
  grade,
  enrollment,
  grade_order,
  call = rlang::caller_env()
) {
  check_data_frame(
    data,
    "data",
    "enrollcast_error_data_type",
    call = call
  )
  check_enrollment_selectors(data, year, grade, enrollment, call = call)
  check_enrollment_values(data, enrollment, call = call)
  check_enrollment_grades(data, grade, call = call)
  data[[year]] <- coerce_enrollment_year(data, year, call = call)

  # Honour an explicit grade_order even for an already-ordered factor; otherwise
  # trust the ordered factor's levels (dropping any that are unused).
  if (!is.ordered(data[[grade]]) || !is.null(grade_order)) {
    resolved_grade_order <- resolve_grade_order(
      data[[grade]],
      grade_order,
      call = call
    )
    data[[grade]] <- factor(
      as.character(data[[grade]]),
      levels = resolved_grade_order,
      ordered = TRUE
    )
  } else {
    data[[grade]] <- droplevels(data[[grade]])
  }

  data
}

# Build a grade x year enrollment matrix from long records.
enrollment_matrix <- function(
  data,
  year,
  grade,
  enrollment,
  call = rlang::caller_env()
) {
  if (anyDuplicated(data[, c(grade, year)])) {
    ec_abort(
      c(
        "{.arg data} must have one row per grade per year.",
        "x" = "Found duplicate ({.field {grade}}, {.field {year}}) row{?s}.",
        "i" = paste0(
          "Aggregate or de-duplicate before ",
          "calling {.fn progression_ratios}."
        )
      ),
      class = "enrollcast_error_duplicate_rows",
      call = call
    )
  }

  # tapply fills absent (grade, year) combinations with NA.
  tapply(data[[enrollment]], list(data[[grade]], data[[year]]), sum)
}

# Per-transition ratios: destination grade at t+1 over feeder grade at t.
transition_ratios <- function(w, call = rlang::caller_env()) {
  years <- as.numeric(colnames(w))
  year_differences <- diff(years)
  source_columns <- which(year_differences == 1)
  if (length(source_columns) == 0) {
    ec_abort(
      c(
        "Cannot compute progression ratios without consecutive years.",
        "x" = "{.arg data} has no adjacent year pair.",
        "i" = "Years present: {.val {years}}."
      ),
      class = "enrollcast_error_no_transitions",
      call = call
    )
  }

  gaps <- which(year_differences > 1)
  if (length(gaps) > 0) {
    gap_pairs <- paste0(years[gaps], " -> ", years[gaps + 1])
    ec_warn(
      c(
        "Historical years are not consecutive.",
        "i" = "Only adjacent-year transitions will be used.",
        "!" = "Gap{?s} between observed years: {.val {gap_pairs}}."
      ),
      class = "enrollcast_warning_year_gaps"
    )
  }

  destination_columns <- source_columns + 1L
  w[-1, destination_columns, drop = FALSE] /
    w[-nrow(w), source_columns, drop = FALSE]
}

# Validate the optional n_years argument.
check_n_years <- function(n_years, call = rlang::caller_env()) {
  if (!is.null(n_years) && !is_count(n_years)) {
    ec_abort(
      c(
        "{.arg n_years} must be a single positive integer.",
        "x" = "You supplied {.obj_type_friendly {n_years}}."
      ),
      class = "enrollcast_error_n_years",
      call = call
    )
  }
}

# Warn when a transition ratio is Inf or NaN, naming the grades and years.
# `ratio_matrix` comes from transition_ratios(): one row per grade above the
# lowest in `grade_order`, and one column per destination year, oldest first.
# `weighted` suppresses `n_years` advice, which is unsafe with zero weights.
warn_undefined_ratios <- function(
  ratio_matrix,
  grade_order,
  weighted = FALSE
) {
  undefined <- is.infinite(ratio_matrix) | is.nan(ratio_matrix)
  if (!any(undefined)) {
    return(invisible(ratio_matrix))
  }

  # List transitions by grade, then year, to match the rows of the result.
  cells <- which(undefined, arr.ind = TRUE)
  cells <- cells[order(cells[, "row"], cells[, "col"]), , drop = FALSE]
  transitions <- paste0(
    grade_pair_labels(ratio_matrix, grade_order)[cells[, "row"]],
    " (",
    transition_labels(ratio_matrix)[cells[, "col"]],
    ")"
  )

  max_shown <- 5L
  n_hidden <- max(0L, length(transitions) - max_shown)
  shown <- transitions[seq_len(length(transitions) - n_hidden)]
  if (n_hidden > 0) {
    # "and" belongs before the count of hidden transitions, not the last label.
    shown <- cli::cli_vec(shown, list("vec-last" = ", "))
  }

  # n_years keeps the newest transitions, so it only helps unweighted summaries
  # if some come after every undefined ratio and every pair with a ratio keeps
  # one. Zero weights can discard those later ratios, especially around missing
  # values, so this shortcut is not valid for weighted summaries.
  n_later <- ncol(ratio_matrix) - max(cells[, "col"])
  is_later <- seq_len(ncol(ratio_matrix)) > max(cells[, "col"])
  observed <- !is.na(ratio_matrix)
  has_ratio <- rowSums(observed) > 0
  n_years_helps <- !weighted &&
    n_later > 0 &&
    all(rowSums(observed[, is_later, drop = FALSE])[has_ratio] > 0)

  ec_warn(
    c(
      paste0(
        "{length(transitions)} progression ",
        "ratio{?s} {?is/are} infinite or {.val {NaN}}."
      ),
      "!" = paste0(
        "{cli::qty(length(transitions))}Affected transition{?s}: {.val {shown}}",
        if (n_hidden > 0) ", and {n_hidden} more",
        "."
      ),
      "i" = paste0(
        "A zero count in the lower grade is one possible cause; finite ",
        "enrollment values can also produce an infinite ratio through overflow."
      ),
      "i" = if (any(is.infinite(ratio_matrix))) {
        "{.fn progression_matrix} doesn't accept infinite ratios."
      },
      "i" = paste0(
        "Before projecting, correct {.arg data} if a zero is a mistake, ",
        "or replace any infinite or missing ratio in the result."
      ),
      "i" = if (n_years_helps) {
        paste0(
          "Or set {.code n_years = {n_later}} to use only later transitions. ",
          "This drops everything older, for every grade."
        )
      }
    ),
    class = "enrollcast_warning_undefined_ratios"
  )
  invisible(ratio_matrix)
}

#' Calculate grade progression ratios
#'
#' Calculates grade progression ratios from past enrollment. A ratio compares
#' enrollment in a grade with enrollment in the grade below it one year earlier.
#' For example, 100 kindergartners in 2022 and 92 first-graders in 2023 give a
#' ratio of 0.92. `progression_ratios()` calculates a ratio for each pair of
#' years, then combines them into one ratio for each grade. The lowest grade has
#' no ratio because no grade feeds into it.
#'
#' This is also called the cohort survival method.
#'
#' @section Missing years:
#' Ratios are only calculated between one year and the next. If a year is missing
#' from `data`, you get a warning and the transitions that need that year are
#' skipped. All years in `data` are checked, so you may get this warning even if
#' `n_years` leaves out the years around the gap. If `data` has no two years in a
#' row, you get an error.
#'
#' @section Grades with no students:
#' If a grade had no students, the ratio for the next grade up a year later
#' divides by zero. You get a warning that names the grades and years.
#'
#' If the next grade had no students either, the ratio is `NaN`. It is ignored,
#' like a missing ratio. If a grade has no other ratios to use, its result is
#' `NA`.
#'
#' If the next grade did have students, the ratio is `Inf`. It is not ignored,
#' and its effect depends on `method`:
#' - `"mean"`: The result is `Inf`.
#' - `"median"`: The result is `Inf` if at least half of the ratios that aren't
#'   ignored are `Inf`.
#' - `"geometric"`: The result is `Inf`, or `NaN` if another ratio is 0.
#' - `"last"`: The result is `Inf` if the most recent ratio available is `Inf`.
#' - `"weighted"`: The result is `Inf` if the `Inf` ratio has a weight above
#'   zero.
#'
#' [progression_matrix()] doesn't accept infinite ratios, so replace them before
#' you project.
#'
#' @param data Past enrollment, as a data frame with one row for each grade in
#'   each year. Tibbles also work. Enrollment must be numeric. It can be `NA`, but
#'   not negative, infinite, or `NaN`. Years must be whole numbers, with none
#'   missing.
#' @param year,grade,enrollment The names of the columns in `data` that hold the
#'   year, grade, and enrollment. Each must be a single string naming a different
#'   column. The defaults are `"year"`, `"grade"`, and `"enrollment"`.
#' @param method How to combine the ratios from different years into one ratio for
#'   each grade:
#'   - `"mean"` (default): The average, with every transition counted equally. Use
#'     it when enrollment patterns have been stable.
#'   - `"median"`: The middle ratio. Use it when one or two unusual years
#'     shouldn't affect the result much.
#'   - `"geometric"`: The geometric mean. Use it when unusually high ratios should
#'     count for less than they do in the average. If any ratio is 0 and none is
#'     infinite, the result is 0 and you get a warning.
#'   - `"last"`: The most recent ratio available for each grade. Use it when the
#'     latest year reflects a lasting change, such as a new school boundary. If
#'     the latest ratio is missing or `NaN`, the most recent older one is used,
#'     with a warning. If there is no older ratio, the result is `NA`.
#'   - `"weighted"`: An average that uses your `weights`. Use it when some
#'     transitions, such as recent ones, should count for more than others.
#' @param n_years Optional. How many of the most recent transitions to use. A
#'   transition is the change from one year to the next, so `n_years = 3` needs
#'   four years of data in a row. If there are fewer transitions, all are used.
#' @param weights One weight for each transition used, newest first. With three
#'   transitions, `weights = c(3, 2, 1)` gives the latest one the most weight.
#'   Weights can't be negative, infinite, or missing, and at least one must be
#'   more than zero. Use only with `method = "weighted"`.
#' @param grade_order Optional. The grades from lowest to highest, as a character
#'   vector. If you leave it out, the order comes from the factor levels if the
#'   grade column is a factor. Otherwise, grades are sorted as numbers if
#'   possible, or alphabetically with a warning.
#'
#' @return A data frame with columns `grade_from`, `grade_to`, and `ratio`. It
#'   has one row for each grade except the lowest.
#' @family projection workflow
#' @export
#'
#' @examples
#' history <- data.frame(
#'   year = rep(2021:2023, each = 3),
#'   grade = factor(rep(c("K", "1", "2"), 3), levels = c("K", "1", "2")),
#'   enrollment = c(100, 90, 80, 110, 95, 88, 120, 99, 91)
#' )
#' progression_ratios(history)
#'
#' # Weights go from newest to oldest. Here, 2022 to 2023 gets a weight of 2
#' # and 2021 to 2022 gets a weight of 1.
#' progression_ratios(history, method = "weighted", weights = c(2, 1))
#'
#' # You can check the K to 1 ratio with stats::weighted.mean(). These ratios
#' # go from oldest to newest, so reverse the weights to match.
#' k_ratios <- c(95 / 100, 99 / 110) # 2021 to 2022, then 2022 to 2023
#' stats::weighted.mean(k_ratios, rev(c(2, 1)))
progression_ratios <- function(
  data,
  year = "year",
  grade = "grade",
  enrollment = "enrollment",
  method = c(
    "mean",
    "geometric",
    "median",
    "last",
    "weighted"
  ),
  n_years = NULL,
  weights = NULL,
  grade_order = NULL
) {
  method <- match.arg(method)
  check_n_years(n_years)
  prepared <- prepare_enrollment(data, year, grade, enrollment, grade_order)
  enrollment_by_grade_year <- enrollment_matrix(
    prepared,
    year,
    grade,
    enrollment
  )
  ratio_matrix <- transition_ratios(enrollment_by_grade_year)
  if (!is.null(n_years)) {
    first <- max(1L, ncol(ratio_matrix) - n_years + 1L)
    ratio_matrix <- ratio_matrix[, first:ncol(ratio_matrix), drop = FALSE]
  }
  resolved_grade_order <- levels(prepared[[grade]])
  warn_undefined_ratios(
    ratio_matrix,
    resolved_grade_order,
    weighted = method == "weighted"
  )
  summarised_ratios <- summarise_ratios(
    ratio_matrix,
    method = method,
    weights = weights,
    grade_order = resolved_grade_order
  )
  data.frame(
    grade_from = resolved_grade_order[-length(resolved_grade_order)],
    grade_to = resolved_grade_order[-1],
    ratio = unname(summarised_ratios),
    row.names = NULL
  )
}
