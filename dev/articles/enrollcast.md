# Projecting enrollment with enrollcast

``` r

library(enrollcast)
```

## The grade progression ratio method

The grade progression ratio method, also called cohort survival, starts
from one question: of this year’s students in one grade, how many will
be in the next grade next year?

The answer is a ratio. If a school has 100 kindergartners this year and
92 first-graders next year, the kindergarten-to-grade-1 ratio is 0.92.
The ratio captures every reason the number changed: students who left,
students who arrived, and students who repeated a grade.

`enrollcast` estimates these ratios from past enrollment, then uses them
to project future enrollment.

This guide uses these terms:

- **Entry grade:** the lowest grade in your data, such as kindergarten.
- **Transition:** the change from one year to the next, such as 2022 to
  2023.
- **Base year:** the year the projection starts from, usually the latest
  year you have data for.
- **Horizon:** the number of years you project.

## Example data

This example uses three years of enrollment for three grades:

``` r

history <- data.frame(
  year = rep(2021:2023, each = 3),
  grade = factor(rep(c("K", "1", "2"), 3), levels = c("K", "1", "2")),
  enrollment = c(100, 90, 80, 110, 95, 88, 120, 99, 91)
)
history
#>   year grade enrollment
#> 1 2021     K        100
#> 2 2021     1         90
#> 3 2021     2         80
#> 4 2022     K        110
#> 5 2022     1         95
#> 6 2022     2         88
#> 7 2023     K        120
#> 8 2023     1         99
#> 9 2023     2         91
```

## Step 1: Estimate progression ratios

``` r

ratios <- progression_ratios(history, method = "mean")
ratios
#>   grade_from grade_to     ratio
#> 1          K        1 0.9250000
#> 2          1        2 0.9678363
```

