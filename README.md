# Mapping the 2025 Sundhnúkur lava flows

ENV751 Advanced Remote Sensing final project. The pipeline maps the two 2025
eruptions on the Sundhnúkur crater row (Reykjanes, Iceland) with Sentinel-1 radar
(VV, VH, VH/VV) and Sentinel-2 optical images, and checks every map against the
official lava outlines from the Icelandic Institute of Natural History.

| Eruption | Dates | Official area |
|---|---|---|
| Sundhnúksgígar VIII | 1–2 Apr 2025 | 0.22 km² |
| Sundhnúksgígar IX | 16 Jul – 5 Aug 2025 | 3.37 km² |

## Open in RStudio

1. Double-click `sundhnukur-lava-mapping.Rproj`. RStudio opens with this folder
   as the working directory, so every path in the scripts works.
2. First time only, install the packages in the Console:
   `install.packages(c("terra", "sf", "rstac", "yaml", "jsonlite", "testthat"))`
3. The satellite data are not in the repo. If `data/` has no `.tif` files, run
   `scripts/01_download_data.R` first (open it, click **Source**; 10-20 min).
4. Open `run_pipeline.R` and click **Source** to run everything (~1 min). You can
   also open any single script in `scripts/` and click **Source**, in order 02, 03.
   Results appear in `outputs/` (Files pane).

To change a date or threshold, edit `config.yml`, save, and Source
`run_pipeline.R` again.

## Commands (terminal)

Run from this folder (`final_project/reykjanes/`). Needs R with `terra`, `sf`,
`rstac`, `yaml`, `jsonlite` and `testthat`.

```bash
Rscript run_pipeline.R               # tests, maps, figures, verification, manifest (~1 min)
Rscript run_pipeline.R download      # download all data first (adds 10-20 min)
Rscript scripts/01_download_data.R outlines   # only re-download the official outlines
Rscript tests/testthat.R             # unit tests on synthetic rasters only
Rscript scripts/verify_outputs.R     # independent checks -> outputs/verification_report.md
Rscript scripts/04_explain_steps.R   # optional: one picture per processing step
```

All dates, windows and thresholds are in [config.yml](config.yml). Change them
there, not in the code, then rerun `run_pipeline.R`.

## Layout

```
config.yml                 every setting: study area, eruption windows, image dates, thresholds
run_pipeline.R             runs the steps below in order, stops at the first failure
R/                         functions only
  setup.R                  packages, config, paths (every script sources this)
  radar.R                  log ratio, median normalizing, 5 x 5 smoothing, VV/VH/ratio change
  optical.R                scene-class mask, darkening, Massimetti et al. (2020) hot-spot tests
  accuracy.R               confusion counts, precision/recall/F1, recall by ground type
  manifest.R               writes outputs/manifest.json
scripts/
  01_download_data.R       Sentinel-1 RTC, Sentinel-2 L2A, Copernicus DEM, NI outlines
  02_lava_maps.R           change maps, lava maps, accuracy tables
  03_figures.R             slide figures and result figures
  verify_outputs.R         recomputes key numbers without R/ and checks the tables
  04_explain_steps.R       optional: pictures of every processing step (outputs/figures/steps_*)
tests/                     18 unit tests (40 checks) on small synthetic rasters
data/                      downloaded inputs (about 1.6 GB)
outputs/
  maps/                    change layers and lava maps (GeoTIFF)
  tables/                  accuracy_all, accuracy_best, recall_by_ground, dates_used
  figures/                 PNG figures for the slides and report
  verification_report.md   result of verify_outputs.R
  manifest.json            config, versions, size and MD5 of every input and output
docs/PROJECT_LOG.md        dated log of decisions and findings
```

## Data

| Data | Source | Use |
|---|---|---|
| Sentinel-1 RTC gamma0, VV and VH, tracks 16 (asc) and 155 (desc), 31 dates each, Mar–Sep 2025 | Microsoft Planetary Computer `sentinel-1-rtc` | radar change maps |
| Sentinel-2 L2A, 22 images with < 40% cloud, Mar–Sep 2025 | Planetary Computer `sentinel-2-l2a` | darkening and hot-spot maps |
| Copernicus DEM GLO-30 | Planetary Computer `cop-dem-glo-30` | sea mask only (elevation ≤ 1 m) |
| Lava outlines 2021–2025 | Náttúrufræðistofnun WFS, `gis.natt.is`, layer `LMI_vektor:goslok_reykjaneselda` | validation |

Everything is on one 10 m UTM 27N grid (1108 × 1249 pixels).

## Method in short

- **Radar.** For each track, average the images in a window before and after the
  eruption (linear power), take the log ratio in dB, set the land median to 0,
  smooth with a 5 × 5 mean and take the absolute value (new lava can raise or
  lower the signal). VH/VV change = VH change − VV change. "Both tracks" = mean
  of the two tracks. Thresholds 1–3 dB, as in Lab 6.
- **Optical darkening.** Mean of B8A, B11 and B12, before minus after, land median
  set to 0. Cloud, cirrus and snow pixels count as not detected.
- **Optical hot spots.** Massimetti et al. (2020) tests α, β and S on the images
  during the eruption.
- **Accuracy.** Every land pixel is scored against the outline: precision,
  recall, F1 and overall accuracy. Each map's threshold is the one with the
  highest F1.

Two things in the Sentinel-2 scene classification matter here. Sen2Cor labels
fresh black lava as "cloud shadow" (class 3) and older lava as "water" (class 6),
so only real cloud, cirrus and snow classes are masked.

## Results (July flow)

| Map | F1 | Found on older lava | Found on other ground |
|---|---|---|---|
| Radar VH, both tracks (> 1.5 dB) | 0.50 | 36% | 38% |
| Optical darkening (> 0.05) | 0.36 | 2% | 91% |
| Optical hot spots | 0.28 | 23% | 8% |
| Radar VH or optical darkening | 0.52 | 37% | 82% |

60% of the July flow and 85% of the April flow lie on older 2023–24 lava. No
method maps the April flow well (best F1 0.15). Full tables are in
`outputs/tables/`.

## Limitations

- Thresholds are chosen on the same outlines they are scored against, so the
  scores are somewhat optimistic.
- The only optical image before April (9 Mar) is partly snow-covered.
- The July outline was mapped on 7 Aug; the optical "after" image is 9 Aug.
