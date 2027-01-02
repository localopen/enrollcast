# swing_schedule rejects an over-long swing+recovery

    Code
      swing_schedule(fixture_ratios(), horizon = 2, swing_years = 2, recovery = 350,
      entry = c(130, 140))
    Condition
      Error in `swing_schedule()`:
      ! Swing years and recovery years together must not exceed `horizon`.
      x `swing_years` is 2 and `recovery` has length 1, a total of 3 years, but `horizon` is 2.

---

    Code
      swing_schedule(fixture_ratios(), horizon = 1, swing_years = 1, recovery = c(350,
        360))
    Condition
      Error in `swing_schedule()`:
      ! Swing years and recovery years together must not exceed `horizon`.
      x `swing_years` is 1 and `recovery` has length 2, a total of 3 years, but `horizon` is 1.

---

    Code
      swing_schedule(fixture_ratios(), horizon = 1, swing_years = 0, recovery = c(350,
        360))
    Condition
      Error in `swing_schedule()`:
      ! Swing years and recovery years together must not exceed `horizon`.
      x `swing_years` is 0 and `recovery` has length 2, a total of 2 years, but `horizon` is 1.

---

    Code
      swing_schedule(fixture_ratios(), horizon = 1, swing_years = 2, recovery = numeric())
    Condition
      Error in `swing_schedule()`:
      ! Swing years and recovery years together must not exceed `horizon`.
      x `swing_years` is 2 and `recovery` has length 0, a total of 2 years, but `horizon` is 1.

---

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = 5e+09, recovery = 350,
      entry = c(130, 140, 150))
    Condition
      Error in `swing_schedule()`:
      ! Swing years and recovery years together must not exceed `horizon`.
      x `swing_years` is 5e+09 and `recovery` has length 1, a total of 5000000001 years, but `horizon` is 3.

---

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = .Machine$
      integer.max, recovery = 350, entry = c(130, 140, 150))
    Condition
      Error in `swing_schedule()`:
      ! Swing years and recovery years together must not exceed `horizon`.
      x `swing_years` is 2147483647 and `recovery` has length 1, a total of 2147483648 years, but `horizon` is 3.

# entry is required even without post-recovery years

    Code
      swing_schedule(fixture_ratios(), horizon = 2, swing_years = 1, recovery = 350)
    Condition
      Error in `swing_schedule()`:
      ! `entry` is required for all 2 projected years.

# entry length includes swing and recovery years

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = 1, recovery = 350,
      entry = 130)
    Condition
      Error in `swing_schedule()`:
      ! `entry` length must equal `horizon`.
      x `entry` has length 1 but `horizon` is 3.

# swing_years must be a non-negative integer

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = -1, recovery = 350,
      entry = rep(130, 3))
    Condition
      Error in `swing_schedule()`:
      ! `swing_years` must be a non-negative integer.

# recovery must be a vector of target totals

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = 1, recovery = "oops",
      entry = rep(130, 3))
    Condition
      Error in `swing_schedule()`:
      ! `recovery` must be a numeric vector of annual target totals.

# recovery totals must be finite non-missing and non-negative

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = 0, recovery = c(350,
        Inf), entry = rep(130, 3))
    Condition
      Error in `swing_schedule()`:
      ! `recovery` totals must be finite, non-missing, and non-negative.

# multiplier-like recovery values warn and keep the schedule

    Code
      swing_schedule(fixture_ratios(), horizon = 3, swing_years = 1, recovery = c(
        1.05, 1.05), entry = rep(90, 3))[[3]]$total
    Condition
      Warning:
      `recovery` may contain multipliers instead of yearly school totals.
      ! Every value is below 5: 1.05 and 1.05.
      i To convert year-over-year multipliers to totals, use `sum(base) * cumprod(multipliers)`, where `base` is the enrollment you pass to `project_enrollment()`. If `base` is a data frame, use `sum(base$enrollment)` instead of `sum(base)`. `vignette("swing-schedules")` has an example.
      i If these are the totals you expect, ignore this warning.
    Output
      [1] 1.05

---

    Code
      swing_schedule(fixture_ratios(), horizon = 12, swing_years = 0, recovery = 1 +
        (1:12) / 100, entry = rep(90, 12))[[12]]$total
    Condition
      Warning:
      `recovery` may contain multipliers instead of yearly school totals.
      ! Every value is below 5: 1.01, 1.02, 1.03, ..., 1.11, and 1.12.
      i To convert year-over-year multipliers to totals, use `sum(base) * cumprod(multipliers)`, where `base` is the enrollment you pass to `project_enrollment()`. If `base` is a data frame, use `sum(base$enrollment)` instead of `sum(base)`. `vignette("swing-schedules")` has an example.
      i If these are the totals you expect, ignore this warning.
    Output
      [1] 1.12

# per-year ratios require one valid table or matrix per year

    Code
      swing_schedule(list(fixture_ratios()), horizon = 2, swing_years = 0, recovery = 350,
      entry = c(130, 140))
    Condition
      Error in `swing_schedule()`:
      ! `ratios` must be a ratios table, a projection matrix, or a list of `horizon` tables or matrices.

# per-year matrices must share grade names and order

    Code
      swing_schedule(list(m, reordered), horizon = 2, swing_years = 0, recovery = 350,
      entry = c(130, 140))
    Condition
      Error in `swing_schedule()`:
      ! All `ratios` matrices must share the same grade dimnames in the same order.
      i Step 1 grades: "K", "1", and "2".
      x Differing step: 2.

---

    Code
      swing_schedule(reordered, horizon = 2, swing_years = 0, recovery = 350, entry = c(
        130, 140), grade_order = c("K", "1", "2"))
    Condition
      Error in `swing_schedule()`:
      ! Projection matrix grade names must match `grade_order` in order.
      i Matrix grades: "2", "1", and "K".
      x `grade_order`: "K", "1", and "2".

---

    Code
      swing_schedule(list(m, reordered), horizon = 2, swing_years = 0, recovery = 350,
      entry = c(130, 140), grade_order = c("PK", "K"))
    Condition
      Error in `swing_schedule()`:
      ! Projection matrix grade names must match `grade_order` in order.
      i Matrix grades: "K", "1", and "2".
      x `grade_order`: "PK" and "K".

---

    Code
      swing_schedule(m, horizon = 2, swing_years = 0, recovery = 350, entry = c(130,
        140), grade_order = character())
    Condition
      Error in `swing_schedule()`:
      ! Projection matrix grade names must match `grade_order` in order.
      i Matrix grades: "K", "1", and "2".
      x `grade_order` has no grades.

---

    Code
      swing_schedule(matrix(1:6, nrow = 2), horizon = 2, swing_years = 0, recovery = 350,
      entry = c(130, 140))
    Condition
      Error in `swing_schedule()`:
      ! Each `ratios` matrix must be square.
      x This matrix is 2x3.

---

    Code
      swing_schedule(unname(m), horizon = 2, swing_years = 0, recovery = 350, entry = c(
        130, 140))
    Condition
      Error in `swing_schedule()`:
      ! Each `ratios` matrix must have present, unique, identical row and column names in the same order.
      x This matrix is missing row or column names.

---

    Code
      swing_schedule(m, horizon = 2, swing_years = 0, recovery = 350, entry = c(130,
        140))
    Condition
      Error in `swing_schedule()`:
      ! Each `ratios` matrix must contain non-negative numeric values or NA/NaN, without infinite values.

