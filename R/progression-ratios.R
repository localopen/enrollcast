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
      c(
        paste0(
          "{.arg year}, {.arg grade}, and {.arg enrollment} ",
          "must be distinct non-missing character scalars."
        ),
        "x" = paste0(
          "Each argument must select exactly ",
          "one different column in {.arg data}."
        )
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

#' Compute grade progression ratios
#'
#' Calculates cohort survival / grade progression ratios from historical
#' grade-level enrollment. For each grade above the entry grade, the ratio is
#' its enrollment divided by enrollment in the grade below one year earlier,
#' summarised across the available year-to-year transitions.
#'
#' Only transitions between consecutive calendar years are used. If the history
#' has gaps but at least one pair of consecutive years, the gaps are reported in
#' a warning and never bridged. A history with no consecutive pair is an error.
#' The gap check covers the whole history before `n_years` picks the most recent
#' transitions, so an old gap still warns even if it falls outside the selected
#' transitions.
#'
#' @param data Historical enrollment used to estimate progression ratios.
#'   Supply a data frame in long format, with one row per grade per year.
#'   Data-frame subclasses such as tibbles also work. Enrollment must be
#'   numeric and may be `NA`, but cannot be negative, infinite, or `NaN`.
#'   Years must be non-missing and convertible to finite whole numbers.
#' @param year,grade,enrollment Distinct, non-missing character scalars naming
#'   columns in `data`. Defaults are `"year"`, `"grade"`, and `"enrollment"`.
#' @param method How to summarise per-year ratios into one ratio per grade:
#'   - `"mean"` (default): The average of all transitions, weighted equally.
#'     Suits a stable history.
#'   - `"median"`: The middle ratio. Limits the influence of unusually high or
#'     low ratios.
#'   - `"geometric"`: The geometric mean. Unusually high ratios pull it up less
#'     than they do `"mean"`.
#'   - `"last"`: The most recent available ratio for each grade. Suits a
#'     lasting change, such as a new school boundary.
#'   - `"weighted"`: An average using your `weights`. Gives some transitions,
#'     such as recent ones, more influence without discarding the rest.
#' @param n_years Optional. The number of most recent year-to-year transitions
#'   to use (not the number of years). With no gaps, `n_years = 3` needs four
#'   consecutive years of data. If there are fewer transitions, all are used.
#' @param weights One weight per transition used, newest first. With three
#'   transitions, `weights = c(3, 2, 1)` gives the latest transition the most
#'   weight. Weights must be numeric, finite, non-missing, and non-negative,
#'   with a positive sum. Supply weights only with `method = "weighted"`.
#' @param grade_order Optional character vector giving the low-to-high grade
#'   order. If omitted, factor levels, numeric ordering, or (with a warning)
#'   alphabetical ordering is used.
#'
#' @return A data frame with columns `grade_from`, `grade_to`, and `ratio`,
#'   one row per non-entry grade.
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
#' # For method = "weighted", weights align most-recent to oldest: here the
#' # 2022->2023 transition gets weight 2 and 2021->2022 gets weight 1.
#' progression_ratios(history, method = "weighted", weights = c(2, 1))
#'
#' # The same K -> 1 ratio via stats::weighted.mean(). Unlike `weights`
#' # above, weighted.mean() pairs each weight with the value at the same
#' # position. The per-year ratios run oldest to newest, so the weights
#' # must be reversed to line up.
#' k_ratios <- c(95 / 100, 99 / 110) # 2021->2022, then 2022->2023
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
  undefined <- is.infinite(ratio_matrix) | is.nan(ratio_matrix)
  if (any(undefined)) {
    ec_warn(
      c(
        paste0(
          "{sum(undefined)} progression ",
          "ratio{?s} {?is/are} infinite or {.val {NaN}}."
        ),
        "!" = "A feeder grade had zero enrollment in at least one transition."
      ),
      class = "enrollcast_warning_undefined_ratios"
    )
  }
  summarised_ratios <- summarise_ratios(
    ratio_matrix,
    method = method,
    weights = weights
  )
  resolved_grade_order <- levels(prepared[[grade]])
  data.frame(
    grade_from = resolved_grade_order[-length(resolved_grade_order)],
    grade_to = resolved_grade_order[-1],
    ratio = unname(summarised_ratios),
    row.names = NULL
  )
}
