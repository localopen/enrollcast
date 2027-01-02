# Recovery is expressed as annual school totals, not growth multipliers.
check_recovery <- function(recovery, call = rlang::caller_env()) {
  if (!is.numeric(recovery) || !is.null(dim(recovery))) {
    ec_abort(
      "{.arg recovery} must be a numeric vector of annual target totals.",
      class = "enrollcast_error_recovery_type",
      call = call
    )
  }
  if (anyNA(recovery) || !all(is.finite(recovery)) || any(recovery < 0)) {
    ec_abort(
      paste0(
        "{.arg recovery} totals must be finite, ",
        "non-missing, and non-negative."
      ),
      class = "enrollcast_error_recovery_values",
      call = call
    )
  }
}

# Validate swing_years and that swing + recovery years fit within the horizon.
check_swing <- function(
  swing_years,
  n_recovery,
  horizon,
  call = rlang::caller_env()
) {
  if (!is_whole_number(swing_years, min = 0)) {
    ec_abort(
      "{.arg swing_years} must be a non-negative integer.",
      class = "enrollcast_error_swing_years",
      call = call
    )
  }
  # Add as doubles so a large integer `swing_years` cannot overflow to NA.
  total_years <- as.numeric(swing_years) + n_recovery
  if (total_years > horizon) {
    ec_abort(
      c(
        paste0(
          "Swing years and recovery years together ",
          "must not exceed {.arg horizon}."
        ),
        "x" = paste0(
          "{.arg swing_years} is {swing_years} and {.arg recovery} has ",
          "length {n_recovery}, a total of {total_years} years, ",
          "but {.arg horizon} is {horizon}."
        )
      ),
      class = "enrollcast_error_swing_too_long",
      call = call
    )
  }
}

# `recovery` took multipliers in 0.1.0, and left unconverted they shrink the
# school to a handful of students. Real totals this small are rare but valid, so
# warn instead of rejecting them. Zero is a valid target, so any zero turns the
# warning off.
warn_recovery_scale <- function(recovery) {
  if (length(recovery) > 0 && all(recovery > 0 & recovery < 5)) {
    ec_warn(
      c(
        "{.arg recovery} may contain multipliers instead of yearly school totals.",
        "!" = paste0(
          "Every value is below 5: ",
          "{.val {cli::cli_vec(recovery, list('vec-trunc' = 5))}}."
        ),
        "i" = paste0(
          "To convert year-over-year multipliers to totals, use ",
          "{.code sum(base) * cumprod(multipliers)}, where {.arg base} is the ",
          "enrollment you pass to {.fn project_enrollment}. Count only the ",
          "grades in {.arg ratios}."
        ),
        "i" = paste0(
          "If {.arg base} is a data frame, use {.code sum(base$enrollment)} ",
          "instead of {.code sum(base)}."
        ),
        "i" = "If these are the totals you expect, ignore this warning."
      ),
      class = "enrollcast_warning_recovery_scale"
    )
  }
  invisible(recovery)
}

# Convert one ratios table or a supplied projection matrix to a named matrix.
swing_matrix <- function(ratios, grade_order, call = rlang::caller_env()) {
  if (!is.matrix(ratios)) {
    return(progression_matrix(ratios, grade_order))
  }
  what <- "Each {.arg ratios} matrix"
  projection_matrix <- check_projection_matrix(
    ratios,
    what = what,
    call = call
  )
  matrix_grade_order <- check_step_dimnames(
    projection_matrix,
    what = what,
    call = call
  )
  if (!is.null(grade_order)) {
    grade_order <- as.character(grade_order)
    check_grade_order_arg(grade_order, call = call)
    if (!identical(matrix_grade_order, grade_order)) {
      grade_order_detail <- if (length(grade_order) == 0) {
        "{.arg grade_order} has no grades."
      } else {
        "{.arg grade_order}: {.val {grade_order}}."
      }
      ec_abort(
        c(
          "Projection matrix grade names must match {.arg grade_order} in order.",
          "i" = "Matrix grades: {.val {matrix_grade_order}}.",
          "x" = grade_order_detail
        ),
        class = "enrollcast_error_schedule_inconsistent",
        call = call
      )
    }
  }
  projection_matrix
}

