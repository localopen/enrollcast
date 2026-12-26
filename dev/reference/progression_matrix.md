# Build the projection matrix

Builds the matrix that moves enrollment forward by one year. Each row
and column is a grade. Each ratio appears where the row for a grade
meets the column for the grade below it. The entry grade is the lowest
grade. Its row is all zeros because you supply its enrollment to
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md).

## Usage

``` r
progression_matrix(ratios, grade_order = NULL)
```

## Arguments

- ratios:

  The progression ratios, usually from
  [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md).
  To supply your own, use a data frame (tibbles also work) with columns
  `grade_from`, `grade_to`, and `ratio`. The rows must link every grade
  to the next one up, with no gaps, repeats, or missing grade names.
  Ratios can't be negative or infinite. A ratio is infinite if the lower
  grade had no students. Missing ratios (`NA` or `NaN`) are kept, with a
  warning.

- grade_order:

  Optional. The grades from lowest to highest, as a character vector
  with no repeated or missing values. If you leave it out, the order
  comes from `grade_from` and `grade_to`. Every grade except the lowest
  must appear in the `grade_to` column of `ratios`.

## Value

A square numeric matrix. The row and column names are the grades.

## See also

Other projection workflow:
[`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md),
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)

## Examples

``` r
ratios <- data.frame(
  grade_from = c("K", "1"),
  grade_to = c("1", "2"),
  ratio = c(0.92, 0.97)
)
progression_matrix(ratios)
#>      K    1 2
#> K 0.00 0.00 0
#> 1 0.92 0.00 0
#> 2 0.00 0.97 0
```
