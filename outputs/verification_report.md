# Verification report

Run 2026-12-05 21:40 UTC by `scripts/verify_outputs.R`. 22 of 22 checks passed.

| Result | Check | Detail |
|---|---|---|
| PASS | All outline records in config exist | 9 records |
| PASS | April outline area matches the NI attribute (within 5%) | 0.22 vs 0.22 km2 |
| PASS | April outline dates match the eruption in config | 2025-04-01 |
| PASS | July outline area matches the NI attribute (within 5%) | 3.37 vs 3.37 km2 |
| PASS | July outline dates match the eruption in config | 2025-07-16 |
| PASS | April Sentinel-1 track 16: images on the right side of the eruption | 3 before, 4 after/during |
| PASS | April track 16: every radar date in the before window was used |  |
| PASS | April Sentinel-1 track 155: images on the right side of the eruption | 3 before, 4 after/during |
| PASS | April track 155: every radar date in the before window was used |  |
| PASS | July Sentinel-1 track 16: images on the right side of the eruption | 4 before, 4 after/during |
| PASS | July track 16: every radar date in the before window was used |  |
| PASS | July Sentinel-1 track 155: images on the right side of the eruption | 5 before, 5 after/during |
| PASS | July track 155: every radar date in the before window was used |  |
| PASS | April Sentinel-2 darkening: images on the right side of the eruption | 1 before, 1 after/during |
| PASS | July Sentinel-2 darkening: images on the right side of the eruption | 1 before, 1 after/during |
| PASS | July Sentinel-2 hot spots: images on the right side of the eruption | 0 before, 2 after/during |
| PASS | All scores are between 0 and 1 |  |
| PASS | F1 equals 2PR/(P+R) in every row |  |
| PASS | Best table holds the highest F1 of every map | 23 maps |
| PASS | July radar VH F1 recomputed independently | 0.4964 vs table 0.4964 |
| PASS | July optical darkening F1 recomputed independently | 0.3636 vs table 0.3636 |
| PASS | July hot-spot F1 recomputed independently | 0.2844 vs table 0.2844 |
