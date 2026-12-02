# Project log

Dated entries: what was done, why, and what is still open. Newest at the bottom.

## 2026-11-06: Topic and data

- Switched the final project from Hurricane Helene to the 2025 Sundhnúkur lava flows.
- Downloaded Sentinel-1 RTC (tracks 16 and 155, 31 dates each), 22 Sentinel-2 L2A
  images and the Copernicus DEM for Mar–Sep 2025 with `01_download_data.R`.
- Proposal submitted as `proposal_yw.pdf`.

## 2026-11-22: Presentation figures

- Made the Sentinel-2 true-color and SWIR images and the VH change map for the
  8-minute proposal presentation.

## 2026-12-01: First full analysis

- Found the official outlines on the NI WFS (`LMI_vektor:goslok_reykjaneselda`).
  It has every eruption since 2021; April 2025 = fid 19, July 2025 = fid 22.
  Records are picked by fid because matching the Icelandic names failed on encoding.
- Radar change inside the July lava goes both up and down, so the absolute log
  ratio is thresholded.
- Sen2Cor labels fresh lava "cloud shadow" (3) and older lava "water" (6); only
  cloud, cirrus and snow classes are masked.
- Massimetti et al. (2020) do not use NHI indices; their α/β/S tests are used
  instead. The first NHI version flagged 79 km² of the study area.
- Total optical change was larger outside the flow than inside, so the optical
  cooled-lava map uses darkening of B8A/B11/B12. The 13 Aug image showed scene-wide
  darkening; 9 Aug is used as the after image.
- Results: July VH both tracks F1 0.50, optical darkening 0.36, hot spots 0.28,
  radar or optical 0.52. On older lava radar finds 36%, optical 2%. April: best F1 0.15.

## 2026-12-01: Pipeline

- Restructured into `config.yml`, `R/`, `scripts/`, `tests/`, `run_pipeline.R`,
  following the layout of the KD and capstone repos.
- `verify_outputs.R` recomputes the three key July F1 scores without `R/`; they
  match the tables exactly. 18 unit tests (40 checks) on synthetic rasters.
- Confirmed the rebuilt pipeline gives the same tables and pixel-identical figures
  as the scripts it replaced.

## Open items

- Thresholds are picked on the validation outlines. Option: pick on one eruption
  or one track and test on the other.
- Results section of the final report not written yet.
