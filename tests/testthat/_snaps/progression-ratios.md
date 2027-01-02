# data must be a data frame or subclass

    Code
      progression_ratios(as.list(fx))
    Condition
      Error in `progression_ratios()`:
      ! `data` must be a data frame.
      x You supplied a list.

# geometric warns and returns 0 when a transition ratio is 0

    Code
      progression_ratios(fx, method = "geometric")
    Condition
      Warning:
      A ratio of 0 makes the geometric mean 0 for 1 grade pair.
      ! Affected grade pair: "K -> 1".
      i If you didn't expect 0, check `data` or try `method = "mean"` or `method = "median"`.
    Output
        grade_from grade_to ratio
      1          K        1     0

# geometric names all affected grades in one warning

    Code
      invisible(progression_ratios(history, method = "geometric"))
    Condition
      Warning:
      A ratio of 0 makes the geometric mean 0 for 12 grade pairs.
      ! Affected grade pairs: "K -> 1", "1 -> 2", "2 -> 3", "3 -> 4", "4 -> 5", "5 -> 6", "6 -> 7", "7 -> 8", "8 -> 9", "9 -> 10", "10 -> 11", and "11 -> 12".
      i If you didn't expect 0, check `data` or try `method = "mean"` or `method = "median"`.

# column selectors are distinct non-missing character scalars

    Code
      progression_ratios(fx, year = "year", grade = "year")
    Condition
      Error in `progression_ratios()`:
      ! `year`, `grade`, and `enrollment` must each be a single string naming a different column of `data`.

# non-numeric enrollment is rejected

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The enrollment column of `data` must be numeric.
      x enrollment is <character>.

# missing columns are reported

    Code
      progression_ratios(data.frame(a = 1))
    Condition
      Error in `progression_ratios()`:
      ! `data` is missing required columns: year, grade, and enrollment.

# non-consecutive years yield no transitions

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! Cannot compute progression ratios without consecutive years.
      x `data` has no adjacent year pair.
      i Years present: 2021 and 2023.

# partial year gaps warn and use only adjacent transitions

    Code
      invisible(progression_ratios(history))
    Condition
      Warning:
      Historical years are not consecutive.
      i Only adjacent-year transitions will be used.
      ! Gap between observed years: "2021 -> 2023".

# multiple year gaps are reported in one warning

    Code
      invisible(progression_ratios(history))
    Condition
      Warning:
      Historical years are not consecutive.
      i Only adjacent-year transitions will be used.
      ! Gaps between observed years: "2020 -> 2022" and "2023 -> 2025".

# duplicate grade-year rows are rejected

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! `data` must have one row per grade per year.
      x Found duplicate (grade, year) row.
      i Aggregate or de-duplicate before calling `progression_ratios()`.

# negative enrollment is rejected

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The enrollment column of `data` must be non-negative.
      x Found 1 negative value.

# non-finite historical enrollment is rejected but NA is allowed

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The enrollment column of `data` must contain finite values or NA.
      x Found 1 non-finite value.

# fewer than two grades is rejected

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! `data` must contain at least 2 grades to compute progression ratios.
      x The grade column has 1 grade.

# all-missing grades are rejected as missing

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The grade column of `data` must not contain missing values.
      x Found 9 missing values.

# non-numeric year is rejected

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The year column of `data` must be coercible to finite integers.
      x Found 1 invalid value.

# years must coerce to finite integers

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The year column of `data` must be coercible to finite integers.
      x Found 1 invalid value.

# weights are accepted only by the weighted method

    Code
      progression_ratios(enrollcast_fixture(), method = "mean", weights = 1:2)
    Condition
      Error in `progression_ratios()`:
      ! `weights` may only be supplied for `method = "weighted"`.

# weighted method validates weight values

    Code
      progression_ratios(enrollcast_fixture(), method = "weighted", weights = c(1, -1))
    Condition
      Error in `progression_ratios()`:
      ! `weights` must be numeric, finite, non-missing, and non-negative.

# weighted method requires a positive weight sum

    Code
      progression_ratios(enrollcast_fixture(), method = "weighted", weights = c(0, 0))
    Condition
      Error in `progression_ratios()`:
      ! `weights` must have a positive sum.

# last method skips a missing most-recent transition

    Code
      progression_ratios(fx, method = "last")
    Condition
      Warning:
      The latest ratio (2022 -> 2023) is missing or NaN for 1 grade pair, so `method = "last"` used an older ratio.
      ! Used 2021 -> 2022 for "K -> 1".
      i If you don't want to use an older ratio, set `n_years = 1` to get NA instead, or replace the ratio before projecting.
    Output
        grade_from grade_to     ratio
      1          K        1 0.9500000
      2          1        2 0.9578947

# last falls back past NaN but not past Inf

    Code
      progression_ratios(fx, method = "last")
    Condition
      Warning:
      1 progression ratio is infinite or NaN.
      ! A feeder grade had zero enrollment in at least one transition.
      Warning:
      The latest ratio (2022 -> 2023) is missing or NaN for 1 grade pair, so `method = "last"` used an older ratio.
      ! Used 2021 -> 2022 for "K -> 1".
      i If you don't want to use an older ratio, set `n_years = 1` to get NA instead, or replace the ratio before projecting.
    Output
        grade_from grade_to     ratio
      1          K        1 0.9500000
      2          1        2 0.9578947

# last treats the newest adjacent pair of years as the latest

    Code
      progression_ratios(history, method = "last")
    Condition
      Warning:
      Historical years are not consecutive.
      i Only adjacent-year transitions will be used.
      ! Gaps between observed years: "2019 -> 2021" and "2022 -> 2024".
      Warning:
      The latest ratio (2021 -> 2022) is missing or NaN for 1 grade pair, so `method = "last"` used an older ratio.
      ! Used 2018 -> 2019 for "1 -> 2".
      i If you don't want to use an older ratio, set `n_years = 1` to get NA instead, or replace the ratio before projecting.
    Output
        grade_from grade_to ratio
      1          1        2   0.8

# last names all affected grades in one warning

    Code
      invisible(progression_ratios(history, method = "last"))
    Condition
      Warning:
      The latest ratio (2022 -> 2023) is missing or NaN for 12 grade pairs, so `method = "last"` used older ratios.
      ! Used 2021 -> 2022 for "2 -> 3", "3 -> 4", "4 -> 5", "5 -> 6", "6 -> 7", "7 -> 8", "8 -> 9", "9 -> 10", "10 -> 11", and "11 -> 12".
      ! Used 2020 -> 2021 for "K -> 1" and "1 -> 2".
      i If you don't want to use an older ratio, set `n_years = 1` to get NA instead, or replace the ratio before projecting.

# n_years must be a positive integer

    Code
      progression_ratios(enrollcast_fixture(), n_years = 0)
    Condition
      Error in `progression_ratios()`:
      ! `n_years` must be a single positive integer.
      x You supplied a number.

# zero feeder enrollment warns about non-finite ratios

    Code
      progression_ratios(fx)
    Condition
      Warning:
      1 progression ratio is infinite or NaN.
      ! A feeder grade had zero enrollment in at least one transition.
    Output
        grade_from grade_to     ratio
      1          K        1       Inf
      2          1        2 0.9678363

# progression_ratios errors on an unmatched (NA) grade

    Code
      progression_ratios(fx)
    Condition
      Error in `progression_ratios()`:
      ! The grade column of `data` must not contain missing values.
      x Found 1 missing value.

