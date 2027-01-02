# Calculate grade progression ratios

Calculates grade progression ratios from past enrollment. A ratio
compares enrollment in a grade with enrollment in the grade below it one
year earlier. For example, 100 kindergartners in 2022 and 92
first-graders in 2023 give a ratio of 0.92. `progression_ratios()`
calculates a ratio for each pair of years, then combines them into one
ratio for each grade. The lowest grade has no ratio because no grade
feeds into it.

## Usage

``` r
progression_ratios(
  data,
  year = "year",
  grade = "grade",
  enrollment = "enrollment",
  method = c("mean", "geometric", "median", "last", "weighted"),
  n_years = NULL,
  weights = NULL,
  grade_order = NULL
)
```

## Arguments

- data:

  Past enrollment, as a data frame with one row for each grade in each
  year. Tibbles also work. Enrollment must be numeric. It can be `NA`,
  but not negative, infinite, or `NaN`. Years must be whole numbers,
  with none missing.

- year, grade, enrollment:

  The names of the columns in `data` that hold the year, grade, and
  enrollment. Each must be a single string naming a different column.
  The defaults are `"year"`, `"grade"`, and `"enrollment"`.

- method:

  How to combine the ratios from different years into one ratio for each
  grade:

  - `"mean"` (default): The average, with every transition counted
    equally. Use it when enrollment patterns have been stable.

  - `"median"`: The middle ratio. Use it when one or two unusual years
    shouldn't affect the result much.

  - `"geometric"`: The geometric mean. Use it when unusually high ratios
    should count for less than they do in the average. If any ratio is 0
    and none is infinite, the result is 0 and you get a warning.

  - `"last"`: The most recent ratio available for each grade. Use it
    when the latest year reflects a lasting change, such as a new school
    boundary. If the latest ratio is missing or `NaN`, the most recent
    older one is used, with a warning. If there is no older ratio, the
    result is `NA`.

  - `"weighted"`: An average that uses your `weights`. Use it when some
    transitions, such as recent ones, should count for more than others.

- n_years:

  Optional. How many of the most recent transitions to use. A transition
  is the change from one year to the next, so `n_years = 3` needs four
  years of data in a row. If there are fewer transitions, all are used.

- weights:

  One weight for each transition used, newest first. With three
  transitions, `weights = c(3, 2, 1)` gives the latest one the most
  weight. Weights can't be negative, infinite, or missing, and at least
  one must be more than zero. Use only with `method = "weighted"`.

- grade_order:

  Optional. The grades from lowest to highest, as a character vector. If
  you leave it out, the order comes from the factor levels if the grade
  column is a factor. Otherwise, grades are sorted as numbers if
  possible, or alphabetically with a warning.

## Value

A data frame with columns `grade_from`, `grade_to`, and `ratio`. It has
one row for each grade except the lowest.

## Details

This is also called the cohort survival method.

## Missing years

Ratios are only calculated between one year and the next. If a year is
missing from `data`, you get a warning and the transitions that need
that year are skipped. All years in `data` are checked, so you may get
this warning even if `n_years` leaves out the years around the gap. If
`data` has no two years in a row, you get an error.

## Grades with no students

If a grade had no students, the ratio for the next grade up a year later
divides by zero. You get a warning that names the grades and years.

If the next grade had no students either, the ratio is `NaN`. It is
ignored, like a missing ratio. If a grade has no other ratios to use,
its result is `NA`.

If the next grade did have students, the ratio is `Inf`. It is not
ignored, and its effect depends on `method`:

- `"mean"`: The result is `Inf`.

- `"median"`: The result is `Inf` if at least half of the ratios that
  aren't ignored are `Inf`.

- `"geometric"`: The result is `Inf`, or `NaN` if another ratio is 0.

- `"last"`: The result is `Inf` if the most recent ratio available is
  `Inf`.

- `"weighted"`: The result is `Inf` if the `Inf` ratio has a weight
  above zero.

[`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md)
doesn't accept infinite ratios, so replace them before you project.

## See also

Other projection workflow:
[`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md),
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)

## Examples

``` r
history <- data.frame(
  year = rep(2021:2023, each = 3),
  grade = factor(rep(c("K", "1", "2"), 3), levels = c("K", "1", "2")),
  enrollment = c(100, 90, 80, 110, 95, 88, 120, 99, 91)
)
progression_ratios(history)
#>   grade_from grade_to     ratio
#> 1          K        1 0.9250000
#> 2          1        2 0.9678363

# Weights go from newest to oldest. Here, 2022 to 2023 gets a weight of 2
# and 2021 to 2022 gets a weight of 1.
progression_ratios(history, method = "weighted", weights = c(2, 1))
#>   grade_from grade_to     ratio
#> 1          K        1 0.9166667
#> 2          1        2 0.9645224

# You can check the K to 1 ratio with stats::weighted.mean(). These ratios
# go from oldest to newest, so reverse the weights to match.
k_ratios <- c(95 / 100, 99 / 110) # 2021 to 2022, then 2022 to 2023
stats::weighted.mean(k_ratios, rev(c(2, 1)))
#> [1] 0.9166667
```
