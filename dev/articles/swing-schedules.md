# Swing schedules

``` r

library(enrollcast)
```

For the basic projection workflow, see [Get started with
enrollcast](https://localopen.github.io/enrollcast/dev/articles/enrollcast.md)
([`vignette("enrollcast")`](https://localopen.github.io/enrollcast/dev/articles/enrollcast.md)).

## Modeling a temporary school move

When a school is modernized, it may move to temporary space (a “swing”).
It usually loses students during the move and regains them after it
returns.
[`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
models this in three stages:

1.  **Swing years:** total enrollment stays at the base-year total.
2.  **Recovery years:** total enrollment matches the targets you supply.
3.  **Later years:** enrollment follows the ratios and your entry
    numbers, with no target.

In every stage, students move up a grade each year and a new entry class
arrives. In swing and recovery years, all grades are then scaled up or
down by the same percentage so that they add up to that year’s total.

Use enrollment in the year the school moves out, after any loss from the
move, as the base. This example uses illustrative progression ratios:

``` r

ratios <- progression_ratios(
  data.frame(
    year = rep(2021:2022, each = 3),
    grade = rep(c("K", "1", "2"), 2),
    enrollment = c(110, 95, 88, 120, 99, 91)
  ),
  grade_order = c("K", "1", "2")
)
base_at_move <- c(K = 80, `1` = 66, `2` = 60)
schedule <- swing_schedule(
  ratios,
  horizon = 6,
  swing_years = 2,
  recovery = c(225, 245, 260),
  entry = rep(90, 6)
)
recovered <- project_enrollment(
  base_at_move,
  schedule = schedule,
  start_year = 2023
)
recovered
#>    year grade enrollment
#> 1  2024     K   82.31913
#> 2  2024     1   65.85530
#> 3  2024     2   57.82557
#> 4  2025     K   81.61301
#> 5  2025     1   67.18312
#> 6  2025     2   57.20387
#> 7  2026     K   88.89140
#> 8  2026     1   72.54695
#> 9  2026     2   63.56165
#> 10 2027     K   92.06888
#> 11 2027     1   81.84132
#> 12 2027     2   71.08980
#> 13 2028     K   93.13160
#> 14 2028     1   85.74522
#> 15 2028     2   81.12318
#> 16 2029     K   90.00000
#> 17 2029     1   83.81844
#> 18 2029     2   82.13490
tapply(recovered$enrollment, recovered$year, sum)
#>     2024     2025     2026     2027     2028     2029 
#> 206.0000 206.0000 225.0000 245.0000 260.0000 255.9533
```

The totals for the first two years equal the base-year total, 206. The
next three match the recovery targets: 225, 245, and 260. In the sixth
year (2029), no target applies: students advance from the scaled 2028
grades at the progression ratios, kindergarten is the supplied entry
value of 90, and total enrollment is 255.95.

Keep these points in mind:

- **Targets aren’t checked for realism.** `enrollcast` checks that
  recovery targets are finite, non-missing, non-negative numbers, then
  scales the grades to match them even if those totals aren’t realistic
  for your school.
- **Entry numbers are scaled too.** In swing and recovery years, the
  entry grade in the output will usually differ from the number you
  supplied. In later years, it is exactly the number you supplied.
- **Totals can shift after recovery.** The scaled grades are the
  starting point for the next year. If your last target is much higher
  or lower than the ratios and entry numbers support, later totals will
  move away from it.
- **Ratios from recovery years can be too high.** They include students
  coming back to the school, which won’t continue. If your ratios come
  from those years, use typical ratios for the years after recovery. The
  next section shows how to change ratios by year.

### Changing ratios and opening grades

To use different ratios in different years, give `ratios` a list with
one ratios table or projection matrix for each projected year. Every one
must cover the same grades in the same order, including grades that
haven’t opened yet.

To keep a grade closed, set its row in the matrix to zero. In the year
it opens, use a matrix that has its ratio. To keep the entry grade
closed, set its `entry` value to zero.

Recovery targets are for the whole school, so set each one to cover only
the grades open that year.

In this example, grade 2 is closed for two years and opens in the third:

``` r

m <- progression_matrix(ratios)
closed <- m
closed["2", ] <- 0
opening <- swing_schedule(
  ratios = list(closed, closed, m, m),
  horizon = 4,
  swing_years = 1,
  recovery = c(165, 235),
  entry = rep(90, 4)
)
project_enrollment(c(K = 80, `1` = 66, `2` = 0), schedule = opening)
#>    year grade enrollment
#> 1     1     K   81.11111
#> 2     1     1   64.88889
#> 3     1     2    0.00000
#> 4     2     K   91.10429
#> 5     2     1   73.89571
#> 6     2     2    0.00000
#> 7     3     K   87.11656
#> 8     3     1   79.36693
#> 9     3     2   68.51651
#> 10    4     K   90.00000
#> 11    4     1   78.40491
#> 12    4     2   76.02516
```

### Building your own schedule

[`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
returns a list with one step for each projected year. You can also build
this list yourself and pass it to
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md).
Each step is `list(matrix = m, entry = value)`. To scale a year’s grades
to a total, add `total`: use a number, or `"base"` for the base-year
total.

For the full rules, including how missing values and totals of zero are
handled, see the Schedules section of
[`?project_enrollment`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md).

### Updating code written for enrollcast 0.1.0

In enrollcast 0.1.0, students didn’t move up a grade during swing and
recovery years, `recovery` took multipliers (a vector or a grade-by-year
matrix) instead of annual totals, and `entry` applied only to the normal
years after recovery. When there were no normal years, `entry` had to be
empty. In this six-year example (two swing years and three recovery
years), only the sixth year took an entry value:

``` r

# 0.1.0: recovery as year-over-year multipliers; entry only after recovery
swing_schedule(
  ratios,
  horizon = 6,
  swing_years = 2,
  recovery = c(1.09, 1.09, 1.06),
  entry = 90
)
```

Starting in 0.2.0, `recovery` no longer accepts a grade-by-year matrix
of multipliers. Multiply the post-move total by the cumulative recovery
multipliers to get annual targets, and supply `entry` for every
projected year (including swing and recovery years):

``` r

targets <- sum(base_at_move) * cumprod(c(1.09, 1.09, 1.06))
updated_schedule <- swing_schedule(
  ratios,
  horizon = 6,
  swing_years = 2,
  recovery = targets,
  entry = rep(90, 6)
)
```

The results won’t match 0.1.0 exactly. Totals for the swing and recovery
years are the same, but enrollment in each grade differs because
students now move up a grade in those years. Totals after recovery can
differ too. In this example, the sixth-year total is 255.7, compared
with 260.3 in 0.1.0.
