# Get started with enrollcast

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

### Choosing a summary method

| Method | Use when |
|----|----|
| `mean` (default) | History is stable and each transition should count equally. |
| `median` | Unusual transitions should have less influence without dropping them. |
| `geometric` | Ratios vary and unusually high values should pull less than with the arithmetic mean. |
| `last` | The latest transition reflects a lasting change, such as a new boundary. |
| `weighted` | Recent transitions should count more, but not exclusively. |

Use `n_years` to limit the history. It counts transitions: `n_years = 3`
needs four consecutive years. If fewer transitions exist, all are used.

## Step 2: Project enrollment

No grade feeds into the entry grade (kindergarten here), so you need to
supply its future enrollment. Here we use three illustrative
kindergarten counts.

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

### Where entry numbers come from

If entry enrollment goes up and down without a clear trend, you can hold
it at a recent average. For example, if the last three kindergarten
counts were 118, 122, and 120:

``` r

recent_k <- c(118, 122, 120)
rep(mean(recent_k), 3)
#> [1] 120 120 120
```

An average doesn’t suit enrollment that is steadily growing or
shrinking. In the example data, kindergarten grew from 100 to 120 in two
years, so the three-year average, 110, is already too low.

For kindergarten, you could instead multiply the number of local births
for each incoming cohort by the share you expect to enroll. If your
jurisdiction provides an entry-grade forecast, use its annual counts for
the projected years. With `entry = NULL`,
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
warns and holds entry enrollment at its base-year value.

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

Sum the grades by year and use a dashed line for the projection. Start
that line at the last observed total to show where the projection
begins:

``` r

totals <- aggregate(enrollment ~ year, data = combined, FUN = sum)
is_observed <- totals$year <= 2023
plot(
  totals$year,
  totals$enrollment,
  type = "n",
  xlab = "Year",
  ylab = "Total enrollment"
)
lines(totals[is_observed, ])
lines(totals[totals$year >= 2023, ], lty = 2)
legend("topleft", c("Observed", "Projected"), lty = c(1, 2), bty = "n")
```

![Observed school totals from 2021 to 2023 and a dashed projection from
the base year through
2026.](enrollcast_files/figure-html/unnamed-chunk-8-1.png)

## Using your own data

The package includes synthetic enrollment for two sectors from 2023 to
2025. Read your own CSV the same way, replacing the example path with
your file path. The code in this section needs one row per year and
grade within each sector, in columns named `year`, `sector`,
`grade_label`, and `enrollment`. If your columns have other names,
rename them first.

``` r

enrollment_file <- system.file(
  "extdata",
  "synthetic_enrollment.csv",
  package = "enrollcast"
)
sector_history <- read.csv(enrollment_file)
head(sector_history)
#>   school_year year             sector grade grade_label enrollment
#> 1     SY23-24 2023 Traditional Public    -2         PK3        320
#> 2     SY23-24 2023 Traditional Public    -1         PK4        380
#> 3     SY23-24 2023 Traditional Public     0           K        450
#> 4     SY23-24 2023 Traditional Public     1           1        460
#> 5     SY23-24 2023 Traditional Public     2           2        455
#> 6     SY23-24 2023 Traditional Public     3           3        450
```

Use `grade_label` to keep labels such as `PK3` and `K` in the output.
These labels sort alphabetically as `1`, `10`, `11`, `12`, `2`, …, `K`,
`PK3`, `PK4`. Because
[`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
treats adjacent grades in that order as consecutive, alphabetical
sorting would pair the wrong grades as students move up (for example,
`1` feeding `10`, `12` feeding `2`, and `K` feeding `PK3`). Supply
`grade_order` to put the grades in progression order (the numeric
`grade` column already sorts correctly).

If you leave out `grade_order`,
[`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md)
warns that it guessed the order by sorting the labels alphabetically. If
you see that warning, check the order before you use the ratios.

In `project_sector()` below,
`setNames(base$enrollment, base$grade_label)` turns the base-year
enrollment column into a named numeric vector keyed by grade label. That
lets
[`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md)
match each count to the right grade and lets
`base_enrollment[[grade_order[1]]]` pull out the entry grade, which is
the first grade in `grade_order`. If your data covers different grades,
change `grade_order` to match.

``` r

grade_order <- c("PK3", "PK4", "K", as.character(1:12))
project_sector <- function(data) {
  ratios <- progression_ratios(
    data,
    grade = "grade_label",
    grade_order = grade_order
  )
  base_year <- max(data$year)
  base <- data[data$year == base_year, ]
  base_enrollment <- setNames(base$enrollment, base$grade_label)
  project_enrollment(
    base = base_enrollment,
    ratios = ratios,
    horizon = 2,
    entry = rep(base_enrollment[[grade_order[1]]], 2),
    start_year = base_year
  )
}

traditional <- sector_history[sector_history$sector == "Traditional Public", ]
head(project_sector(traditional))
#>   year grade enrollment
#> 1 2026   PK3   311.0000
#> 2 2026   PK4   329.5813
#> 3 2026     K   363.0430
#> 4 2026     1   377.8526
#> 5 2026     2   398.9576
#> 6 2026     3   414.8768
```

This example holds PK3 enrollment at the sector’s base-year count. To
project both sectors, split the history first so each sector uses its
own ratios and base enrollment. Then add up the grades to get each
sector’s total by year:

``` r

by_sector <- split(sector_history, sector_history$sector)
sector_projections <- lapply(by_sector, project_sector)
sapply(sector_projections, function(projection) {
  tapply(projection$enrollment, projection$year, sum)
})
#>       Charter Traditional Public
#> 2026 2156.413           6046.439
#> 2027 2158.849           5929.157
```

## What a projection can and can’t tell you

A projection shows what would happen if both of the following two things
were true:

- students keep moving from grade to grade at the rates you estimated
- the entry grade enrolls the numbers you supplied

Enrollment will turn out differently if one or both of those assumptions
are not true. The further ahead you project, the more likely that one of
those assumptions will be wrong.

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

Ratios are less reliable for small groups. In a grade of 20, two
students moving away changes that year’s ratio by 0.1. Expect
projections for a small school to change more than projections for a
district each time you add a year of data.

To use different ratios in different years, see [Changing ratios and
opening
grades](https://localopen.github.io/enrollcast/dev/articles/swing-schedules.html#changing-ratios-and-opening-grades)
in the *Swing schedules* vignette
([`vignette("swing-schedules")`](https://localopen.github.io/enrollcast/dev/articles/swing-schedules.md)).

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
