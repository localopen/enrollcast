# Validate horizon and return it as an integer.
check_horizon <- function(horizon, call = rlang::caller_env()) {
  if (!is_count(horizon) || horizon > .Machine$integer.max) {
    detail <- if (rlang::is_bare_atomic(horizon, n = 1)) {
      "You supplied {.val {horizon}}."
    } else {
      paste0(
        "You supplied {.obj_type_friendly {horizon}} ",
        "of length {length(horizon)}."
      )
    }
    ec_abort(
      c(
        "{.arg horizon} must be a single positive integer.",
        "x" = detail
      ),
      class = "enrollcast_error_horizon",
      call = call
    )
  }
  as.integer(horizon)
}

check_start_year <- function(start_year, call = rlang::caller_env()) {
  if (!is_whole_number(start_year)) {
    ec_abort(
      "{.arg start_year} must be one finite integer.",
      class = "enrollcast_error_start_year",
      call = call
    )
  }
  if (abs(start_year) > .Machine$integer.max) {
    ec_abort(
      "{.arg start_year} must be within the R integer range.",
      class = "enrollcast_error_start_year",
      call = call
    )
  }
  start_year
}

# Resolve exogenous entry-grade values for each projected year.
entry_values <- function(
  entry,
  horizon,
  base_enrollment,
  entry_grade,
  call = rlang::caller_env()
) {
  if (is.null(entry)) {
    ec_warn(
      c(
        "{.arg entry} not supplied.",
        "i" = paste0(
          "Holding entry grade {.field {entry_grade}} constant at ",
          "{.val {base_enrollment[[entry_grade]]}} for all {horizon} ",
          "projected year{?s}."
        )
      ),
      class = "enrollcast_warning_entry_missing"
    )
    return(rep(base_enrollment[[entry_grade]], horizon))
  }
  as_entry_vector(entry, horizon, call = call)
}

# Validate one step's entry value (NULL or one finite, non-negative number).
check_step_entry <- function(entry, call = rlang::caller_env()) {
  if (!is.null(entry) && !is_nonnegative_scalar(entry)) {
    ec_abort(
      c(
        paste0(
          "Each {.arg schedule} step {.field entry} must be ",
          "{.code NULL} or one finite, non-negative number."
        ),
        "x" = "Got {.obj_type_friendly {entry}} of length {length(entry)}."
      ),
      class = "enrollcast_error_step_entry",
      call = call
    )
  }
}

# A target rescales the year's grades; the rescaled grades feed the next step.
check_step_total <- function(total, call = rlang::caller_env()) {
  if (
    !is.null(total) &&
      !identical(total, "base") &&
      !is_nonnegative_scalar(total)
  ) {
    ec_abort(
      paste0(
        "Each {.arg schedule} step {.field total} must be {.code NULL}, ",
        "{.code \"base\"}, or one finite, non-negative number."
      ),
      class = "enrollcast_error_step_total",
      call = call
    )
  }
}

# `what` names the matrix in messages, so swing_schedule() can blame `ratios`.
check_projection_matrix <- function(
  m,
  what = "Each {.arg schedule} step {.field matrix}",
  call = rlang::caller_env()
) {
  if (!is.matrix(m) || nrow(m) != ncol(m)) {
    ec_abort(
      c(
        paste0(what, " must be square."),
        "x" = "This matrix is {nrow(m)}x{ncol(m)}."
      ),
      class = "enrollcast_error_step_not_square",
      call = call
    )
  }
  if (
    !is.numeric(m) ||
      any(is.infinite(m)) ||
      any(m < 0, na.rm = TRUE)
  ) {
    ec_abort(
      paste0(
        what,
        " must contain non-negative ",
        "numeric values or {.val {NA}}/{.val {NaN}}, without infinite values."
      ),
      class = "enrollcast_error_step_values",
      call = call
    )
  }
  m
}

check_step_matrix <- function(step, call = rlang::caller_env()) {
  if (!is.list(step) || is.null(step$matrix)) {
    ec_abort(
      c(
        paste0(
          "Each {.arg schedule} step must be a ",
          "{.cls list} with a {.field matrix} element."
        ),
        "x" = "Got {.obj_type_friendly {step}}."
      ),
      class = "enrollcast_error_step_shape",
      call = call
    )
  }
  check_projection_matrix(step$matrix, call = call)
}

