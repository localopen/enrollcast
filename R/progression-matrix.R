# Reconstruct grade order from from/to transition pairs (linear chain).
chain_order <- function(from, to, call = rlang::caller_env()) {
  from <- as.character(from)
  to <- as.character(to)
  # No `grade_order` can rescue a table that fails here: progression_matrix()
  # accepts only a single chain, and a single chain has just one order. So the
  # hints say how to fix the rows.
  if (anyDuplicated(from)) {
    ec_abort(
      c(
        paste0(
          "A grade feeds more than one grade in ",
          "{.arg ratios} (branching transitions)."
        ),
        "x" = paste0(
          "Grade{?s} with more than one next grade: ",
          "{.field {unique(from[duplicated(from)])}}."
        ),
        "i" = paste0(
          "Fix the rows so that each grade feeds only the next grade up, in a ",
          "single chain from the lowest grade to the highest."
        )
      ),
      class = "enrollcast_error_branching_transitions",
      call = call
    )
  }
  entry <- setdiff(from, to)
  if (length(entry) != 1) {
    detail <- if (length(from) == 0) {
      c(
        "x" = "{.arg ratios} has no rows.",
        "i" = paste0(
          "Add a row for each grade and the next grade up, to form a single ",
          "chain from the lowest grade to the highest."
        )
      )
    } else if (length(entry) == 0) {
      c(
        "x" = "Every grade has a row feeding it, so none is the lowest.",
        "i" = paste0(
          "Remove or correct any row that leads back to the same grade or a ",
          "lower one, so the rows form a single chain from the lowest grade to ",
          "the highest."
        )
      )
    } else {
      c(
        "x" = "Grades that no row feeds: {.field {entry}}.",
        "i" = paste0(
          "Only the lowest grade can have no row feeding it. Add, remove, or ",
          "correct rows so they form a single chain from the lowest grade to ",
          "the highest."
        )
      )
    }
    ec_abort(
      c(
        "Could not determine a unique entry grade from {.arg ratios}.",
        detail
      ),
      class = "enrollcast_error_ambiguous_entry",
      call = call
    )
  }
  nxt <- stats::setNames(to, from)
  order <- entry
  cur <- entry
  steps <- 0L
  while (cur %in% names(nxt)) {
    steps <- steps + 1L
    if (steps > length(from)) {
      ec_abort(
        c(
          "Cycle detected in grade transitions in {.arg ratios}.",
          "i" = paste0(
            "Remove or correct the row that leads back to the same grade or a ",
            "lower one, so the rows form a single chain from the lowest grade ",
            "to the highest."
          )
        ),
        class = "enrollcast_error_cyclic_transitions",
        call = call
      )
    }
    cur <- nxt[[cur]]
    order <- c(order, cur)
  }
  # A separate loop has no entry grade of its own, so the walk never reaches it.
  # Released versions give these tables this class, so keep it.
  unreached <- setdiff(from, order)
  if (length(unreached)) {
    ec_abort(
      c(
        "The rows of {.arg ratios} don't form a single chain of grades.",
        "x" = "Grade{?s} not linked to the rest: {.field {unreached}}.",
        "i" = paste0(
          "Remove or correct {cli::qty(unreached)}",
          "{?the row for this grade/the rows for these grades} so the rows form a single chain from the ",
          "lowest grade to the highest."
        )
      ),
      class = "enrollcast_error_unknown_grade",
      call = call
    )
  }
  order
}

# Validate ratio values: must be numeric and non-negative.
check_ratio_values <- function(ratio, call = rlang::caller_env()) {
  if (!is.numeric(ratio)) {
    ec_abort(
      c(
        "The {.field ratio} column of {.arg ratios} must be numeric.",
        "x" = "{.field ratio} is {.cls {class(ratio)}}."
      ),
      class = "enrollcast_error_ratio_type",
      call = call
    )
  }
  if (any(ratio < 0, na.rm = TRUE)) {
    ec_abort(
      c(
        "The {.field ratio} column of {.arg ratios} must be non-negative.",
        "x" = "Found {sum(ratio < 0, na.rm = TRUE)} negative value{?s}."
      ),
      class = "enrollcast_error_ratio_negative",
      call = call
    )
  }
  if (any(ratio == Inf, na.rm = TRUE)) {
    ec_abort(
      c(
        "The {.field ratio} column of {.arg ratios} must be finite.",
        "x" = "Found {sum(ratio == Inf, na.rm = TRUE)} infinite value{?s}.",
        "i" = paste0(
          "An infinite ratio comes from a zero-enrollment feeder ",
          "grade; drop or adjust it before building the matrix."
        )
      ),
      class = "enrollcast_error_ratio_infinite",
      call = call
    )
  }
  invisible(ratio)
}

# Grade labels in `ratios` must not be missing, and each grade may be fed by
# only one ratio row.
check_ratio_labels <- function(from, to, call = rlang::caller_env()) {
  n_na <- sum(is.na(from)) + sum(is.na(to))
  if (n_na > 0) {
    ec_abort(
      c(
        paste0(
          "{.field grade_from} and {.field grade_to} ",
          "in {.arg ratios} must not be missing."
        ),
        "x" = "Found {n_na} missing grade label{?s}."
      ),
      class = "enrollcast_error_grade_na",
      call = call
    )
  }
  if (anyDuplicated(to)) {
    ec_abort(
      c(
        "Each grade in {.arg ratios} may be fed by only one progression ratio.",
        "x" = paste0(
          "Grade{?s} fed more than once: ",
          "{.field {unique(to[duplicated(to)])}}."
        ),
        "i" = "Check {.field grade_to} in {.arg ratios} for duplicate rows."
      ),
      class = "enrollcast_error_duplicate_feeder",
      call = call
    )
  }
  invisible(NULL)
}