[`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
compares each year with the year right after it. If a year is missing
from your data, the function warns you and skips the transitions that
need that year. It checks all of your data for missing years, even if
you use `n_years` to select only recent transitions. If your data has no
two years in a row, you get an error.

You don’t need to build a matrix yourself, but you can look at the one
`enrollcast` uses. Each ratio appears where the row for a grade meets
the column for the grade below it. The entry-grade row is all zeros
because you supply those numbers yourself.

``` r

progression_matrix(ratios)
#>       K         1 2
#> K 0.000 0.0000000 0
#> 1 0.925 0.0000000 0
#> 2 0.000 0.9678363 0
```

## Step 2: Project enrollment

No grade feeds into the entry grade (kindergarten here), so you need to
supply its future enrollment. You might base it on birth data or planned
housing.

``` r

base <- history[history$year == 2023, c("grade", "enrollment")]
projection <- project_enrollment(
  base = base,
  ratios = ratios,
  horizon = 3,
  entry = c(125, 130, 128),
  start_year = 2023
)
projection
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

## Combining history and projection

[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
returns only the projected years. To put past and projected enrollment
in one table, for example to plot them, combine the two:

``` r

observed <- data.frame(
  year = history$year,
  grade = as.character(history$grade),
  enrollment = history$enrollment
)
combined <- rbind(observed, projection)
head(combined)
#>   year grade enrollment
#> 1 2021     K        100
#> 2 2021     1         90
#> 3 2021     2         80
#> 4 2022     K        110
#> 5 2022     1         95
#> 6 2022     2         88
```

## What a projection can and can’t tell you

A projection shows what would happen if two things were true:

- students keep moving from grade to grade at the rates you estimated
- the entry grade enrolls the numbers you supplied

If either turns out differently, so will enrollment.

### There is no margin of error

[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
returns one number for each grade and year. It doesn’t give a range or
say how likely the number is to be right. Decimals in the output don’t
mean the projection is precise.

To see how far off the method would have been for your data, see
[Checking a projection against
history](#checking-a-projection-against-history).

### Ratios stay the same every year

When you supply `ratios`,
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
uses the same ratios for every projected year. In the example above,
grade 1 is always 0.925 times the previous year’s kindergarten
enrollment:

- 2025: 125 × 0.925 = 115.625
- 2026: 130 × 0.925 = 120.25

The projection doesn’t know about anything that changes these rates
after the base year. Examples are a new school boundary, a school
opening or closing nearby, or a new policy on repeating grades.

Unusual years in your data also affect the ratios. A boundary change, a
school closure, or the pandemic can make a ratio higher or lower than
you should expect in future. You can:

- use `n_years` to leave out older transitions
- choose a `method` that gives unusual years less weight, such as
  `"median"`
- edit the ratios table before you project

`n_years` counts transitions, not years. For example, `n_years = 3`
needs four years of data in a row. If your data has fewer transitions,
all of them are used.

Ratios are less reliable for small groups. In a grade of 20, two
students moving away changes that year’s ratio by 0.1. Expect
projections for a small school to change more than projections for a
district each time you add a year of data.

To use different ratios in different years, see [Changing ratios and
opening grades](#changing-ratios-and-opening-grades).

### Long projections depend on your entry numbers

`enrollcast` doesn’t estimate future entry-grade enrollment. You supply
it with `entry`. If you don’t,
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
warns you and uses the base-year number for every projected year.

Each year, one more grade is made up of students from your entry numbers
instead of students enrolled in the base year. In a K to 12 projection,
this includes every grade from year 13 onward. The further ahead you
project, the more the results depend on your entry numbers.

### Projected enrollment isn’t rounded

Each value is an expected count, so a grade can show 95.81579 students.
Use the unrounded values in any further calculations, and round only the
numbers you present. To get a total, add the unrounded grades and then
round. The rounded grades may not add up to exactly that number.

### Schools are projected separately

[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
projects one school, district, or other group at a time, using only the
data you give it for that group. This has two effects.

**School projections may not add up to the district projection.**
Suppose a district has two schools. You can project each school and add
the results, or add the schools’ enrollment together first and project
the total:

|  | K last year | Grade 1 this year | Ratio | K this year | Projected grade 1 next year |
|:---|---:|---:|---:|---:|---:|
| School A | 100 | 90 | 0.90 | 60 | 54 |
| School B | 50 | 50 | 1.00 | 90 | 90 |
| Both, as one group | 150 | 140 | 0.933 | 150 | 140 |

Projected separately, the two schools have 54 + 90 = 144 first-graders.
Projected as one group, they have 140. The answers differ because each
school has its own ratio, and the group’s ratio is a blend of the two.
`enrollcast` doesn’t adjust either answer to match the other. If your
school figures must add up to a district total, you need to adjust them
yourself.

**Moves between schools aren’t tracked.** If students often leave School
A for School B, past moves lower A’s ratios and raise B’s. But if you
expect more students to move in future, changing A’s projection doesn’t
change B’s. You need to change both.

### Checking a projection against history

You can test the method on a year you already have data for. Leave out
the most recent year, project it from the earlier years, and compare the
result with what happened.

This example projects 2023 from 2021 and 2022. It uses the actual 2023
kindergarten enrollment as the entry number, so kindergarten always
matches. Any error in the other grades comes from the ratios.

``` r

train <- history[history$year <= 2022, ]
held_out <- history[history$year == 2023, c("grade", "enrollment")]
names(held_out)[names(held_out) == "enrollment"] <- "observed"
backtest <- project_enrollment(
  base = train[train$year == 2022, c("year", "grade", "enrollment")],
  ratios = progression_ratios(train),
  horizon = 1,
  entry = held_out$observed[held_out$grade == "K"]
)
comparison <- merge(backtest, held_out, by = "grade")
comparison <- comparison[match(backtest$grade, comparison$grade), ]
row.names(comparison) <- NULL
comparison$error <- comparison$enrollment - comparison$observed
comparison
#>   grade year enrollment observed    error
#> 1     K 2023  120.00000      120 0.000000
#> 2     1 2023  104.50000       99 5.500000
#> 3     2 2023   92.88889       91 1.888889
```

The projection for grade 1 is 5.5 students too high. The
kindergarten-to-grade-1 ratio was 0.95 from 2021 to 2022 but fell to
0.90 from 2022 to 2023.

Before you use a projection in a budget, repeat this test for several
past years if you have the data. Also test projections more than one
year ahead. Use the same `method` and `n_years` that you plan to use for
the real projection.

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

In this example, `depressed` is enrollment in the base year, after the
school has lost students because of the move:

``` r

depressed <- c(K = 80, `1` = 66, `2` = 60)
schedule <- swing_schedule(ratios,
  horizon = 6, swing_years = 2,
  recovery = c(225, 245, 260), entry = rep(90, 6)
)
recovered <- project_enrollment(depressed, schedule = schedule, start_year = 2023)
recovered
#>    year grade enrollment
#> 1  2024     K   81.35961
#> 2  2024     1   66.89568
#> 3  2024     2   57.74471
#> 4  2025     K   80.60810
#> 5  2025     1   67.40417
#> 6  2025     2   57.98773
#> 7  2026     K   88.12061
#> 8  2026     1   73.00547
#> 9  2026     2   63.87393
#> 10 2027     K   91.05215
#> 11 2027     1   82.46448
#> 12 2027     2   71.48336
#> 13 2028     K   92.11316
#> 14 2028     1   86.20077
#> 15 2028     2   81.68607
#> 16 2029     K   90.00000
#> 17 2029     1   85.20467
#> 18 2029     2   83.42823
tapply(recovered$enrollment, recovered$year, sum)
#>     2024     2025     2026     2027     2028     2029 
#> 206.0000 206.0000 225.0000 245.0000 260.0000 258.6329
```

The totals for the first two years equal the base-year total, 206. The
next three match the recovery targets: 225, 245, and 260.

Keep these points in mind:

- **Targets aren’t checked.** `enrollcast` scales the grades to match
  your targets, even if the targets aren’t realistic.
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
  horizon = 4, swing_years = 1,
  recovery = c(165, 235), entry = rep(90, 4)
)
project_enrollment(c(K = 80, `1` = 66, `2` = 0), schedule = opening)
#>    year grade enrollment
#> 1     1     K   80.12195
#> 2     1     1   65.87805
#> 3     1     2    0.00000
#> 4     2     K   90.48654
#> 5     2     1   74.51346
#> 6     2     2    0.00000
#> 7     3     K   86.03966
#> 8     3     1   80.01693
#> 9     3     2   68.94341
#> 10    4     K   90.00000
#> 11    4     1   79.58668
#> 12    4     2   77.44329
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
recovery years, and `recovery` took multipliers. To update your code:

1.  Supply an `entry` value for every projected year.
2.  Replace the multipliers with yearly totals. For example, if you used
    `recovery = c(1.09, 1.09, 1.06)`, use
    `recovery = sum(depressed) * cumprod(c(1.09, 1.09, 1.06))`, where
    `depressed` is your base-year enrollment.

`recovery` no longer accepts a matrix of multipliers for each grade.
