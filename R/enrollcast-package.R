#' @details
#' To project enrollment:
#'
#' 1. Estimate grade progression ratios from past enrollment with
#'    [progression_ratios()].
#' 2. If you want to check the ratios, view them as a matrix with
#'    [progression_matrix()].
#' 3. Project enrollment from a base year with [project_enrollment()].
#'
#' If a school is moving to temporary space, use [swing_schedule()] to model
#' enrollment during the move and afterwards. See `vignette("swing-schedules")`
#' for examples.
#'
#' See `vignette("enrollcast")` for examples and for what a projection can
#' and can't tell you.
"_PACKAGE"
