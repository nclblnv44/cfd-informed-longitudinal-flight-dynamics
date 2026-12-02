# From a NACA 0012 polar to longitudinal aircraft response

**Nicola Blinov · Computational aerodynamics and flight mechanics study**

## Research question

How much does the choice of section aerodynamics change the predicted trim and transient response of a conceptual aircraft? The study varies the wing lift law and the section drag input independently. It combines a benchmark against wind-tunnel force measurements with a controlled comparison in the aircraft model.

## Section benchmark

The CFD dataset is a steady, fully turbulent SST RANS polar at `Re = 6 × 10^6` and `Mach = 0.15`. The benchmark uses the 449 × 129 grid and the 80, 120, and 180 grit forced-transition series from Ladson. Each series is linearly interpolated in angle of attack. The aggregate statistics give equal weight to all three series and to each of the eight common CFD angles from −2° through 12°. The −4° CFD point is retained in the pointwise output and omitted from aggregate statistics because the 180 grit series starts at −3.99°. Residuals are CFD minus experiment. The grit range quantifies variation across the three experimental configurations. [CFD report](cfd/REPORT_CFD.md) · [Ladson data and provenance](../data/PROVENIENZA.md) · [NASA TM-4074](https://ntrs.nasa.gov/citations/19880019495)

| Section coefficient | Mean signed error | RMSE | Maximum absolute error |
|---|---:|---:|---:|
| Lift, `c_l` | +0.011526 | 0.012143 | 0.015029 at 6° |
| Drag, `c_d` | +0.000818 | 0.001204 | 0.002866 at 12° |

![Section lift and drag with pointwise residuals](../results/academic_preview/ladson_benchmark.png)

## Model and experiment

The rigid-body state is `[u, w, q, θ, x, h]`, with body `x` forward, body `z` down and altitude `h` positive upward. The angle of attack is `atan2(w,u)`. The level-flight solver sets the elevator for zero pitching moment and solves `L + D tan(α) = mg`. Horizontal force balance gives `T = D / cos(α)`.

```text
X = −D cos(α) + L sin(α) + T      Z = −D sin(α) − L cos(α)
u̇ = −q w + X/m − g sin(θ)        ẇ = q u + Z/m + g cos(θ)
q̇ = M/Iyy                        θ̇ = q
ẋ = u cos(θ) + w sin(θ)          ḣ = u sin(θ) − w cos(θ)
```

- **Wing lift comparison.** Fit a section slope from −4° to +4° and apply the finite-wing slope correction for the linear baseline. For the interpolated model, invert `α = α_eff + C_L/(π e AR)` using the mapped CFD points. Both cases use section `c_d` and `c_m` at geometric angle and add `C_L²/(π e AR)` for induced drag. This isolates the wing lift law.
- **Profile drag comparison.** Keep the interpolated CFD lift, section moment and induced-drag formula. Replace section `c_d` with one Ladson series at a time, resampled to the eight common CFD angles. Each scenario is trimmed separately. These substitutions probe sensitivity to measured drag curves under different trip conditions.
- **Flight cases.** Sweep 26–65 m/s at 1 m/s increments. Linearize `[u,w,q,θ]` at fixed trim thrust and elevator. Run a −0.5° relative elevator pulse from 2 to 2.5 s at 29, 34, 42, 52 and 65 m/s, and integrate each selected case to 150 s. Compare trajectories on a common 0.01 s grid relative to their own trims. The drag substitutions use 29 and 52 m/s.

## Results

Both lift laws bracket a level-flight trim from 29 to 65 m/s on the selected grid. At 26–28 m/s, force balance has no bracket inside the polar. The CFD-lift pulse at 29 m/s reached **11.68°**, about **0.32°** below the upper end of the polar. These are limits of the modeled conditions.

| Difference | 29 m/s | 52 m/s |
|---|---:|---:|
| Trim angle, CFD lift minus linear | +0.0931° | −0.00316° |
| Trim elevator, CFD lift minus linear | −0.1378° | +0.00427° |
| Trim thrust, CFD lift minus linear | +1.145 N | −0.0189 N |
| Maximum separation of angle perturbations | 0.00227° | 0.000222° |
| Trim thrust shift across the Ladson drag cases | −18.09 to −15.35 N | −10.24 to +1.31 N |

The lift law changes the lower-speed trim more than the nominal trim. The section drag choice has a larger effect on required thrust than the lift law at these two speeds. The sign of the drag effect at 52 m/s depends on which grit series is used. At 52 m/s the CFD-lift phugoid has a period of **26.5 s** and an amplitude e-folding time of **141 s**. The 150 s trace captures several cycles and the remaining oscillation. Every computed trim in the sweep and drag comparisons has a negative maximum real eigenvalue in the local dynamic subsystem. [Pointwise pulse comparisons](../results/academic_preview/pulse_comparisons.csv)

![Trim and local modes across the speed sweep](../results/academic_preview/trim_and_modes.png)

## Verification and limits

The MATLAB runner checks force and moment residuals and preserves the 52 m/s body-axis trim as a regression reference. It reports separately when the solver has no trim bracket, when a centered difference touches a polar knot or boundary, or when an integrator stage requests coefficients outside the polar. The solver rejects extrapolation. For numerical refinement at 29 and 52 m/s, integration tolerances are reduced by ten, the maximum time step decreases from 0.10 to 0.05 s, and the linearization perturbations are halved.

The published preview is an independent SciPy 1.18.1 calculation from the bundled data with the same case definitions. It reproduced both historical body-axis trims at 52 m/s to within 0.000001 in the reported units. Across the ten refinement checks, the largest changes were 1.15 × 10⁻⁹ deg for angle of attack, 2.70 × 10⁻⁹ deg/s for pitch rate, and 2.46 × 10⁻¹⁰ s⁻¹ for the paired eigenvalues. The local MATLAB R2026b executable failed during startup, including from a fresh copy. The updated MATLAB runner and test suite still require execution in a working MATLAB session. [Refinement checks](../results/academic_preview/numerical_refinement.csv)

A follow-up uses five ODE refinement levels at 52 m/s and compares both models at three trims while varying the pitch-rate tail term. It also documents what is available from the Fluent campaigns at 0° and 10°. [Focused verification](VERIFICATION_STUDY.md)

The CFD source covers −4° to 12° and provides a single Reynolds and Mach condition. At the assumed flight density and mean chord, the speed sweep spans estimated `Re ≈ 3.02–7.55 million` and `Mach ≈ 0.075–0.187`. The study applies the fixed polar throughout this interval as a model sensitivity test. The pitch inertia and tail damping are estimates, and the model omits fuselage and tail drag, stall, unsteady aerodynamics, and lateral dynamics. Experimental comparison covers section lift and drag. Aircraft trim and modes remain predictions of the conceptual model.

## Academic CV entry

**CFD-informed longitudinal flight dynamics** · Ran a Fluent RANS campaign for NACA 0012 and developed a MATLAB longitudinal flight dynamics study. Benchmarked section forces against NASA Ladson wind-tunnel data and quantified the effects of lift and drag modeling on trim, local modes, and elevator response across a speed sweep.