check_step_dimnames <- function(
  m,
  what = "Each {.arg schedule} step {.field matrix}",
  call = rlang::caller_env()
) {
  row_names <- rownames(m)
  column_names <- colnames(m)
  if (is.null(row_names) || is.null(column_names)) {
    ec_abort(
      c(
        paste0(
          what,
          " must have present, ",
          "unique, identical row and column names in the same order."
        ),
        "x" = "This matrix is missing row or column names."
      ),
      class = "enrollcast_error_step_dimnames",
      call = call
    )
  }
  if (!has_unique_names(row_names) || !identical(row_names, column_names)) {
    ec_abort(
      c(
        paste0(
          what,
          " must have present, ",
          "unique, identical row and column names in the same order."
        ),
        "x" = paste0(
          "Row names {.val {row_names}} and column names ",
          "{.val {column_names}} are invalid or do not match."
        )
      ),
      class = "enrollcast_error_step_dimnames",
      call = call
    )
  }
  row_names
}

# Validate one projection step; return its grade order.
check_step <- function(step, call = rlang::caller_env()) {
  projection_matrix <- check_step_matrix(step, call = call)
  grade_order <- check_step_dimnames(projection_matrix, call = call)
  check_step_entry(step$entry, call = call)
  check_step_total(step[["total"]], call = call)
  grade_order
}

# Check the shared grade order for a sequence of projection matrices.
check_schedule_orders <- function(
  orders,
  what = "All {.arg schedule} step matrices",
  call = rlang::caller_env()
) {
  grade_order <- orders[[1]]
  differing <- which(!vapply(orders, identical, logical(1), grade_order))
  if (length(differing) > 0) {
    ec_abort(
      c(
        paste0(
          what,
          " must share ",
          "the same grade dimnames in the same order."
        ),
        "i" = "Step 1 grades: {.val {grade_order}}.",
        "x" = paste0(
          "{cli::qty(length(differing))}Differing ",
          "step{?s}: {.val {differing}}."
        )
      ),
      class = "enrollcast_error_schedule_inconsistent",
      call = call
    )
  }
  grade_order
}

# Validate a user-supplied projection schedule; return its grade order.
check_schedule <- function(schedule, call = rlang::caller_env()) {
  if (!is.list(schedule) || length(schedule) == 0) {
    ec_abort(
      c(
        "{.arg schedule} must be a non-empty {.cls list} of projection steps.",
        "x" = if (is.list(schedule)) {
          "You supplied an empty list."
        } else {
          "You supplied {.obj_type_friendly {schedule}}."
        }
      ),
      class = "enrollcast_error_schedule_shape",
      call = call
    )
  }
  orders <- lapply(schedule, check_step, call = call)
  grade_order <- check_schedule_orders(orders, call = call)

  missing_by_step <- vapply(
    schedule,
    function(step) sum(is.na(step$matrix)),
    numeric(1)
  )
  affected <- which(missing_by_step > 0)
  n_missing <- sum(missing_by_step)
  if (n_missing > 0) {
    ec_warn(
      c(
        paste0(
          "{n_missing} missing matrix ",
          "coefficient{?s} {?was/were} found in {.arg schedule}."
        ),
        "!" = paste0(
          "{cli::qty(length(affected))}Affected ",
          "step{?s}: {.val {affected}}."
        ),
        "i" = paste0(
          "Missing coefficients are preserved and may ",
          "propagate into later grades and years."
        )
      ),
      class = "enrollcast_warning_schedule_na"
    )
  }
  grade_order
}

# Resolve the per-year steps, base vector, and horizon for a schedule call.
prepare_schedule_projection <- function(
  base,
  ratios,
  entry,
  schedule,
  horizon,
  call = rlang::caller_env()
) {
  if (!is.null(ratios) || !is.null(entry)) {
    ec_abort(
      c(
        paste0(
          "Supply either {.arg ratios}/{.arg entry} ",
          "or {.arg schedule}, not both."
        ),
        "x" = paste0(
          "You also supplied ",
          "{.arg {c('ratios', 'entry')[c(!is.null(ratios), !is.null(entry))]}}."
        )
      ),
      class = "enrollcast_error_conflicting_args",
      call = call
    )
  }
  grade_order <- check_schedule(schedule, call = call)
  if (is.null(horizon)) {
    horizon <- length(schedule)
  } else {
    horizon <- check_horizon(horizon, call = call)
  }
  if (horizon != length(schedule)) {
    ec_abort(
      c(
        "{.arg horizon} must equal the {.arg schedule} length.",
        "x" = paste0(
          "{.arg horizon} is {.val {horizon}} but ",
          "{.arg schedule} has {length(schedule)} step{?s}."
        )
      ),
      class = "enrollcast_error_horizon_schedule_mismatch",
      call = call
    )
  }
  list(
    steps = schedule,
    base_enrollment = as_base_vector(base, grade_order, call = call),
    horizon = horizon
  )
}

