# Provenienza dei dati

`cfd_results.csv` è l'output della campagna Fluent svolta per questo progetto. SHA-256 del CSV sorgente verificato il 1 ottobre 2026:

```text
4F11AC5379683E1F67B1A118AEE08ABAE75AD6BD6D1412EF40DD9A0021D90472
```

Il CSV contiene più mesh; `scripts/importPolar.m` seleziona le nove righe della mesh **449×129** tra **-4° e 12°**. Gli altri campioni non costituiscono tutti una polare completa.

`reference/conditions.json` registra le condizioni della CFD, tra cui densità circa **2.1274 kg/m³**. Il modello dinamico MATLAB usa **1.225 kg/m³**. `reference/linear_model.json` conserva i fit della fase CFD. Il simulatore rigenera il fit della portanza dal CSV. `reference/validation_metrics.json` e le figure del report CFD conservano il confronto storico a nove angoli.

Il file [CLCD_Ladson_expdata.dat](reference/CLCD_Ladson_expdata.dat) conserva esattamente i byte della tabella NASA TMR delle tre serie Ladson con transizione forzata, a Re = 6 milioni e Mach = 0.15. [Caso NASA TMR](https://tmbwg.github.io/turbmodels/naca0012_val.html) · [File al commit di origine](https://raw.githubusercontent.com/TMBWG/turbmodels/ce4e1c4d2259ff20359fd40c517772701e2eace9/NACA0012_validation/CLCD_Ladson_expdata.dat) · [Ladson, NASA TM-4074](https://ntrs.nasa.gov/citations/19880019495)

```text
78cd2f6aa4968e80f44cbf6c96f699bd9c6e45681d958ec528a10cf72ed23357
```

`runAcademicStudy` rigenera il confronto puntuale con interpolazione lineare. Le metriche correnti usano gli otto angoli da −2° a 12° comuni alle tre serie. La serie 180 grit inizia a −3,99°.

Mesh, casi, soluzioni Fluent e storie iterative restano nell'archivio della campagna originale, fuori da questo repository. `runProject` riproduce l'analisi MATLAB dal CSV, non riesegue la campagna Fluent. I file `data/*.mat` e `results/*.mat` sono derivati rigenerabili.
