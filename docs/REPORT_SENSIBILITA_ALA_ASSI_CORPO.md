# Sensibilita dell'ala finita e ponte longitudinale in assi corpo

**Data:** 4 ottobre 2026. **Ambiente verificato:** MATLAB R2026a, base MATLAB senza Simulink o toolbox aggiuntivi.

## Obiettivo

Questa estensione svolge il passo successivo indicato dal progetto:

1. misura quanto il confronto fra portanza lineare e CFD dipende dall'efficienza di ala finita e dai nove campioni CFD disponibili;
2. introduce una formulazione longitudinale in assi corpo che potra essere estesa alle equazioni 6-DOF quando saranno disponibili modelli latero-direzionali.

Non sono state eseguite nuove simulazioni Fluent. Il modello resta longitudinale e non costituisce ancora un 6-DOF.

## Sensibilita all'efficienza di ala finita

Sono stati usati cinque scenari `e = 0.60, 0.70, 0.80, 0.90, 1.00`. Per ogni valore vengono ricalcolati la pendenza lineare di ala finita, la correzione implicita CFD, i due trim, l'impulso di elevatore e i modi locali. I valori di `e` sono scenari scelti, non una distribuzione d'incertezza identificata.

| e | Alpha trim lineare [deg] | Alpha trim CFD [deg] | Max differenza fra le risposte di alpha [deg] | Max abs(Delta alpha) lineare [deg] | Max abs(Delta alpha) CFD [deg] |
|---:|---:|---:|---:|---:|---:|
| 0.60 | 3.99904 | 3.99590 | 0.000215403 | 0.357357 | 0.357572 |
| 0.70 | 3.75540 | 3.75226 | 0.000222563 | 0.352104 | 0.352324 |
| 0.80 | 3.57278 | 3.56963 | 0.000222064 | 0.346727 | 0.346948 |
| 0.90 | 3.43080 | 3.42765 | 0.000234356 | 0.342050 | 0.342284 |
| 1.00 | 3.31726 | 3.31411 | 0.000245037 | 0.338120 | 0.338365 |

L'ipotesi di efficienza modifica chiaramente il trim e i picchi assoluti, ma in tutti i cinque scenari le due leggi di portanza continuano a produrre risposte molto vicine attorno ai rispettivi trim.

![Sensibilita all'efficienza di ala finita](../results/finite_wing_efficiency_sensitivity.png)

## Robustezza rispetto ai punti CFD

La polare completa esiste soltanto per la mesh 449x129. Le altre mesh non coprono tutti gli angoli e non possono sostituirla nella dinamica. Per non inventare una nuova polare, viene quindi applicata una prova leave-one-out ai sette punti interni:

- a turno il solo valore `cl` a -2, 0, 2, 4, 6, 8 o 10 deg viene ricostruito linearmente dai due vicini;
- `cd` e `cm` restano nominali, così l'esperimento continua a isolare la legge di portanza;
- il fit locale, la correzione di ala finita, i trim e le simulazioni vengono ricalcolati;
- gli estremi -4 e 12 deg non vengono rimossi, per conservare il dominio senza estrapolazione.

Il caso più influente è la ricostruzione del punto a 4 deg: la massima differenza fra le risposte lineare e CFD sale da **0.000222064 deg** a **0.000620274 deg**, mentre il picco CFD di alpha cambia di **0.000496642 deg**. Questa è una misura di dipendenza dal campionamento, non una banda d'incertezza CFD o sperimentale.

![Robustezza dei punti CFD](../results/finite_wing_cfd_point_robustness.png)

## Formulazione longitudinale in assi corpo

Lo stato parallelo è:

`[u; w; q_pitch; theta; x; h]`

con asse x corpo in avanti, asse z corpo verso il basso e quota `h` positiva verso l'alto. Le grandezze aerodinamiche sono ricavate da:

`V = hypot(u,w)`, `alpha = atan2(w,u)`, `gamma = theta-alpha`.

Le forze di portanza e resistenza vengono trasformate negli assi corpo:

`X_a = -D*cos(alpha) + L*sin(alpha)`

`Z_a = -D*sin(alpha) - L*cos(alpha)`

Le equazioni implementate sono:

`u_dot = -q_pitch*w + X/m - g*sin(theta)`

`w_dot = q_pitch*u + Z/m + g*cos(theta)`

`q_pitch_dot = M/Iyy`, `theta_dot = q_pitch`

`x_dot = u*cos(theta) + w*sin(theta)`

`h_dot = u*sin(theta) - w*cos(theta)`.

La configurazione `flightpath` applica la spinta lungo la velocita e serve come controllo matematico del modello storico. La configurazione `body` applica la spinta lungo l'asse x del velivolo, come preparazione alla convenzione tipica 6-DOF. Nel secondo caso il trim orizzontale soddisfa `L + D*tan(alpha) = W` e `T = D/cos(alpha)`.

## Risultati negli assi corpo

| Portanza | Direzione spinta | Alpha trim [deg] | Elevatore [deg] | Spinta [N] | Max abs(Delta alpha) [deg] | Max abs(q_pitch) [deg/s] |
|---|---|---:|---:|---:|---:|---:|
| Lineare | traiettoria | 3.572781 | -4.821444 | 330.350994 | 0.346727 | 1.639474 |
| Lineare | corpo | 3.560339 | -4.804632 | 330.006538 | 0.346328 | 1.639967 |
| CFD | traiettoria | 3.569632 | -4.817190 | 330.332486 | 0.346948 | 1.639197 |
| CFD | corpo | 3.557178 | -4.800361 | 329.987649 | 0.346550 | 1.639691 |

Il confronto `flightpath` riproduce il modello storico. Nel caso lineare le differenze massime sono circa `1.04e-8 m/s` per V, `4.55e-9 rad` per gamma, `9.64e-9 rad` per theta, `4.59e-8 rad/s` per q e `3.71e-8 m` per h; la massima differenza fra gli autovalori è `1.57e-11 1/s`. Il caso CFD fornisce errori dello stesso ordine.

Con spinta lungo il corpo, tutti i trim hanno residuo di forza entro `3.64e-12 N`, momento entro `1.59e-13 N*m`, errore di mantenimento entro `2.45e-15` per il caso CFD e raccordi nulli alla precisione controllata. Le parti reali dei modi locali restano negative nei casi analizzati.

![Confronto longitudinale in assi corpo](../results/longitudinal_body_axis_comparison.png)

## Riproduzione, limiti e passo successivo

`runProject` esegue ora anche `compareFiniteWingSensitivity.m` e `compareLongitudinalBodyAxes.m`. I riepiloghi completi e i MAT rigenerabili sono salvati in `results/`.

Il nuovo stato e la trasformazione delle forze riducono la distanza architetturale dal 6-DOF, ma non aggiungono forza laterale, rollio o imbardata. Mancano ancora `v`, `p`, `r`, gli angoli/posizioni laterali, le inerzie complete e modelli credibili per `CY`, `Cl` e `Cn`. Il passo successivo corretto è definire tali ingressi aerodinamici e le convenzioni complete prima di scrivere le equazioni 6-DOF.
