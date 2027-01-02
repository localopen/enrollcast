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

# Label each column of a ratio matrix by its years, e.g. "2021 -> 2022". Column
# names hold only the destination years, and transitions always join adjacent
# years. Without names, fall back to the column number.
transition_labels <- function(R) {
  if (is.null(colnames(R))) {
    return(paste("transition", seq_len(ncol(R))))
  }
  destination_years <- as.numeric(colnames(R))
  paste0(destination_years - 1, " -> ", destination_years)
}

# Grade pairs are grouped by the transition they use, so the message stays short
# when a whole year is missing.
warn_last_fallback <- function(R, grade_pairs) {
  observed <- !is.na(R)
  fallback <- which(!observed[, ncol(R)] & rowSums(observed) > 0)
  if (length(fallback) > 0) {
    transitions <- transition_labels(R)
    used <- max.col(observed[fallback, , drop = FALSE], ties.method = "last")
    used_columns <- sort(unique(used), decreasing = TRUE)
    affected <- lapply(used_columns, function(column) {
      cli::cli_vec(
        grade_pairs[fallback[used == column]],
        style = list("vec-trunc" = Inf)
      )
    })
    names(affected) <- transitions[used_columns]
    # Refer to the labels by index: cli would evaluate any braces in them if
    # they were pasted into the message.
    groups <- seq_along(affected)
    affected_bullets <- paste0(
      "Used {names(affected)[[",
      groups,
      "]]} for {.val {affected[[",
      groups,
      "]]}}."
    )
    ec_warn(
      c(
        paste0(
          "The latest ratio ({transitions[[ncol(R)]]}) is missing or {.val {NaN}} for ",
          "{length(fallback)} grade pair{?s}, so {.code method = \"last\"} ",
          "used {?an older ratio/older ratios}."
        ),
        stats::setNames(affected_bullets, rep("!", length(groups))),
        "i" = paste0(
          "If you don't want to use an older ratio, replace it in the result ",
          "before projecting."
        ),
        "i" = paste0(
          "Or set {.code n_years = 1} to get {.val {NA}}. A projection from ",
          "{.arg ratios} is then {.val {NA}} for the higher grade in ",
          "{cli::qty(length(fallback))}{?that pair/those pairs} in the first ",
          "year, and for every grade except the lowest after that."
        )
      ),
      class = "enrollcast_warning_last_fallback"
    )
  }
  invisible(R)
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
  if (method == "last") {
    warn_last_fallback(R, grade_pair_labels(R, grade_order))
  }
  summarised_ratios
}
