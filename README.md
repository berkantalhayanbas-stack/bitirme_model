# Digital-twin-based BMS: models, thesis and results

Bachelor's thesis, İzmir Institute of Technology, Department of Electronics and Communication Engineering (December 2026). Supervisor: Mehmet Zübeyir Ünlü.

This repository holds the **models, data analysis, thesis and result figures**. The firmware (STM32 BMS, Arduino twin, CAN tools, web dashboard) is in the companion repository [`bitirme`](https://github.com/berkantalhayanbas-stack/bitirme).

## What the project does

A 19S12P electric-vehicle pack of LG INR21700 M50T cells is replaced on the bench by a **digital twin** running on an Arduino Uno. The twin sends its measurements over a real CAN bus to a **BMS on an STM32G431**, which

- estimates the SOC with a 5-state EKF (SOC, two RC voltages, current-sensor offset, resistance scale),
- learns the remaining capacity between rest periods and keeps it in flash,
- estimates the core temperature, detects degraded cooling and unexplained heating,
- combines six conditions into a stress index and limits the current in four graded states (NORMAL, DERATE, LIMP-HOME, SAFE-STOP),
- sends telemetry through a PC gateway to a web dashboard.

## Key results

| Result | Value |
|---|---|
| SOC error, reference drive | 0.28 % RMSE |
| Learned capacity vs. truth, 100 simulated days | within 1.15 % |
| SOC error on an aged pack (SOH 80 %), learned vs. nominal capacity | 0.89 % vs. 3.08 % |
| External heat source detected | 8.0 s median |
| On-target Monte Carlo (STM32, 1000 random runs) | 1000 / 1000 passed, same verdicts as the PC build |
| Cloud link, 30 min | 18 046 / 18 046 rows, median RTT 102 ms |

## Layout

| Folder | Content |
|---|---|
| `tez/` | LaTeX thesis (`main.tex`, `chapters/`, `references.bib`); figures are read from `results/`. `make_overleaf_zip.py` packs it for Overleaf. |
| `twin/` | Python digital twin and BMS reference models (battery model, EKF, thermal observer, anomaly detector, decision logic, SOH learning, stress model) and their tests (`test_*.py`). |
| `simulink/` | MATLAB / Simulink versions of the BMS functions and their test vectors (must stay equal to Python and C). |
| `simulink_ogren/` | Clean Simulink model `bms_v2` with a Stateflow decision chart, and learning material. |
| `ml/` | Ageing and SOH data pipeline (Kirkaldy 2024 M50T data): stress model with leave-one-condition-out test, decision-tree SOH (no longer used by the BMS). |
| `veri/` | Fits to measured cell data: OCV (GITT), activation energies, resistance growth with ageing. Raw data sets are not in git. |
| `results/` | Thesis figures and result tables (single place for all final outputs). |
| `plan/` | To-do list (`yapilacaklar.md`), parameter table, Simulink learning plan. |
| `thesis_style.py` | Shared figure style (palette, state colours, 200 dpi). |

## Running the models

```
pip install numpy scipy matplotlib pandas
cd twin
python run_sim.py              # twin + EKF overview
python test_decision_unit.py   # decision logic, 23 unit tests
python test_closed_loop.py     # closed-loop scenarios S1-S9
python test_thermal_anomaly.py # anomaly detector acceptance test
```

Test scripts also rewrite figures and test vectors in `results/` and `simulink/`; differences in the last digits come from library versions.

The thesis builds with `latexmk -pdf main.tex` in `tez/` (pdfLaTeX + BibTeX, TikZ).

## Data sources

- Kirkaldy et al., 2024: long-term cycling, GITT and pulse data of 40 LG M50T cells (cell parameters, OCV, ageing model).
- LG INR21700 M50T product specification (limits).
- Own measurement of a real 19S12P M50-family pack at rest (`results/real_pack_*`).

Parameters shared by Python, MATLAB and C (`bms_config.h` in the firmware repository) must be changed together.