# Resolve the per-year steps, base vector, and horizon for a ratios call.
prepare_ratio_projection <- function(
  base,
  ratios,
  entry,
  horizon,
  call = rlang::caller_env()
) {
  if (is.null(ratios)) {
    ec_abort(
      c(
        "Supply {.arg ratios} (or a {.arg schedule}).",
        "i" = "{.arg ratios} comes from {.fn progression_ratios}."
      ),
      class = "enrollcast_error_missing_input",
      call = call
    )
  }
  horizon <- check_horizon(horizon, call = call)
  projection_matrix <- progression_matrix(ratios)
  grade_order <- rownames(projection_matrix)
  base_enrollment <- as_base_vector(base, grade_order, call = call)
  entry_by_year <- entry_values(
    entry,
    horizon,
    base_enrollment,
    grade_order[1],
    call = call
  )
  steps <- lapply(seq_len(horizon), function(year_index) {
    list(matrix = projection_matrix, entry = entry_by_year[[year_index]])
  })
  list(steps = steps, base_enrollment = base_enrollment, horizon = horizon)
}

# Output-year labels: derived from start_year or base$year, else 1..horizon.
resolve_out_years <- function(
  base,
  start_year,
  horizon,
  call = rlang::caller_env()
) {
  derived_year <- is.null(start_year)
  if (derived_year) {
    start_year <- base_year(base, call = call)
  } else {
    start_year <- check_start_year(start_year, call = call)
  }
  if (!is.null(start_year) && start_year > .Machine$integer.max - horizon) {
    if (derived_year) {
      ec_abort(
        paste0(
          "{.arg base} year and {.arg horizon} must ",
          "produce years within the R integer range."
        ),
        class = "enrollcast_error_base_year",
        call = call
      )
    }
    ec_abort(
      paste0(
        "{.arg start_year} and {.arg horizon} must ",
        "produce years within the R integer range."
      ),
      class = "enrollcast_error_start_year",
      call = call
    )
  }
  if (is.null(start_year)) seq_len(horizon) else start_year + seq_len(horizon)
}

# Rescale projected grades to a target total.
rescale_to_total <- function(total, n, year, call = rlang::caller_env()) {
  projected <- sum(n)
  if (!is.finite(projected) || (projected == 0 && total > 0)) {
    ec_abort(
      c(
        "Cannot rescale projected year {.val {year}} to its target total.",
        "i" = paste0(
          "Projected enrollment must have a finite, positive total, ",
          "or both the projected and target totals must be zero."
        )
      ),
      class = "enrollcast_error_projection_total",
      call = call
    )
  }
  # Check the scaled grades, not the factor: per-grade products can underflow
  # to zero even when the factor itself does not.
  scaled <- if (projected == 0) n else n * (total / projected)
  if (!all(is.finite(scaled)) || (sum(scaled) == 0 && total > 0)) {
    ec_abort(
      paste0(
        "Rescaling projected year {.val {year}} must give finite grades, ",
        "with a non-zero total when the target is positive."
      ),
      class = "enrollcast_error_projection_total",
      call = call
    )
  }
  scaled
}

# Advance cohorts one step at a time; a step's target rescales the grades that
# are recorded and carried into the next step.
run_projection <- function(
  steps,
  base_enrollment,
  out_years,
  call = rlang::caller_env()
) {
  grade_order <- names(base_enrollment)
  entry_grade <- grade_order[1]
  current_enrollment <- base_enrollment
  projected <- matrix(
    NA_real_,
    nrow = length(grade_order),
    ncol = length(out_years)
  )
  base_total <- sum(base_enrollment)
  for (year_index in seq_along(out_years)) {
    step <- steps[[year_index]]
    current_enrollment <- drop(step$matrix %*% current_enrollment)
    if (!is.null(step$entry)) {
      current_enrollment[entry_grade] <- step$entry
    }
    total <- step[["total"]]
    if (!is.null(total)) {
      if (identical(total, "base")) {
        total <- base_total
      }
      current_enrollment <- rescale_to_total(
        total,
        current_enrollment,
        out_years[[year_index]],
        call = call
      )
    }
    projected[, year_index] <- current_enrollment
  }
  data.frame(
    year = rep(out_years, each = length(grade_order)),
    grade = rep(grade_order, times = length(out_years)),
    enrollment = as.vector(projected)
  )
}

