# Numerical resolution and three-trim sensitivity

## Can the integration resolve the gap at 52 m/s?

The largest difference between the two angle-of-attack responses is **0.000222°** at the reported precision. Each response is measured relative to its own level-flight trim. Both cases use body-aligned thrust and a −0.5° elevator pulse from 2.0 to 2.5 s. Integration is split at the command changes and both models are evaluated on the same 0.005 s grid through 150 s.

| Relative tolerance | Absolute tolerance | Maximum step [s] | Maximum absolute response gap [deg] | Maximum pointwise change in the gap from the preceding level [deg] |
|---:|---:|---:|---:|---:|
| 1e−8 | 1e−10 | 0.2000 | 0.000221769333 | — |
| 1e−9 | 1e−11 | 0.1000 | 0.000221769340 | 6.03e−10 |
| 1e−10 | 1e−12 | 0.0500 | 0.000221769341 | 3.64e−10 |
| 1e−11 | 1e−13 | 0.0250 | 0.000221769341 | 2.71e−11 |
| 1e−12 | 1e−14 | 0.0125 | 0.000221769341 | 3.53e−12 |

The maximum occurs at 2.510 s at every level, so the 20 s and 150 s windows give the same result. At the final refinement the individual curves change by less than 1e−11 deg. A separate DOP853 calculation with relative tolerance 1e−12, absolute tolerance 1e−14 and maximum step 0.025 s changed the pointwise gap by at most 3.32e−13 deg against the finest RK45 run. This resolves the stated difference within the fixed-polar model. [Full refinement values](../results/verification_preview/ode_refinement.csv) · [Paired waveforms through 20 s](../results/verification_preview/nominal_waveforms_20s.csv)

## Three trims and sensitivity to the tail term

At each speed and tail setting the two lift models are trimmed separately before applying the same relative pulse. The effective section angles in the CFD-lift cases are 2.29° at 52 m/s, 3.51° at 42 m/s and 7.39° at 29 m/s. The last case samples well beyond the section fit interval of ±4°. Its maximum aircraft angle over all tail settings is 11.79°, within the geometric lookup limit of 12°. The same section coefficients at **Re = 6 million and Mach = 0.15** are used at every speed. This is a fixed-polar sensitivity study.

The short-period damping ratio is computed as `−Re(λ)/abs(λ)` from the faster oscillatory pair of the four-state body-axis Jacobian at trim. Halving the finite-difference perturbations changed the damping ratio by at most 3.35e−11 in the independent check.

**Nominal tail pitch-rate scale, kq = 1**

| Speed [m/s] | Lift model | Trim α [deg] | Peak absolute Δα [deg] | Peak absolute q [deg/s] | Short-period damping ratio |
|---:|---|---:|---:|---:|---:|
| 52 | Linear | 3.56034 | 0.346328 | 1.63997 | 0.48287 |
| 52 | CFD | 3.55718 | 0.346550 | 1.63969 | 0.48252 |
| 42 | Linear | 5.44850 | 0.327281 | 1.31968 | 0.48217 |
| 42 | CFD | 5.44903 | 0.327483 | 1.31946 | 0.48183 |
| 29 | Linear | 11.32684 | 0.259005 | 0.88136 | 0.47300 |
| 29 | CFD | 11.41990 | 0.261036 | 0.87942 | 0.46820 |

**Tail pitch-rate scale from 0 to 1.5**

| Speed [m/s] | Lift model | Peak absolute Δα [deg] | Peak absolute q [deg/s] | Short-period damping ratio |
|---:|---|---:|---:|---:|
| 52 | Linear | 0.514 → 0.297 | 2.409 → 1.408 | 0.285 → 0.569 |
| 52 | CFD | 0.514 → 0.297 | 2.409 → 1.408 | 0.284 → 0.568 |
| 42 | Linear | 0.476 → 0.282 | 1.935 → 1.134 | 0.285 → 0.568 |
| 42 | CFD | 0.477 → 0.282 | 1.934 → 1.133 | 0.285 → 0.567 |
| 29 | Linear | 0.364 → 0.226 | 1.268 → 0.761 | 0.281 → 0.556 |
| 29 | CFD | 0.366 → 0.227 | 1.264 → 0.760 | 0.275 → 0.553 |

Increasing the quasi-steady tail pitch-rate term increases short-period damping and reduces both peaks in all six speed and lift-model combinations. The term vanishes at trim because q = 0. The effects on these metrics are larger than the lift-law effects across all three trims. The full table includes kq = 0, 0.5, 1 and 1.5. [All 24 cases](../results/verification_preview/trim_and_tail.csv)

## Fluent evidence at 0° and 10°

The available workspace and archive contain the original force summaries. The Fluent executable, case files and iteration histories were unavailable for a rerun. The comparison below keeps the force-stability status attached to each CFD value and uses the mean of the three Ladson grit series at the same incidence. [Full comparison and source status](../results/verification_preview/fluent_evidence.csv) · [CFD campaign provenance](../data/PROVENIENZA.md)

| α [deg] | Source | c_l | c_d | CFD iterations and status |
|---:|---|---:|---:|---|
| 0 | 225 × 65 | −0.00000347 | 0.007857 | 400, force-stable in the original summary |
| 0 | 449 × 129 | −0.00000511 | 0.008059 | 400, force-stable in the original summary |
| 0 | 897 × 257 | −0.00000015 | 0.008159 | 800, did not meet force stability |
| 0 | Ladson mean | −0.008823 | 0.008077 | Wind tunnel |
| 10 | 225 × 65 | 1.07016 | 0.014166 | 500, force-stable in the original summary |
| 10 | 449 × 129 | 1.07691 | 0.012891 | 400, force-stable in the original summary |
| 10 | 897 × 257 | — | — | Case unavailable |
| 10 | Ladson mean | 1.06283 | 0.011689 | Wind tunnel |

The fine grid at 0° reports the mean over the last 200 iterations, with standard deviations of 4.33e−4 for c_l and 9.21e−6 for c_d. At 10°, the medium grid reduces the drag residual against Ladson from +0.002477 to +0.001202. The lift residual rises from +0.00733 to +0.01408. Claims about iterative or grid convergence require the original monitors and the missing high-incidence fine-grid case.

When the Fluent archive is available, use 0° and 10° on the same three grids, preserve the original conditions and force references, and export c_l and c_d at every iteration for all six runs. Plot separate histories for both coefficients with a Ladson reference band and mark the averaging windows. Record the stopping rule and the final two window means and spreads before assessing differences across grids.

## Reproduction status

`runVerificationStudy` writes all tables and the full 150 s paired history to `results/verification/` in MATLAB. The tables here were generated independently with SciPy 1.18.1 because the local MATLAB R2026b executable stopped at startup with a filesystem error. The MATLAB source passed a syntax parse and still needs an end-to-end execution.