# Validate from/to transitions against the resolved grade order.
check_projection_grades <- function(
  from,
  to,
  grade_order,
  call = rlang::caller_env()
) {
  grade_count <- length(grade_order)
  if (grade_count < 2) {
    ec_abort(
      c(
        "A projection matrix needs at least 2 grades.",
        "x" = "Found {.val {grade_count}} grade{?s}.",
        "i" = "Supply a longer series via {.arg ratios} or {.arg grade_order}."
      ),
      class = "enrollcast_error_too_few_grades",
      call = call
    )
  }

  from_index <- match(from, grade_order)
  to_index <- match(to, grade_order)

  if (anyNA(to_index) || anyNA(from_index)) {
    unknown <- setdiff(unique(c(from, to)), grade_order)
    ec_abort(
      c(
        paste0(
          "{.arg ratios} references {cli::qty(unknown)} ",
          "grade{?s} not in {.arg grade_order}."
        ),
        "x" = "Unknown grade{?s}: {.field {unknown}}.",
        "i" = "Known grades: {.field {grade_order}}."
      ),
      class = "enrollcast_error_unknown_grade",
      call = call
    )
  }

  missing_in <- setdiff(grade_order[-1], to)
  if (length(missing_in)) {
    ec_abort(
      c(
        "Every non-entry grade must be fed by a progression ratio.",
        "x" = "Missing ratio{?s} feeding grade{?s}: {.field {missing_in}}.",
        "i" = paste0(
          "{cli::qty(missing_in)}Add row{?s} to {.arg ratios} ",
          "with {.field grade_to} set to {?this/these} grade{?s}."
        )
      ),
      class = "enrollcast_error_missing_ratio",
      call = call
    )
  }
  invisible(list(from = from_index, to = to_index))
}

# Every transition must feed the grade immediately above it in grade_order.
check_subdiagonal <- function(
  from,
  to,
  grade_order,
  grade_indices,
  call = rlang::caller_env()
) {
  bad <- which(grade_indices$to != grade_indices$from + 1L)
  if (length(bad)) {
    pairs <- paste0(from[bad], " -> ", to[bad])
    ec_abort(
      c(
        paste0(
          "Each ratio in {.arg ratios} must feed ",
          "the next grade up in {.arg grade_order}."
        ),
        "x" = "Non-adjacent transition{?s}: {.val {pairs}}.",
        "i" = "Grade order: {.field {grade_order}}."
      ),
      class = "enrollcast_error_nonadjacent_transition",
      call = call
    )
  }
  invisible(NULL)
}

# Warn when ratios contain NA/NaN; they propagate into the projection.
warn_na_ratios <- function(ratio) {
  n_na <- sum(is.na(ratio))
  if (n_na > 0) {
    ec_warn(
      c(
        paste0(
          "{n_na} ratio{?s} in {.arg ratios} ",
          "{?is/are} {.val {NA}} or {.val {NaN}}."
        ),
        "!" = paste0(
          "{cli::qty(n_na)}Grade{?s} fed by {?this/these} ",
          "ratio{?s} will project as {.val {NA}}."
        )
      ),
      class = "enrollcast_warning_ratio_na"
    )
  }
  invisible(ratio)
}

#' Build the projection matrix
#'
#' Builds the matrix that moves enrollment forward by one year. Each row and
#' column is a grade. Each ratio appears where the row for a grade meets the
#' column for the grade below it. The entry grade is the lowest grade. Its row is
#' all zeros because you supply its enrollment to [project_enrollment()].
#'
#' @param ratios The progression ratios, usually from [progression_ratios()].
#'   To supply your own, use a data frame (tibbles also work) with columns
#'   `grade_from`, `grade_to`, and `ratio`. The rows must link every grade to the
#'   next one up, with no gaps, repeats, or missing grade names. Ratios can't be
#'   negative or infinite. A ratio is infinite if the lower grade had no
#'   students. Missing ratios (`NA` or `NaN`) are kept, with a warning.
#' @param grade_order Optional. The grades from lowest to highest, as a character
#'   vector with no repeated or missing values. If you leave it out, the order
#'   comes from `grade_from` and `grade_to`. Every grade except the lowest must
#'   appear in the `grade_to` column of `ratios`.
#' @return A square numeric matrix. The row and column names are the grades.
#' @family projection workflow
#' @export
#'
#' @examples
#' ratios <- data.frame(
#'   grade_from = c("K", "1"),
#'   grade_to = c("1", "2"),
#'   ratio = c(0.92, 0.97)
#' )
#' progression_matrix(ratios)
progression_matrix <- function(ratios, grade_order = NULL) {
  check_data_frame(
    ratios,
    "ratios",
    "enrollcast_error_ratios_type"
  )
  check_columns(ratios, c("grade_from", "grade_to", "ratio"), "ratios")
  check_ratio_values(ratios$ratio)
  from <- as.character(ratios$grade_from)
  to <- as.character(ratios$grade_to)
  check_ratio_labels(from, to)

  if (is.null(grade_order)) {
    grade_order <- chain_order(from, to)
  } else {
    grade_order <- as.character(grade_order)
    check_grade_order_arg(grade_order)
  }

  grade_indices <- check_projection_grades(from, to, grade_order)
  check_subdiagonal(from, to, grade_order, grade_indices)
  warn_na_ratios(ratios$ratio)

  projection_matrix <- matrix(
    0,
    nrow = length(grade_order),
    ncol = length(grade_order),
    dimnames = list(grade_order, grade_order)
  )
  projection_matrix[cbind(grade_indices$to, grade_indices$from)] <- ratios$ratio
  projection_matrix
}