#' Project future enrollment
#'
#' Projects enrollment in each grade for any number of years. Each year, the
#' enrollment in a grade is multiplied by a progression ratio to give the
#' enrollment in the next grade up a year later. You supply enrollment for the
#' entry grade, which is the lowest grade.
#'
#' Most projections need `base`, `ratios`, `horizon`, and `entry`. To use
#' different ratios in different years, or to make grades add up to a set total,
#' supply a `schedule` instead of `ratios` and `entry`.
#'
#' @section Schedules:
#' A schedule is a list with one step for each projected year. Use
#' [swing_schedule()] to create one, or build it yourself. Each step is a list
#' with these parts:
#'
#' - `matrix`: a projection matrix, such as one from [progression_matrix()]. It
#'   must be square and numeric, with no negative or infinite values. Its row
#'   names and column names must be the same grades in the same order. Every step
#'   must use the same grades and order.
#' - `entry`: enrollment for the entry grade that year, as a single number that
#'   isn't negative. Use `NULL` to keep the value the matrix gives.
#' - `total` (optional): the total enrollment for that year. Use a single number
#'   that isn't negative, or `"base"` for the total of the `base` enrollment.
#'
#' If a step has a `total`, all grades, including the entry grade, are scaled by
#' the same percentage to add up to it. The next year starts from the scaled
#' grades. If a step has no `total`, its grades aren't scaled.
#'
#' **Totals of zero.** If `total` is zero, every grade is zero that year. Later
#' years then have only the students who join through the entry grade. You get an
#' error if `total` is more than zero but the projected enrollment is zero,
#' because there is nothing to scale.
#'
#' **Missing values.** Missing values (`NA` or `NaN`) in a matrix are kept, with a
#' warning. The grade in that row then has a missing result, unless it is the
#' entry grade and you supply its enrollment. If any grade is missing one year,
#' every grade is missing in later years, except an entry grade you supply. You
#' get an error if a step has a `total` and any grade is missing that year.
#'
#' @inheritParams progression_matrix
#' @param base Enrollment in the base year, which is the year the projection
#'   starts from. This is usually the latest year you have data for. Supply a data
#'   frame with columns `grade` and `enrollment` (and `year`, if you like), or a
#'   numeric vector named by grade. Include each grade once. Enrollment can't be
#'   missing, negative, or infinite.
#' @param horizon The number of years to project, as a whole number of 1 or more.
#' @param entry Enrollment for the entry grade in each projected year. Supply a
#'   numeric vector with one value for each year, or a data frame with an
#'   `enrollment` or `value` column. Values can't be missing, negative, or
#'   infinite. If `NULL`, the base-year value is used for every year, with a
#'   warning.
#' @param schedule Optional. A list with one step for each projected year, such as
#'   one from [swing_schedule()]. If you supply it, leave out `ratios` and
#'   `entry`. You can also leave out `horizon`, which must match the number of
#'   steps. See the Schedules section.
#' @param start_year Optional. The base year, used to label the results. For
#'   example, `start_year = 2023` labels the projected years 2024, 2025, and so
#'   on. It must be a whole number. If `NULL`, the year comes from the `year`
#'   column of `base`, which must contain only one year. If there isn't a `year`
#'   column, projected years are numbered 1, 2, 3, and so on.
#'
#' @return A data frame with columns `year`, `grade`, and `enrollment`, with one
#'   row for each grade in each projected year. The base year isn't included.
#'   Enrollment isn't rounded, so it can include fractions of a student. Round
#'   only the numbers you present. The results don't include a margin of error.
#'   See `vignette("enrollcast")` for what a projection can and can't tell you.
#' @family projection workflow
#' @export
#'
#' @examples
#' history <- data.frame(
#'   year = rep(2021:2023, each = 3),
#'   grade = factor(rep(c("K", "1", "2"), 3), levels = c("K", "1", "2")),
#'   enrollment = c(100, 90, 80, 110, 95, 88, 120, 99, 91)
#' )
#' ratios <- progression_ratios(history)
#' base <- subset(history, year == 2023, c("grade", "enrollment"))
#' project_enrollment(base, ratios,
#'   horizon = 3, entry = c(125, 130, 128),
#'   start_year = 2023
#' )
project_enrollment <- function(
  base,
  ratios = NULL,
  horizon = NULL,
  entry = NULL,
  schedule = NULL,
  start_year = NULL
) {
  prep <- if (!is.null(schedule)) {
    prepare_schedule_projection(base, ratios, entry, schedule, horizon)
  } else {
    prepare_ratio_projection(base, ratios, entry, horizon)
  }
  out_years <- resolve_out_years(base, start_year, prep$horizon)
  run_projection(prep$steps, prep$base_enrollment, out_years)
}
