# Mapping the 2025 Sundhnúkur Lava Flows, Reykjanes, Iceland, with Sentinel-1 and Sentinel-2

I visited Iceland in March 2025, and a few weeks after I got back, the Sundhnúkur crater row near Grindavík erupted on 1–2 April. It erupted again from 16 July to about 5 August (Icelandic Met Office, 2025). A lot of the new lava flowed on top of older lava from 2023 and 2024. Both are black, so the new lava is hard to see in optical images, and Iceland is often cloudy. Radar sees through clouds, so I want to test how well it maps these flows. A study at nearby Fagradalsfjall found that the VH polarization of Sentinel-1 worked best for mapping lava (Delgado Balaguera et al., 2023). At Sundhnúkur itself, Malaguti (2025) mapped the 2023–2024 flows using only Sentinel-2.

**Research question.** How well can Sentinel-1 radar map the 2025 lava flows compared with Sentinel-2, and which polarization (VV, VH or their ratio) works best?

**Hypotheses.** (1) VH will work best, because new lava is rough and causes a lot of volume scattering. (2) Sentinel-2 will show the lava clearly while it is still hot, but after it cools, radar will do a better job, especially where new lava sits on older lava.

**Proposed method.** My study area will be about 11 × 12 km around the crater row, Grindavík and Svartsengi. I will download Sentinel-1 images from March to September 2025 from two orbit tracks, plus clear Sentinel-2 images and the Copernicus 30 m DEM (ESA, 2021), through Microsoft Planetary Computer (Microsoft, n.d.). For the radar data, I will average several dates before and after each eruption to reduce speckle, make log-ratio change maps for VV, VH and VH/VV, and test different thresholds, like in Lab 6. For Sentinel-2, I will find hot lava with the SWIR hot-spot method from Massimetti et al. (2020). Then I will compare all my maps with the official lava outlines from the Icelandic Institute of Natural History.

**Expected results.** I think VH will give the best radar map, and radar will beat Sentinel-2 once the lava cools. The short April flow will probably be harder to find. In the end I will have lava flow maps, an accuracy table comparing the methods, and a radar time series showing how the July flow grew, similar to what Dabiri et al. (2023) did at Fagradalsfjall.

## References

Delgado Balaguera, S. M., Hölbling, D., Dabiri, Z., Pedersen, G. B. M., & Brus, J. (2023). Lava flow mapping using Sentinel-1 SAR data at the Fagradalsfjall volcano, Iceland. *GI_Forum*, 11(2), 102–110. https://hw.oeaw.ac.at/0xc1aa5576_0x003eaffa.pdf

Dabiri, Z., Hölbling, D., Delgado-Balaguera, S. M., Pedersen, G. B. M., & Brus, J. (2023). *Lava flow mapping using Sentinel-1 SAR time series data: A case study of the Fagradalsfjall eruptions* [Conference abstract]. EGU General Assembly 2023, Vienna, Austria. https://doi.org/10.5194/egusphere-egu23-1444

European Space Agency (ESA). (2021). *Copernicus DEM GLO-30* [Data set]. https://doi.org/10.5270/ESA-c5d3d65

Icelandic Institute of Natural History (Náttúrufræðistofnun Íslands). (2025). *Lava flow outlines, Sundhnúkur crater row* [Data set]. https://www.ni.is

Icelandic Met Office (Veðurstofa Íslands). (2025). *Volcano Observatory Notices for Aviation (VONA), Svartsengi / Sundhnúkur*. https://en.vedur.is/earthquakes-and-volcanism/volcanoes/vona-notifications

Malaguti, A. B. (2025). AI-powered mapping of Sundhnúkur's lava flows: Sentinel-2 imagery and random forest modeling for the 2023–2024 eruption. *Annals of Geophysics*, 68(2), V222. https://doi.org/10.4401/ag-9187

Massimetti, F., Coppola, D., Laiolo, M., Valade, S., Cigolini, C., & Ripepe, M. (2020). Volcanic hot-spot detection using SENTINEL-2: A comparison with MODIS–MIROVA thermal data series. *Remote Sensing*, 12(5), 820. https://doi.org/10.3390/rs12050820

Microsoft. (n.d.). *Microsoft Planetary Computer*. Retrieved November 6, 2026, from https://planetarycomputer.microsoft.com

Sentinel-1 and Sentinel-2 data: contains modified Copernicus Sentinel data (2025), processed by ESA.
