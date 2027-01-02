# enrollcast: Project School Enrollment with Grade Progression Ratios

Projects school enrollment using the grade progression ratio method
(also called cohort survival) described in Webster (1970)
[doi:10.1080/00220973.1970.11011238](https://doi.org/10.1080/00220973.1970.11011238)
. Estimates ratios from historical enrollment and uses them to project a
school, district, or other group of schools for any number of years.
Also models enrollment when a school moves to temporary space and then
recovers.

## Details

To project enrollment:

1.  Estimate grade progression ratios from past enrollment with
    [`progression_ratios()`](https://localopen.github.io/enrollcast/dev/reference/progression_ratios.md).

2.  If you want to check the ratios, view them as a matrix with
    [`progression_matrix()`](https://localopen.github.io/enrollcast/dev/reference/progression_matrix.md).

3.  Project enrollment from a base year with
    [`project_enrollment()`](https://localopen.github.io/enrollcast/dev/reference/project_enrollment.md).

If a school is moving to temporary space, use
[`swing_schedule()`](https://localopen.github.io/enrollcast/dev/reference/swing_schedule.md)
to model enrollment during the move and afterwards. See
[`vignette("swing-schedules")`](https://localopen.github.io/enrollcast/dev/articles/swing-schedules.md)
for examples.

See
[`vignette("enrollcast")`](https://localopen.github.io/enrollcast/dev/articles/enrollcast.md)
for examples and for what a projection can and can't tell you.

## See also

Useful links:

- <https://localopen.github.io/enrollcast/>

- <https://github.com/localopen/enrollcast>

- Report bugs at <https://github.com/localopen/enrollcast/issues>

## Author

**Maintainer**: Rory Lawless <rory@rorylawless.com>
([ORCID](https://orcid.org/0009-0003-7688-309X)) \[copyright holder\]

Authors:

- Rory Lawless <rory@rorylawless.com>
  ([ORCID](https://orcid.org/0009-0003-7688-309X)) \[copyright holder\]
