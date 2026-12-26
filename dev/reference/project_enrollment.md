# Project future enrollment

Projects enrollment in each grade for any number of years. Each year,
the enrollment in a grade is multiplied by a progression ratio to give
the enrollment in the next grade up a year later. You supply enrollment
for the entry grade, which is the lowest grade.

## Usage

``` r
project_enrollment(
  base,
  ratios = NULL,
  horizon = NULL,
  entry = NULL,
  schedule = NULL,
  start_year = NULL
)
```

## Arguments

- base:

  Enrollment in the base year, which is the year the projection starts
  from. This is usually the latest year you have data for. Supply a data
  frame with columns `grade` and `enrollment` (and `year`, if you like),
  or a numeric vector named by grade. Include each grade once.
  Enrollment can't be missing, negative, or infinite.

- ratios:

  The progression ratios, usually from
  [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md).
  To supply your own, use a data frame (tibbles also work) with columns
  `grade_from`, `grade_to`, and `ratio`. The rows must link every grade
  to the next one up, with no gaps, repeats, or missing grade names.
  Ratios can't be negative or infinite. A ratio is infinite if the lower
  grade had no students. Missing ratios (`NA` or `NaN`) are kept, with a
  warning.

- horizon:

  The number of years to project, as a whole number of 1 or more.

- entry:

  Enrollment for the entry grade in each projected year. Supply a
  numeric vector with one value for each year, or a data frame with an
  `enrollment` or `value` column. Values can't be missing, negative, or
  infinite. If `NULL`, the base-year value is used for every year, with
  a warning.

- schedule:

  Optional. A list with one step for each projected year, such as one
  from
  [`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md).
  If you supply it, leave out `ratios` and `entry`. You can also leave
  out `horizon`, which must match the number of steps. See the Schedules
  section.

- start_year:

  Optional. The base year, used to label the results. For example,
  `start_year = 2023` labels the projected years 2024, 2025, and so on.
  It must be a whole number. If `NULL`, the year comes from the `year`
  column of `base`, which must contain only one year. If there isn't a
  `year` column, projected years are numbered 1, 2, 3, and so on.

## Value

A data frame with columns `year`, `grade`, and `enrollment`, with one
row for each grade in each projected year. The base year isn't included.
Enrollment isn't rounded, so it can include fractions of a student.
Round only the numbers you present. The results don't include a margin
of error. See
[`vignette("enrollcast")`](https://localopen.github.io/enrollcast/dev/articles/enrollcast.md)
for what a projection can and can't tell you.

## Details

Most projections need `base`, `ratios`, `horizon`, and `entry`. To use
different ratios in different years, or to make grades add up to a set
total, supply a `schedule` instead of `ratios` and `entry`.

## Schedules

A schedule is a list with one step for each projected year. Use
[`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
to create one, or build it yourself. Each step is a list with these
parts:

- `matrix`: a projection matrix, such as one from
  [`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md).
  It must be square and numeric, with no negative or infinite values.
  Its row names and column names must be the same grades in the same
  order. Every step must use the same grades and order.

- `entry`: enrollment for the entry grade that year, as a single number
  that isn't negative. Use `NULL` to keep the value the matrix gives.

- `total` (optional): the total enrollment for that year. Use a single
  number that isn't negative, or `"base"` for the total of the `base`
  enrollment.

If a step has a `total`, all grades, including the entry grade, are
scaled by the same percentage to add up to it. The next year starts from
the scaled grades. If a step has no `total`, its grades aren't scaled.

**Totals of zero.** If `total` is zero, every grade is zero that year.
Later years then have only the students who join through the entry
grade. You get an error if `total` is more than zero but the projected
enrollment is zero, because there is nothing to scale.

**Missing values.** Missing values (`NA` or `NaN`) in a matrix are kept,
with a warning. The grade in that row then has a missing result, unless
it is the entry grade and you supply its enrollment. If any grade is
missing one year, every grade is missing in later years, except an entry
grade you supply. You get an error if a step has a `total` and any grade
is missing that year.

## See also

Other projection workflow:
[`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md),
[`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)

## Examples

``` r
history <- data.frame(
  year = rep(2021:2023, each = 3),
  grade = factor(rep(c("K", "1", "2"), 3), levels = c("K", "1", "2")),
  enrollment = c(100, 90, 80, 110, 95, 88, 120, 99, 91)
)
ratios <- progression_ratios(history)
base <- subset(history, year == 2023, c("grade", "enrollment"))
project_enrollment(base, ratios,
  horizon = 3, entry = c(125, 130, 128),
  start_year = 2023
)
#>   year grade enrollment
#> 1 2024     K  125.00000
#> 2 2024     1  111.00000
#> 3 2024     2   95.81579
#> 4 2025     K  130.00000
#> 5 2025     1  115.62500
#> 6 2025     2  107.42982
#> 7 2026     K  128.00000
#> 8 2026     1  120.25000
#> 9 2026     2  111.90607
```
