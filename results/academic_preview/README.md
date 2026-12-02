# Independent numerical cross-check

The figures and tables in this directory were computed from the bundled CFD and Ladson data with Python 3.12.10, NumPy 2.5.5, SciPy 1.18.1 and Matplotlib 3.11.2. The calculation used bracketed trim roots, centered finite differences, and segmented SciPy RK45 integration. It followed the case definitions in the [technical report](../../docs/ACADEMIC_STUDY.md).

| Figure | Supporting data |
|---|---|
| [Section force benchmark](ladson_benchmark.png) | [Benchmark metrics](ladson_metrics.csv) |
| [Trim and local modes](trim_and_modes.png) | [Flight sweep](flight_sweep.csv) |
| [Elevator pulse and drag sensitivity](elevator_and_drag.png) | [Pulse comparisons](pulse_comparisons.csv) and [numerical refinement](numerical_refinement.csv) |

The MATLAB implementation writes fresh results to `results/academic/` with `runAcademicStudy`. The figures here document the independent cross-check. The local MATLAB startup error prevented end-to-end execution of the updated runner.