# Resolve a single reusable input or one table/matrix for every projected year.
swing_matrices <- function(
  ratios,
  horizon,
  grade_order,
  call = rlang::caller_env()
) {
  if (is.data.frame(ratios) || is.matrix(ratios)) {
    return(rep(list(swing_matrix(ratios, grade_order, call = call)), horizon))
  }
  if (!is.list(ratios) || length(ratios) != horizon) {
    ec_abort(
      paste0(
        "{.arg ratios} must be a ratios table, a projection matrix, ",
        "or a list of {.arg horizon} tables or matrices."
      ),
      class = "enrollcast_error_swing_ratios",
      call = call
    )
  }
  matrices <- lapply(
    ratios,
    swing_matrix,
    grade_order = grade_order,
    call = call
  )
  grade_orders <- lapply(matrices, rownames)
  check_schedule_orders(
    grade_orders,
    what = "All {.arg ratios} matrices",
    call = call
  )
  matrices
}

#' Build a schedule for a temporary school move and recovery
#'
#' Builds a schedule for a school that moves to temporary space (a "swing") and
#' then recovers. Pass the result to the `schedule` argument of
#' [project_enrollment()].
#'
#' Every year, students move up a grade and a new entry class arrives. The
#' schedule has three stages:
#'
#' 1. **Swing years:** grades are scaled so that total enrollment stays at the
#'    base-year total.
#' 2. **Recovery years:** grades are scaled to add up to the totals you supply in
#'    `recovery`.
#' 3. **Later years:** grades aren't scaled. Enrollment follows the ratios and
#'    your `entry` values.
#'
#' Each year starts from the previous year's scaled grades. If your last recovery
#' total is much higher or lower than the ratios and `entry` values support, later
#' totals will move away from it.
#'
#' Ratios based on recovery years can be too high, because they include students
#' coming back to the school. In that case, supply `ratios` as a list and use
#' typical ratios for the years after recovery.
#'
#' To update code written for enrollcast 0.1.0, see `vignette("swing-schedules")`.
#'
#' @inheritParams project_enrollment
#' @inheritParams progression_matrix
#' @param ratios The progression ratios. Supply one of these:
#'   - a table of ratios, such as one from [progression_ratios()]
#'   - a projection matrix, such as one from [progression_matrix()]
#'   - a list of tables or matrices, with one for each projected year, to use
#'     different ratios in different years
#'
#'   Every year must have the same grades in the same order. To open a grade
#'   later, include it in every matrix and set its row to zero until it opens.
#' @param swing_years The number of swing years, as a whole number. Use `0` for
#'   none. Swing years come first in the projection.
#' @param recovery Total school enrollment for each recovery year, in order.
#'   Recovery years come right after the swing years. Supply totals, not
#'   multipliers. Values can't be missing, negative, or infinite. Use `numeric(0)`
#'   for no recovery years.
#' @param entry Enrollment for the entry grade in every projected year, including
#'   swing and recovery years. This is required. Supply a numeric vector with one
#'   value for each year, or a data frame with an `enrollment` or `value` column.
#'   Values can't be missing, negative, or infinite. In swing and recovery years,
#'   the entry grade is scaled with the other grades, so the results will usually
#'   differ from the values you supply.
#' @param grade_order Optional. The grades from lowest to highest, as a character
#'   vector. If you leave it out, the order comes from each ratios table or
#'   matrix.
#'
#' @return A list with one step for each projected year. The Schedules section of
#'   [project_enrollment()] explains what a step contains.
#' @seealso [project_enrollment()]
#' @export
#'
#' @examples
#' ratios <- data.frame(
#'   grade_from = c("K", "1"), grade_to = c("1", "2"), ratio = c(0.92, 0.97)
#' )
#' schedule <- swing_schedule(ratios,
#'   horizon = 6, swing_years = 2,
#'   recovery = c(225, 245, 260), entry = rep(90, 6)
#' )
#' project_enrollment(c(K = 80, `1` = 66, `2` = 60), schedule = schedule)
swing_schedule <- function(
  ratios,
  horizon,
  swing_years,
  recovery,
  entry = NULL,
  grade_order = NULL
) {
  horizon <- check_horizon(horizon)
  check_recovery(recovery)
  check_swing(swing_years, length(recovery), horizon)
  matrices <- swing_matrices(ratios, horizon, grade_order)
  if (is.null(entry)) {
    ec_abort(
      "{.arg entry} is required for all {horizon} projected year{?s}.",
      class = "enrollcast_error_entry_required"
    )
  }
  entry_by_year <- as_entry_vector(entry, horizon)
  # Last, so that a call that fails reports only its error.
  warn_recovery_scale(recovery)
  target_totals <- c(rep(list("base"), swing_years), as.list(recovery))
  lapply(seq_len(horizon), function(year_index) {
    step <- list(
      matrix = matrices[[year_index]],
      entry = entry_by_year[[year_index]]
    )
    if (year_index <= length(target_totals)) {
      step$total <- target_totals[[year_index]]
    }
    step
  })
}
