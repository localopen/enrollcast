# Ratio-summary helpers for progression_ratios(). Not exported.

check_weights_supplied <- function(
  method,
  weights,
  call = rlang::caller_env()
) {
  if (method != "weighted" && !is.null(weights)) {
    ec_abort(
      "{.arg weights} may only be supplied for {.code method = \"weighted\"}.",
      class = "enrollcast_error_weights_unused",
      call = call
    )
  }
  if (method == "weighted" && is.null(weights)) {
    ec_abort(
      "{.arg weights} is required for {.code method = \"weighted\"}.",
      class = "enrollcast_error_weights_missing",
      call = call
    )
  }
}

check_weights_values <- function(weights, call = rlang::caller_env()) {
  bad <- !is.numeric(weights) ||
    anyNA(weights) ||
    !all(is.finite(weights)) ||
    any(weights < 0)
  if (bad) {
    ec_abort(
      "{.arg weights} must be numeric, finite, non-missing, and non-negative.",
      class = "enrollcast_error_weights_values",
      call = call
    )
  }
}

check_weights_shape <- function(weights, R, call = rlang::caller_env()) {
  if (length(weights) != ncol(R)) {
    ec_abort(
      c(
        "{.arg weights} length must equal the number of transition years used.",
        "x" = "{.arg weights} has length {length(weights)}.",
        "i" = "There {?is/are} {ncol(R)} transition year{?s}."
      ),
      class = "enrollcast_error_weights_length",
      call = call
    )
  }
  if (sum(weights) <= 0) {
    ec_abort(
      "{.arg weights} must have a positive sum.",
      class = "enrollcast_error_weights_sum",
      call = call
    )
  }
}

summarise_ratio_row <- function(x, method, weights) {
  observed <- !is.na(x)
  if (!any(observed)) {
    return(NA_real_)
  }
  if (method == "weighted" && sum(weights[observed]) == 0) {
    return(NA_real_)
  }
  switch(
    method,
    mean = mean(x, na.rm = TRUE),
    median = stats::median(x, na.rm = TRUE),
    geometric = exp(mean(log(x), na.rm = TRUE)),
    last = {
      observed_values <- x[observed]
      observed_values[[length(observed_values)]]
    },
    weighted = stats::weighted.mean(x, w = weights, na.rm = TRUE)
  )
}

# Label each row of a ratio matrix by its grade pair, e.g. "K -> 1". Row names
# hold only destination grades, so the feeders come from `grade_order`: every
# grade from lowest to highest, one more than `R` has rows. Without it, fall
# back to the destination grade or the row number.
grade_pair_labels <- function(R, grade_order = NULL) {
  if (!is.null(grade_order)) {
    return(paste0(grade_order[-length(grade_order)], " -> ", grade_order[-1]))
  }
  if (is.null(rownames(R))) {
    return(as.character(seq_len(nrow(R))))
  }
  rownames(R)
}

# Check the summary, not the ratios: a grade with both 0 and Inf has a geometric
# mean of NaN, not 0.
warn_geometric_zero <- function(summarised_ratios, grade_pairs) {
  affected <- grade_pairs[summarised_ratios %in% 0]
  if (length(affected) > 0) {
    ec_warn(
      c(
        paste0(
          "A ratio of 0 makes the geometric mean 0 for ",
          "{length(affected)} grade pair{?s}."
        ),
        "!" = "Affected grade pair{?s}: {.val {affected}}.",
        "i" = paste0(
          "If you didn't expect 0, check {.arg data} or try ",
          "{.code method = \"mean\"} or {.code method = \"median\"}."
        )
      ),
      class = "enrollcast_warning_geometric_zero"
    )
  }
  invisible(summarised_ratios)
}

# Collapse a (grades x transition-years) ratio matrix to one ratio per grade.
# `grade_order` only labels grade pairs in warnings.
summarise_ratios <- function(
  R,
  method,
  weights = NULL,
  grade_order = NULL,
  call = rlang::caller_env()
) {
  check_weights_supplied(method, weights, call = call)
  if (method == "weighted") {
    check_weights_values(weights, call = call)
    check_weights_shape(weights, R, call = call)
    # `weights` is aligned most-recent -> oldest; rows of R run oldest ->
    # newest, so reverse to line the weights up with the columns.
    weights <- rev(weights)
  }
  summarised_ratios <- apply(
    R,
    1,
    summarise_ratio_row,
    method = method,
    weights = weights
  )
  if (method == "geometric") {
    warn_geometric_zero(
      summarised_ratios,
      grade_pair_labels(R, grade_order)
    )
  }
  summarised_ratios
}
