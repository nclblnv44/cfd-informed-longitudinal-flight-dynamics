# CFD-Informed Longitudinal Flight Dynamics

This study follows a two-dimensional NACA 0012 polar from **Ansys Fluent** through an experimental benchmark and a **MATLAB** longitudinal flight model. It measures how the wing lift law and the section drag data affect level-flight trim, local modes, and elevator response of a conceptual aircraft.

![Elevator pulse response and drag sensitivity at 29 and 52 m/s](results/academic_preview/elevator_and_drag.png)

## What the study found

| Comparison | Result |
|---|---|
| Fluent vs. the mean of three Ladson grit series | Across eight common section angles, RMSE is **0.01214** for lift coefficient and **0.001204** for drag coefficient. The largest drag residual is **+0.002866** at 12°. |
| CFD-interpolated lift vs. a local linear lift law | The change in trim angle is **+0.0931° at 29 m/s** and **−0.00316° at 52 m/s**. The largest separation between the corresponding angle-of-attack perturbations is **0.00227°** and **0.000222°**, respectively. |
| Ladson section drag vs. Fluent section drag | Substituting each of the three measured drag curves lowers trim thrust by **15.4–18.1 N at 29 m/s**. At 52 m/s the shifts range from **−10.2 to +1.31 N**. |

The figures and values above come from an independent numerical cross-check with SciPy. The MATLAB entry point and regression suite are included. The local MATLAB installation stopped at startup, so end-to-end execution of the updated MATLAB pipeline remains unverified. [Cross-check figures and tables](results/academic_preview/README.md) · [Technical report](docs/ACADEMIC_STUDY.md)

## Reproduce in MATLAB

From the project root in MATLAB R2026a or newer:

```matlab
runAcademicStudy
```

The run reads the bundled CFD and experimental data and writes six CSV tables and three PNG figures to `results/academic/`. Supply an output directory with `runAcademicStudy(outputDir)`. MATLAB base suffices and the run works offline. `runProject` additionally rebuilds the historical analyses before running the new study.

```shell
matlab -batch "setupProject; assertSuccess(runtests('tests')); runProject"
```

The regression tests cover data integrity, the experimental overlap rule, nominal trim, agreement between the coordinate formulations, pulse continuity, numerical refinement, and cases at the limits of the polar.

Run `runVerificationStudy` for the targeted verification. It writes the five-level ODE refinement, nominal waveforms on a common time grid, tail sensitivity at 52, 42 and 29 m/s, and a table of the available Fluent evidence. The independent RK45 check resolves the nominal gap of **0.000222°** at the reported precision. [Focused verification report](docs/VERIFICATION_STUDY.md)

## Method and scope

- **CFD benchmark.** Uses nine force-converged section samples from the 449 × 129 mesh at `Re = 6 million` and `Mach = 0.15`. The point at −4° has partial experimental coverage. The fine-mesh sample did not meet the force stability criterion within the run budget. [Data provenance](data/PROVENIENZA.md) · [CFD campaign report](docs/cfd/REPORT_CFD.md)
- **Longitudinal model.** Applies a finite-wing correction and induced drag, a linear tail with a quasi-steady pitch-rate term, and body-aligned thrust. The speed sweep covers 26–65 m/s with a fixed section polar. The modal analysis is local to each trim and the experimental evidence applies to section lift and drag. [Model formulation and limits](docs/ACADEMIC_STUDY.md)
- **Historical analyses.** Include pitch-rate and inertia sensitivity, wing-efficiency scenarios, and agreement between the original flight-path coordinates and the body-axis formulation under matched thrust. [Original project report](docs/REPORT_PROGETTO.md) · [Body-axis verification](results/longitudinal_body_axis_summary.txt)

## Contribution and reuse

Nicola Blinov ran the Fluent campaign, specified the physical model, and wrote part of the MATLAB code. MATLAB implementation and documentation were developed with Codex assistance. No license is granted for the repository’s code. The bundled Ladson force data are attributed separately. [Data provenance](data/PROVENIENZA.md)
