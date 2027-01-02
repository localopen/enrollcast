# Build a schedule for a temporary school move and recovery

Builds a schedule for a school that moves to temporary space (a "swing")
and then recovers. Pass the result to the `schedule` argument of
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md).

## Usage

``` r
swing_schedule(
  ratios,
  horizon,
  swing_years,
  recovery,
  entry = NULL,
  grade_order = NULL
)
```

## Arguments

- ratios:

  The progression ratios. Supply one of these:

  - a table of ratios, such as one from
    [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)

  - a projection matrix, such as one from
    [`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md)

  - a list of tables or matrices, with one for each projected year, to
    use different ratios in different years

  Every year must have the same grades in the same order. To open a
  grade later, include it in every matrix and set its row to zero until
  it opens.

- horizon:

  The number of years to project, as a whole number of 1 or more.

- swing_years:

  The number of swing years, as a whole number. Use `0` for none. Swing
  years come first in the projection.

- recovery:

  Total school enrollment for each recovery year, in order. Recovery
  years come right after the swing years. Supply totals, not
  multipliers. Values can't be missing, negative, or infinite. Use
  `numeric(0)` for no recovery years.

- entry:

  Enrollment for the entry grade in every projected year, including
  swing and recovery years. This is required. Supply a numeric vector
  with one value for each year, or a data frame with an `enrollment` or
  `value` column. Values can't be missing, negative, or infinite. In
  swing and recovery years, the entry grade is scaled with the other
  grades, so the results will usually differ from the values you supply.

- grade_order:

  Optional. The grades from lowest to highest, as a character vector. If
  you leave it out, the order comes from each ratios table or matrix.

## Value

A list with one step for each projected year. The Schedules section of
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
explains what a step contains.

## Details

Every year, students move up a grade and a new entry class arrives. The
schedule has three stages:

1.  **Swing years:** grades are scaled so that total enrollment stays at
    the base-year total.

2.  **Recovery years:** grades are scaled to add up to the totals you
    supply in `recovery`.

3.  **Later years:** grades aren't scaled. Enrollment follows the ratios
    and your `entry` values.

Each year starts from the previous year's scaled grades. If your last
recovery total is much higher or lower than the ratios and `entry`
values support, later totals will move away from it.

Ratios based on recovery years can be too high, because they include
students coming back to the school. In that case, supply `ratios` as a
list and use typical ratios for the years after recovery.

To update code written for enrollcast 0.1.0, see
[`vignette("swing-schedules")`](https://localopen.github.io/enrollcast/dev/articles/swing-schedules.md).

## See also

[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)

## Examples

``` r
ratios <- data.frame(
  grade_from = c("K", "1"), grade_to = c("1", "2"), ratio = c(0.92, 0.97)
)
schedule <- swing_schedule(ratios,
  horizon = 6, swing_years = 2,
  recovery = c(225, 245, 260), entry = rep(90, 6)
)
project_enrollment(c(K = 80, `1` = 66, `2` = 60), schedule = schedule)
#>    year grade enrollment
#> 1     1     K   81.45154
#> 2     1     1   66.60926
#> 3     1     2   57.93920
#> 4     2     K   80.76798
#> 5     2     1   67.24870
#> 6     2     2   57.98332
#> 7     3     K   88.22077
#> 8     3     1   72.83756
#> 9     3     2   63.94167
#> 10    4     K   91.18520
#> 11    4     1   82.23194
#> 12    4     2   71.58285
#> 13    5     K   92.25115
#> 14    5     1   85.98872
#> 15    5     2   81.76013
#> 16    6     K   90.00000
#> 17    6     1   84.87106
#> 18    6     2   83.40906
```
