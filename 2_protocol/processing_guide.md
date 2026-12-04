# Processing guide


- [How the pipeline works](#how-the-pipeline-works)
- [Running the pipeline](#running-the-pipeline)
- [Configuration](#configuration)
  - [`2_protocol/config/study_area.yml`](#2_protocolconfigstudy_areayml)
  - [`2_protocol/eml_settings.yml`](#2_protocoleml_settingsyml)
  - [The layers at a glance](#the-layers-at-a-glance)
- [Stage 1: Acquisition](#stage-1-acquisition)
  - [Stage 1 results for this
    watershed](#stage-1-results-for-this-watershed)
- [Stage 2: Spatial harmonization](#stage-2-spatial-harmonization)
  - [Stage 2 results for this
    watershed](#stage-2-results-for-this-watershed)
- [Stage 3: Attribute harmonization](#stage-3-attribute-harmonization)
  - [Stage 3 results for this
    watershed](#stage-3-results-for-this-watershed)
- [Stage 4: Documentation](#stage-4-documentation)
  - [Stage 4 results for this
    watershed](#stage-4-results-for-this-watershed)
- [Protocol files](#protocol-files)
  - [`crosswalk.csv`](#crosswalkcsv)
  - [`atlas14_volumes.csv`](#atlas14_volumescsv)
  - [`landfire_dist_products.csv`](#landfire_dist_productscsv)
  - [`dist_type_groups.csv`](#dist_type_groupscsv)
  - [`changelog.csv`](#changelogcsv)
  - [`decision_log.md`](#decision_logmd)
  - [`testing_log.csv`](#testing_logcsv)
- [Quality checks](#quality-checks)
- [Adding a layer](#adding-a-layer)
- [Troubleshooting](#troubleshooting)

This guide explains how the pipeline works, how to run it for a new
watershed, how to change its settings or add a layer, and how to fix
common problems. For why each decision was made, see `decision_log.md`.

Each pipeline stage below shows the code that carries it out, taken
directly from the scripts in `2_protocol/R/` when this page is rendered,
followed by code that runs against that stage’s results for the current
watershed. The example code only reads the pipeline’s stored results:
rendering this guide never downloads data or changes any file.

**This page is generated.** Edit `2_protocol/processing_guide.qmd`, not
`processing_guide.md`. `run.R` renders it after every successful run; to
render it by hand from the project root, run
`quarto::quarto_render("2_protocol/processing_guide.qmd")`.

## How the pipeline works

The pipeline is defined in `_targets.R` and run by the `targets`
package. Each step (a “target”) is a function in `2_protocol/R/` that
reads files and writes files. `targets` tracks every step’s inputs, so
when something changes, only the affected steps rerun.

Data moves through four stages:

| Stage | What happens | Where files go |
|----|----|----|
| 1\. Acquisition | Each source is downloaded by script and saved unchanged, with the provider’s metadata and a retrieval log entry (source, URL, version, date, MD5 checksum) | `1_input/` |
| 2\. Spatial harmonization | Layers are reprojected to one CRS, resampled to one grid, and clipped or masked to the watershed | `3_incremental/` (intermediate), `4_product/data/` (rasters) |
| 3\. Attribute harmonization | Vector attributes are renamed, converted to consistent units, and cleaned of NoData codes, following `crosswalk.csv`; LANDFIRE disturbance codes are translated and grouped following `dist_type_groups.csv` | `4_product/data/` |
| 4\. Documentation | The layer catalog, data dictionary, EML metadata, and report are built from the data, the logs, and the protocol files | `4_product/` |

Two rules keep the pipeline reliable:

- **Raw files are never edited.** Everything in `1_input/` is exactly
  what the provider delivered. All changes happen in later stages, in
  code.
- **No step writes a file another step produced.** Intermediate and
  final files go to different folders. (An early version broke this rule
  and rebuilt endlessly; see decision log entry 15.)

Every step and what it depends on, generated from `_targets.R`:

``` r
graph <- tar_mermaid(targets_only = TRUE, outdated = FALSE, legend = FALSE,
                     color = FALSE)
cat("```mermaid", graph, "```", sep = "\n")
```

``` mermaid
graph LR
  style Graph fill:#FFFFFF00,stroke:#000000;
  subgraph Graph
    direction LR
    x9909b451a6a56060(["config_file"]):::skipped --> x20aa1e7dd2a106e5(["config"]):::skipped
    xe02c2571d852c737(["crosswalk_file"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    xc2d4a571fb440c44(["dist_harmonized"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    x49c5a259f866e134(["streams_final"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    x7d9da8d4eef41d43(["roads_final"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    x96fa40d90b30d366(["precip_harmonized"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    x7e9ad4e53d95fda2(["watershed_final"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    xb328fa0185948acb(["forest_harmonized"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    x8ba8a7448a256f8f(["dem_harmonized"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    x685b94d72ac8ff03(["soils_harmonized"]):::skipped --> xd51a29981d677d69(["data_dictionary"]):::completed
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x3e088d1f0c2e3f5b(["dem_file"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> x8ba8a7448a256f8f(["dem_harmonized"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x8ba8a7448a256f8f(["dem_harmonized"]):::skipped
    x3e088d1f0c2e3f5b(["dem_file"]):::skipped --> x8ba8a7448a256f8f(["dem_harmonized"]):::skipped
    xd2924435bcb397a0(["dist_products_file"]):::skipped --> x0147941e0c9b6b36(["dist_files"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> x0147941e0c9b6b36(["dist_files"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x0147941e0c9b6b36(["dist_files"]):::skipped
    x0147941e0c9b6b36(["dist_files"]):::skipped --> xc2d4a571fb440c44(["dist_harmonized"]):::skipped
    xc48b42630f2f20d1(["dist_groups_file"]):::skipped --> xc2d4a571fb440c44(["dist_harmonized"]):::skipped
    xd2924435bcb397a0(["dist_products_file"]):::skipped --> xc2d4a571fb440c44(["dist_harmonized"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xc2d4a571fb440c44(["dist_harmonized"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xc2d4a571fb440c44(["dist_harmonized"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x96fa40d90b30d366(["precip_harmonized"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x2d6185eafd6da324(["changelog_file"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x7d9da8d4eef41d43(["roads_final"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    xb328fa0185948acb(["forest_harmonized"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x8ba8a7448a256f8f(["dem_harmonized"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x7e9ad4e53d95fda2(["watershed_final"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    xe44fdcb296452b9b(["eml_settings_file"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    xd51a29981d677d69(["data_dictionary"]):::completed --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x685b94d72ac8ff03(["soils_harmonized"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x527715c39972511d(["layer_catalog"]):::completed --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x49c5a259f866e134(["streams_final"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    xc2d4a571fb440c44(["dist_harmonized"]):::skipped --> xb84d51ed57cfbfa1(["eml_file"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xac5d2f5bf005cc31(["forest_files"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xac5d2f5bf005cc31(["forest_files"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xb328fa0185948acb(["forest_harmonized"]):::skipped
    xac5d2f5bf005cc31(["forest_files"]):::skipped --> xb328fa0185948acb(["forest_harmonized"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xb328fa0185948acb(["forest_harmonized"]):::skipped
    xe02c2571d852c737(["crosswalk_file"]):::skipped --> xb328fa0185948acb(["forest_harmonized"]):::skipped
    x3e088d1f0c2e3f5b(["dem_file"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x0147941e0c9b6b36(["dist_files"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xb6fec7d330cee92a(["roads_file"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x96fa40d90b30d366(["precip_harmonized"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xa44be430655cbbc9(["precip_files"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xb328fa0185948acb(["forest_harmonized"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x549c323f5196a125(["streams_file"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x8ba8a7448a256f8f(["dem_harmonized"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x7d9da8d4eef41d43(["roads_final"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x49c5a259f866e134(["streams_final"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xc2d4a571fb440c44(["dist_harmonized"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xf701cf9b9a2f54c1(["soils_files"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    xac5d2f5bf005cc31(["forest_files"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x7e9ad4e53d95fda2(["watershed_final"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x685b94d72ac8ff03(["soils_harmonized"]):::skipped --> x527715c39972511d(["layer_catalog"]):::completed
    x7939dc48b44d5337(["atlas14_file"]):::skipped --> xa44be430655cbbc9(["precip_files"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xa44be430655cbbc9(["precip_files"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xa44be430655cbbc9(["precip_files"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> x96fa40d90b30d366(["precip_harmonized"]):::skipped
    xe02c2571d852c737(["crosswalk_file"]):::skipped --> x96fa40d90b30d366(["precip_harmonized"]):::skipped
    xa44be430655cbbc9(["precip_files"]):::skipped --> x96fa40d90b30d366(["precip_harmonized"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x96fa40d90b30d366(["precip_harmonized"]):::skipped
    x96fa40d90b30d366(["precip_harmonized"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    xb328fa0185948acb(["forest_harmonized"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    xc2d4a571fb440c44(["dist_harmonized"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    x527715c39972511d(["layer_catalog"]):::completed --> xb72891f20a5b8df1(["report"]):::skipped
    x8ba8a7448a256f8f(["dem_harmonized"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    x7d9da8d4eef41d43(["roads_final"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    x49c5a259f866e134(["streams_final"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    x685b94d72ac8ff03(["soils_harmonized"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    x7e9ad4e53d95fda2(["watershed_final"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    xa44be430655cbbc9(["precip_files"]):::skipped --> xb72891f20a5b8df1(["report"]):::skipped
    xd51a29981d677d69(["data_dictionary"]):::completed --> xb72891f20a5b8df1(["report"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xeba9d51f4b5fbea1(["roads_clipped"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xeba9d51f4b5fbea1(["roads_clipped"]):::skipped
    xb6fec7d330cee92a(["roads_file"]):::skipped --> xeba9d51f4b5fbea1(["roads_clipped"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xb6fec7d330cee92a(["roads_file"]):::skipped
    xeba9d51f4b5fbea1(["roads_clipped"]):::skipped --> x7d9da8d4eef41d43(["roads_final"]):::skipped
    xe02c2571d852c737(["crosswalk_file"]):::skipped --> x7d9da8d4eef41d43(["roads_final"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xf701cf9b9a2f54c1(["soils_files"]):::skipped
    xf701cf9b9a2f54c1(["soils_files"]):::skipped --> x685b94d72ac8ff03(["soils_harmonized"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x685b94d72ac8ff03(["soils_harmonized"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> x685b94d72ac8ff03(["soils_harmonized"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xaec310b90b70f34c(["streams_clipped"]):::skipped
    x549c323f5196a125(["streams_file"]):::skipped --> xaec310b90b70f34c(["streams_clipped"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> xaec310b90b70f34c(["streams_clipped"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x549c323f5196a125(["streams_file"]):::skipped
    xe02c2571d852c737(["crosswalk_file"]):::skipped --> x49c5a259f866e134(["streams_final"]):::skipped
    xaec310b90b70f34c(["streams_clipped"]):::skipped --> x49c5a259f866e134(["streams_final"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> x4213771e2b1381a7(["watershed_clipped"]):::skipped
    xc4bc6d3e5b7f128b(["watershed_file"]):::skipped --> x4213771e2b1381a7(["watershed_clipped"]):::skipped
    x20aa1e7dd2a106e5(["config"]):::skipped --> xc4bc6d3e5b7f128b(["watershed_file"]):::skipped
    xe02c2571d852c737(["crosswalk_file"]):::skipped --> x7e9ad4e53d95fda2(["watershed_final"]):::skipped
    x4213771e2b1381a7(["watershed_clipped"]):::skipped --> x7e9ad4e53d95fda2(["watershed_final"]):::skipped
    
  end
```

## Running the pipeline

1.  Open `project.Rproj` in RStudio. This sets the working directory to
    the project root, which every path depends on.
2.  In `run.R`, set `huc12 <- "..."` to a 12-digit HUC12 code, or
    `"random"`.
3.  Click **Source**.

`run.R` writes the HUC12 into `study_area.yml`, restores packages with
`renv::restore()`, runs `targets::tar_make()`, renders this guide, and
opens the report. If a step fails, it prints the error and stops;
finished steps are kept, so running again resumes from the failure.

<details>

<summary>

<code>run.R</code>
</summary>

``` r
# Rebuild the full dataset, report, and processing guide for one watershed.
#
# 1. Set the watershed's 12-digit HUC12 code below (keep the quotes),
#    or set it to "random" to test a random watershed in the lower 48 states
# 2. Click Source (top right of the editor), or run source("run.R")

huc12 <- "100301030801"   # Upper Tenderfoot Creek, MT is the pilot (100301030801)

# Packages first, so everything below can run on a new computer
if (!requireNamespace("renv", quietly = TRUE)) install.packages("renv")
renv::restore(prompt = FALSE)

# Random test: pick a watershed and say which one
pick <- NULL
if (huc12 == "random") {
  source("2_protocol/R/utils.R")
  source("2_protocol/R/get_watershed.R")
  source("2_protocol/R/random_huc12.R")
  pick  <- random_huc12()
  huc12 <- pick$huc12
  message("Random watershed: ", pick$name, " (", pick$states, "), HUC12 ", huc12,
          " -- to rerun it, set huc12 <- \"", huc12, "\"")
}

# Write the HUC12 into the config (only if it changed), keeping the file's comments
cfg_path <- "2_protocol/config/study_area.yml"
cfg <- readLines(cfg_path)
i   <- grep("^\\s*huc12:", cfg)
new <- sub('huc12:\\s*"[0-9]*"', paste0('huc12: "', huc12, '"'), cfg[i])
if (!identical(cfg[i], new)) {
  cfg[i] <- new
  writeLines(cfg, cfg_path)
  message("Study area set to HUC12 ", huc12)
}

# Run the pipeline, keeping any error message instead of stopping
result <- tryCatch({ targets::tar_make(); "completed" },
                   error = function(e) conditionMessage(e))

# Record random tests in 2_protocol/testing_log.csv
if (!is.null(pick)) {
  log_path <- "2_protocol/testing_log.csv"
  entry <- data.frame(pick, run_at = format(Sys.time(), "%Y-%m-%d %H:%M"),
                      result = gsub("[\r\n]+", " ", result))
  write.table(entry, log_path, sep = ",", row.names = FALSE,
              col.names = !file.exists(log_path), append = file.exists(log_path))
}

if (result == "completed") {
  # Render the processing guide from the new results. It only reads stored
  # results; a failure here gives a message and does not affect the data.
  tryCatch(quarto::quarto_render("2_protocol/processing_guide.qmd", quiet = TRUE),
           error = function(e) message("Processing guide not rendered: ", conditionMessage(e)))
  utils::browseURL("4_product/data_summary.html")   # open the report
} else {
  message("Pipeline stopped: ", result)
}
```

</details>

Useful Console commands:

| Command | Purpose |
|----|----|
| `targets::tar_make()` | Run the pipeline (what `run.R` calls) |
| `targets::tar_visnetwork()` | Interactive diagram of all steps and their status |
| `targets::tar_outdated()` | Which steps would rerun |
| `targets::tar_read(name)` | The output of a step, e.g. `tar_read(dem_harmonized)` |
| `targets::tar_meta(fields = error, complete_only = TRUE)` | Error messages from failed steps |
| `targets::tar_meta(fields = warnings, complete_only = TRUE)` | Warnings from steps that finished |
| `targets::tar_invalidate(name)` | Force one step (and everything after it) to rerun |

**Switching watersheds** rebuilds every step, because the config
changed. Raw watershed boundary, stream, road, precipitation, forest,
and disturbance downloads are reused if that watershed’s files already
exist in `1_input/`; the DEM and soils are downloaded again. Reused
layers keep their original retrieval log entry.

## Configuration

### `2_protocol/config/study_area.yml`

The settings this guide was rendered with:

``` r
config <- tar_read(config)
cat(readLines("2_protocol/config/study_area.yml", warn = FALSE), sep = "\n")
```

    # Study area definition. Changing values here rebuilds the dataset for a new area.

    study_area:
      name: "pilot"            # short label used in file names
      huc12: "100301030801"    # replace with the pilot watershed's 12-digit HUC12 ID

    crs: 5070                  # EPSG code for all outputs (draft; see decision log)
    resolution_m: 10           # target grid cell size in meters (draft; see decision log)

    dates:
      start: "2000-01-01"      # earliest date for time-dependent layers
      end: "2025-12-31"        # latest date for time-dependent layers

    precip:
      volume_prefix: "auto"           # "auto" looks up the Atlas 14 volume; or set a folder code
      ari_years: 2                    # return period in years
      durations: ["30m", "60m", "06h"]

    forest:
      email: "joel.wise@student.montana.edu"   # required by LANDFIRE for each request
      products: ["LF2024_CC", "LF2024_CH"]

    disturbance:
      start_year: 1999
      end_year: 2025
      tables_url: "https://landfire.gov/sites/default/files/CSV/AllYears/DistCSV_AllYears.zip?release=R5"

| Setting | Meaning |
|----|----|
| `study_area: huc12` | The watershed (set by `run.R`) |
| `crs` | EPSG code for all outputs (5070, NAD83 / CONUS Albers, in meters) |
| `resolution_m` | Grid cell size (10 m) |
| `precip: volume_prefix` | `"auto"` looks up the NOAA Atlas 14 volume; or a folder code such as `"inw"` |
| `precip: ari_years` | Storm return period in years (2) |
| `precip: durations` | Storm durations, e.g. `["30m", "60m", "06h"]` |
| `forest: products` | LANDFIRE forest products to download (`LF2024_CC` canopy cover, `LF2024_CH` canopy height) |
| `forest: email` | Email address LANDFIRE requires with each request; used for both forest and disturbance downloads |
| `disturbance: start_year`, `end_year` | Years of LANDFIRE Annual Disturbance to summarize (1999 to 2025) |
| `disturbance: tables_url` | Download address of LANDFIRE’s disturbance attribute tables for all years |
| `study_area: name`, `dates: start`, `dates: end` | Not currently used by the pipeline (kept from the original template); the disturbance layers use `disturbance: start_year` and `end_year` |

Changing `crs` or `resolution_m` regrids every layer. Changing the storm
settings also requires matching crosswalk rows (see Protocol files).
Changing the disturbance years requires a product name for each year in
`landfire_dist_products.csv`. Any edit to this file, even a comment,
makes `targets` rebuild the whole pipeline.

### `2_protocol/eml_settings.yml`

Title, abstract, creator, keywords, license, and methods overview for
the EML metadata. The pipeline refuses to build EML while the creator
fields still contain placeholders. Edit it in RStudio or a text editor,
and replace the whole file rather than pasting new settings below old
ones: YAML rejects a file with the same key twice.

### The layers at a glance

| Layer | Functions | Source and method | Key decisions |
|----|----|----|----|
| Watershed boundary | `get_watershed()`, `harmonize_watershed()` | WBD via `nhdplusTools::get_huc()` | WBD load date logged as version; reused once downloaded |
| DEM | `get_dem()`, `harmonize_dem()` | 3DEP 1/3 arc-second tiles read directly from USGS, cropped to watershed + 1 km | Bilinear resampling; grid snapped to multiples of the cell size; tile source dates and vertical datum recorded from the tile metadata |
| Streams | `get_streams()`, `harmonize_streams()` | NHDPlus HR network flowlines, queried in a 2 x 2 tile grid with paced retries | Clipped to watershed; attributes describe whole flowlines, not clipped pieces |
| Soils | `get_soils()`, `harmonize_soils()` | SSURGO map units, components, and horizons via `soilDB` | Component K from the first horizon with a value (skips organic layers); map unit K is a component-percent weighted mean; both kwfact and kffact kept; percent of map unit without K recorded |
| Rainfall intensity | `get_precip()`, `harmonize_precip()` | NOAA Atlas 14 grids; volume found automatically from NOAA’s point service | Depth (0.001 in) converted to mm/hr using crosswalk factors; bilinear resampling from ~800 m |
| Forest structure | `get_forest()`, `harmonize_forest()` | LANDFIRE 2024 canopy cover and height via `rlandfire`, requested in the output CRS | Canopy height converted from decimeters to meters; nearest-neighbor resampling from 30 m to keep LANDFIRE’s classes |
| Roads | `get_roads()`, `harmonize_roads()` | USFS National Forest System roads from the Enterprise Data Warehouse map service, queried in pages of 2,000 | National Forest System roads only; clipped to watershed; GIS miles converted to km; length describes whole segments |
| Disturbance history | `get_disturbance()`, `harmonize_disturbance()` | LANDFIRE Annual Disturbance for each year via `rlandfire`, with each year’s attribute table from landfire.gov | Codes translated with that year’s own table; types grouped into harvest, fire, insect, and other; severity ranked 0 to 3; summarized into last year per group, count of disturbed years, and severity of the most recent disturbance |

## Stage 1: Acquisition

Each `get_*()` function downloads one source for the watershed, saves it
unchanged in `1_input/`, saves the provider’s own metadata in
`1_input/source_metadata/`, and records the download with
`log_retrieval()`. The log entry includes an MD5 checksum of every
downloaded file, so a later run can tell whether a provider’s file
changed.

``` r
# MD5 checksum of each file in a "; "-separated list of paths, returned in
# the same order and format. A file that does not exist gives NA.
file_md5 <- function(file) {
  paths <- trimws(strsplit(file, ";", fixed = TRUE)[[1]])
  paste(unname(tools::md5sum(paths)), collapse = "; ")
}

# Append one row to the retrieval log each time a source is downloaded,
# including an MD5 checksum of each downloaded file.
log_retrieval <- function(layer, source, url, version, file,
                          log_path = "1_input/retrieval_log.csv") {
  entry <- data.frame(
    layer     = layer,
    source    = source,
    url       = url,
    version   = version,
    file      = file,
    retrieved = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
    md5       = file_md5(file),
    stringsAsFactors = FALSE
  )
  first_entry <- !file.exists(log_path)
  if (!first_entry) upgrade_log(log_path)
  write.table(entry, log_path, sep = ",", row.names = FALSE,
              col.names = first_entry, append = !first_entry)
  invisible(entry)
}
```

The download function for each layer:

<details>

<summary>

Watershed boundary: <code>get_watershed()</code>
</summary>

``` r
# Download the HUC12 boundary named in the config and save it unchanged
# to 1_input/watershed/. Returns the file path so targets can track it.
#
# If this watershed's boundary was already downloaded, that file is reused,
# as for streams: raw files are never edited, so an existing file is as valid
# as a new download, and reusing it avoids depending on the web service. Its
# original download is already in the retrieval log. To download again,
# delete the file or set refresh = TRUE.
get_watershed <- function(config, refresh = FALSE) {
  huc     <- config$study_area$huc12
  out_dir <- "1_input/watershed"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("wbd_huc12_", huc, ".gpkg"))
  
  if (file.exists(out_file) && !refresh) {
    message("Using existing watershed download: ", out_file)
    return(out_file)
  }
  
  # nhdplusTools returns nothing (with warnings) when the USGS service times
  # out, which looks the same as a HUC12 code that doesn't exist
  boundary <- tryCatch(
    suppressWarnings(nhdplusTools::get_huc(id = huc, type = "huc12")),
    error = function(e) NULL)
  if (is.null(boundary) || nrow(boundary) == 0) {
    stop("No HUC12 boundary returned for ", huc, ". If this code is correct (it is ",
         "12 digits and has worked before), the USGS Watershed Boundary Dataset ",
         "service is most likely down or timing out: wait, then run tar_make() ",
         "again. If the code is new, check it with find_huc12().")
  }
  
  sf::st_write(boundary, out_file, delete_dsn = TRUE, quiet = TRUE)
  
  log_retrieval(
    layer   = "watershed_boundary",
    source  = "USGS Watershed Boundary Dataset via nhdplusTools::get_huc()",
    url     = "https://www.usgs.gov/national-hydrography/watershed-boundary-dataset",
    version = paste0("WBD record load date ", format(max(boundary$loaddate), "%Y-%m-%d"),
                     "; nhdplusTools ", utils::packageVersion("nhdplusTools")),
    file    = out_file
  )
  out_file
}
```

</details>

<details>

<summary>

DEM: <code>get_dem()</code> and <code>dem_tile_info()</code>
</summary>

``` r
# Source date range and vertical datum from one tile's FGDC metadata XML.
# Anything not found (e.g. if USGS changes the XML layout) is recorded as
# NA rather than stopping the pipeline.
dem_tile_info <- function(xml_file, tile_id) {
  info <- data.frame(tile = tile_id, source_begin = NA_character_,
                     source_end = NA_character_, vertical_datum = NA_character_,
                     stringsAsFactors = FALSE)
  if (!file.exists(xml_file)) return(info)
  doc <- tryCatch(xml2::read_xml(xml_file), error = function(e) NULL)
  if (is.null(doc)) return(info)
  
  # Dates are YYYY or YYYYMMDD; both sort correctly as text
  dates <- xml2::xml_text(xml2::xml_find_all(
    doc, ".//timeperd//begdate | .//timeperd//enddate | .//timeperd//caldate"))
  dates <- sort(dates[grepl("^[0-9]{4}", dates)])
  if (length(dates) > 0) {
    info$source_begin <- dates[1]
    info$source_end   <- dates[length(dates)]
  }
  info$vertical_datum <- xml2::xml_text(xml2::xml_find_first(doc, ".//altsys/altdatum"))
  info
}

get_dem <- function(watershed_file, buffer_m = 1000) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  
  # Buffer the watershed so later terrain calculations have data past the edge.
  # Buffering is done in meters (EPSG:5070), then converted back to lat/long.
  aoi <- sf::st_buffer(sf::st_transform(boundary, 5070), buffer_m)
  bb  <- sf::st_bbox(sf::st_transform(aoi, 4269))
  
  # Work out which 1-degree tiles the buffered area touches
  lats <- seq(ceiling(bb[["ymin"]]), ceiling(bb[["ymax"]]))
  lons <- seq(ceiling(-bb[["xmax"]]), ceiling(-bb[["xmin"]]))
  tiles <- expand.grid(lat = lats, lon = lons)
  tile_ids <- sprintf("n%02dw%03d", tiles$lat, tiles$lon)
  
  base <- "https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/13/TIFF/current"
  urls <- sprintf("%s/%s/USGS_13_%s.tif", base, tile_ids, tile_ids)
  
  # Read only the needed area of each tile straight from the server
  pieces <- lapply(urls, function(u) {
    r <- terra::rast(paste0("/vsicurl/", u))
    terra::crop(r, terra::project(terra::vect(aoi), terra::crs(r)))
  })
  dem <- if (length(pieces) == 1) pieces[[1]] else terra::merge(terra::sprc(pieces))
  names(dem) <- "elevation_m"
  
  out_dir <- "1_input/dem"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("usgs_3dep_13_huc12_", huc, ".tif"))
  terra::writeRaster(dem, out_file, overwrite = TRUE)
  
  # Save the provider's metadata for each tile. A failed metadata download
  # gives a warning rather than stopping the pipeline.
  meta_dir <- "1_input/source_metadata/dem"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  xml_files <- file.path(meta_dir, paste0("USGS_13_", tile_ids, ".xml"))
  for (i in seq_along(tile_ids)) {
    xml_url <- sub("\\.tif$", ".xml", urls[i])
    tryCatch(
      utils::download.file(xml_url, xml_files[i], mode = "wb", quiet = TRUE),
      error = function(e) warning("Could not download metadata: ", xml_url)
    )
  }
  
  # Source dates and vertical datum per tile
  info <- do.call(rbind, Map(dem_tile_info, xml_files, tile_ids))
  rownames(info) <- NULL
  utils::write.csv(info, file.path(meta_dir, paste0("dem_tiles_", huc, ".csv")),
                   row.names = FALSE)
  dts    <- sort(stats::na.omit(c(info$source_begin, info$source_end)))
  datums <- unique(stats::na.omit(info$vertical_datum))
  dates_txt <- if (length(dts) > 0) paste(dts[1], "to", dts[length(dts)]) else
    "not found in tile metadata"
  datum_txt <- if (length(datums) > 0) paste(datums, collapse = ", ") else
    "not found in tile metadata"
  
  log_retrieval(
    layer   = "dem",
    source  = "USGS 3DEP 1/3 arc-second seamless DEM (current), read via GDAL /vsicurl/",
    url     = paste(urls, collapse = "; "),
    version = paste0("3DEP current tiles: ", paste(tile_ids, collapse = ", "),
                     "; source dates ", dates_txt, " (range across all source projects",
                     " in the tiles; see dem_tiles_", huc, ".csv)",
                     "; vertical datum ", datum_txt,
                     "; cropped to watershed + ", buffer_m, " m buffer"),
    file    = out_file
  )
  out_file
}
```

</details>

<details>

<summary>

Streams: <code>get_streams()</code>
</summary>

``` r
get_streams <- function(watershed_file, tiles = 2, attempts = 4, wait_s = 15,
                        refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  service_url <- "https://hydro.nationalmap.gov/arcgis/rest/services/NHDPlus_HR/MapServer"
  out_dir  <- "1_input/streams"
  out_file <- file.path(out_dir, paste0("nhdplushr_flowlines_huc12_", huc, ".gpkg"))
  
  # Reuse an earlier download of this watershed's streams. Raw files are never
  # edited, so an existing file is as valid as a new download, and reusing it
  # avoids depending on the web service. Its original download is already in
  # the retrieval log. To force a fresh download, delete the file or set
  # refresh = TRUE.
  if (file.exists(out_file) && !refresh) {
    message("Using existing stream download: ", out_file)
    return(out_file)
  }
  
  # Is the service up at all?
  service_ok <- tryCatch({
    readLines(paste0(service_url, "?f=json"), n = 1, warn = FALSE)
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
  if (!service_ok) {
    stop("The USGS NHDPlus HR web service is not responding (", service_url, "). ",
         "This is a service outage, not a problem with HUC12 ", huc, ". ",
         "Wait, then run tar_make() again; finished steps will be skipped.")
  }
  
  # Tiles covering the watershed (only those that touch it)
  cells <- sf::st_make_grid(boundary, n = c(tiles, tiles))
  cells <- cells[lengths(sf::st_intersects(cells, boundary)) > 0]
  
  # Query each tile, retrying with a growing pause
  parts <- lapply(seq_along(cells), function(i) {
    for (a in seq_len(attempts)) {
      # A failed request can either return nothing or raise an error inside
      # nhdplusTools (e.g. "subscript out of bounds"); treat both as a failed try
      p <- tryCatch(
        suppressWarnings(
          nhdplusTools::get_nhdphr(AOI = cells[i], type = "networknhdflowline")),
        error = function(e) NULL)
      if (!is.null(p) && nrow(p) > 0) return(p)
      if (a < attempts) Sys.sleep(wait_s * a)
    }
    NULL
  })
  
  failed <- which(vapply(parts, is.null, logical(1)))
  if (length(failed) > 0) {
    stop("NHDPlus HR did not return flowlines for ", length(failed), " of ",
         length(cells), " tiles of HUC12 ", huc, " after ", attempts, " attempts each. ",
         "The service is most likely timing out (it reports timeouts the same way ",
         "as an area with no streams). Wait, then run tar_make() again.")
  }
  
  # Combine, remove duplicates, keep flowlines that touch the watershed
  flowlines <- do.call(rbind, parts)
  flowlines <- flowlines[!duplicated(flowlines$nhdplusid), ]
  flowlines <- sf::st_filter(flowlines, sf::st_transform(boundary, sf::st_crs(flowlines)))
  
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(flowlines, out_file, delete_dsn = TRUE, quiet = TRUE)
  
  # Save the web service's description as source metadata. A failed
  # download gives a warning rather than stopping the pipeline.
  meta_dir <- "1_input/source_metadata/streams"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  tryCatch(
    utils::download.file(paste0(service_url, "?f=pjson"),
                         file.path(meta_dir, "nhdplushr_mapserver.json"),
                         mode = "wb", quiet = TRUE),
    error = function(e) warning("Could not download metadata: ", service_url)
  )
  
  log_retrieval(
    layer   = "streams",
    source  = "USGS NHDPlus HR network flowlines via nhdplusTools::get_nhdphr(), queried in tiles",
    url     = service_url,
    version = paste0(nrow(flowlines), " flowlines from ", length(cells), " tiles; nhdplusTools ",
                     utils::packageVersion("nhdplusTools")),
    file    = out_file
  )
  out_file
}
```

</details>

<details>

<summary>

Soils: <code>get_soils()</code> and <code>check_sda()</code>
</summary>

``` r
# Stop with a clear message when Soil Data Access returns something other
# than a table (an error object or NA), which happens during service
# outages. Without this, the failure shows up later as a cryptic error.
check_sda <- function(x, what, huc) {
  if (!is.data.frame(x)) {
    msg <- if (inherits(x, "error")) conditionMessage(x) else
      paste("returned", paste(class(x), collapse = "/"))
    stop("NRCS Soil Data Access did not return ", what, " for HUC12 ", huc, " (", msg,
         "). This is most likely a service outage, not a problem with the watershed. ",
         "Wait, then run tar_make() again; finished steps will be skipped.")
  }
  x
}

get_soils <- function(watershed_file) {
  ws  <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), 4326)
  huc <- ws$huc12[1]
  
  polys <- tryCatch(
    soilDB::SDA_spatialQuery(ws, what = "mupolygon", geomIntersection = FALSE),
    error = function(e) e)
  if (is.null(polys) || (is.data.frame(polys) && nrow(polys) == 0)) {
    stop("No SSURGO map units returned for HUC12 ", huc, ". Either SSURGO has no ",
         "coverage here or Soil Data Access returned nothing; if the watershed ",
         "worked before, wait and run tar_make() again.")
  }
  polys <- check_sda(polys, "soil map unit polygons", huc)
  keys <- paste(unique(polys$mukey), collapse = ",")
  
  horizons <- soilDB::SDA_query(paste0(
    "SELECT c.mukey, c.cokey, c.compname, c.compkind, c.comppct_r, c.majcompflag,
            h.hzname, h.hzdept_r, h.hzdepb_r, h.kwfact, h.kffact
     FROM component c LEFT JOIN chorizon h ON c.cokey = h.cokey
     WHERE c.mukey IN (", keys, ")
     ORDER BY c.mukey, c.comppct_r DESC, h.hzdept_r"))
  horizons <- check_sda(horizons, "component and horizon records", huc)
  
  surveys <- soilDB::SDA_query(paste0(
    "SELECT DISTINCT l.areasymbol, l.areaname, s.saverest
     FROM mapunit m
     INNER JOIN legend l ON m.lkey = l.lkey
     INNER JOIN sacatalog s ON l.areasymbol = s.areasymbol
     WHERE m.mukey IN (", keys, ")"))
  surveys <- check_sda(surveys, "survey area records", huc)
  
  mapunits <- soilDB::SDA_query(paste0(
    "SELECT mukey, musym, muname, mukind FROM mapunit WHERE mukey IN (", keys, ")"))
  mapunits <- check_sda(mapunits, "map unit records", huc)
  
  out_dir <- "1_input/soils"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  poly_file <- file.path(out_dir, paste0("ssurgo_mupolygons_huc12_", huc, ".gpkg"))
  hz_file   <- file.path(out_dir, paste0("ssurgo_horizons_huc12_", huc, ".csv"))
  sf::st_write(polys, poly_file, delete_dsn = TRUE, quiet = TRUE)
  utils::write.csv(horizons, hz_file, row.names = FALSE)
  
  meta_dir <- "1_input/source_metadata/soils"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(surveys, file.path(meta_dir, "ssurgo_survey_areas.csv"), row.names = FALSE)
  utils::write.csv(mapunits, file.path(meta_dir, "ssurgo_mapunits.csv"), row.names = FALSE)
  
  log_retrieval(
    layer   = "soils",
    source  = "NRCS SSURGO via Soil Data Access (soilDB::SDA_spatialQuery, SDA_query)",
    url     = "https://sdmdataaccess.nrcs.usda.gov",
    version = paste0("Survey ", paste(surveys$areasymbol, collapse = ", "),
                     ", version date ", paste(surveys$saverest, collapse = ", "),
                     "; soilDB ", utils::packageVersion("soilDB")),
    file    = paste(poly_file, hz_file, sep = "; ")
  )
  c(poly_file, hz_file)
}
```

</details>

<details>

<summary>

Rainfall intensity: <code>get_precip()</code>
</summary>

``` r
# Read a URL, retrying after pauses if the server does not respond.
read_with_retry <- function(url, attempts = 3, wait_s = 20) {
  for (a in seq_len(attempts)) {
    result <- tryCatch(readLines(url, warn = FALSE), error = function(e) e,
                       warning = function(w) w)
    if (is.character(result)) return(result)
    if (a < attempts) Sys.sleep(wait_s * a)
  }
  stop("NOAA's precipitation frequency service is not responding (",
       conditionMessage(result), "). This is a NOAA outage, not a problem with the ",
       "watershed. Wait, then run tar_make() again; finished steps will be skipped.")
}

get_precip <- function(watershed_file, config, volumes_file, refresh = FALSE) {
  ws   <- sf::st_read(watershed_file, quiet = TRUE)
  huc  <- ws$huc12[1]
  ari  <- config$precip$ari_years
  durs <- unlist(config$precip$durations)
  
  meta_dir <- "1_input/source_metadata/precip"
  out_dir  <- "1_input/precip"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  pf_file  <- file.path(meta_dir, paste0("pfds_point_intensity_", huc, ".txt"))
  
  # Point table at the watershed center: reuse if saved, otherwise fetch
  fetched <- FALSE
  if (file.exists(pf_file) && !refresh) {
    pf <- readLines(pf_file, warn = FALSE)
  } else {
    ctr <- sf::st_coordinates(suppressWarnings(sf::st_centroid(sf::st_transform(ws, 4326))))
    pf_url <- paste0("https://hdsc.nws.noaa.gov/cgi-bin/hdsc/new/fe_text_mean.csv?lat=",
                     round(ctr[2], 5), "&lon=", round(ctr[1], 5),
                     "&data=intensity&units=metric&series=pds")
    pf <- read_with_retry(pf_url)
    fetched <- TRUE
  }
  
  version <- grep("NOAA Atlas 14", pf, value = TRUE)[1]
  if (is.na(version)) {
    stop("NOAA Atlas 14 has no coverage at HUC12 ", huc,
         " (for example, Oregon and Washington). See the decision log.")
  }
  if (fetched) writeLines(pf, pf_file)
  
  # Which download folder holds this volume's grids
  vol <- config$precip$volume_prefix
  if (is.null(vol) || vol == "auto") {
    vol_num <- as.integer(sub(".*Volume ([0-9]+).*", "\\1", version))
    volumes <- utils::read.csv(volumes_file, stringsAsFactors = FALSE)
    vol <- volumes$folder[volumes$volume == vol_num]
    if (length(vol) != 1) {
      stop("Atlas 14 Volume ", vol_num, " is not in ", volumes_file,
           ". Add its download folder after checking it on the NOAA site.")
    }
  }
  base <- paste0("https://hdsc.nws.noaa.gov/pub/hdsc/data/", vol)
  
  # Grid zips can be large, so allow more time than R's 60-second default
  old <- options(timeout = max(600, getOption("timeout")))
  on.exit(options(old))
  
  downloaded <- FALSE
  files <- vapply(durs, function(d) {
    name <- sprintf("%s%syr%sa.zip", vol, ari, d)
    dest <- file.path(out_dir, name)
    if (!file.exists(dest) || refresh) {
      utils::download.file(paste0(base, "/", name), dest, mode = "wb", quiet = TRUE)
      downloaded <<- TRUE
    }
    dest
  }, character(1))
  
  # Log only when something was actually downloaded
  if (fetched || downloaded) {
    log_retrieval(
      layer   = "precip",
      source  = "NOAA Atlas 14 precipitation frequency grids, partial duration series (PFDS)",
      url     = paste(paste0(base, "/", basename(files)), collapse = "; "),
      version = paste0(version, " (folder ", vol, "); ", ari, "-year ARI; durations ",
                       paste(durs, collapse = ", ")),
      file    = paste(c(files, pf_file), collapse = "; ")
    )
  } else {
    message("Using existing precipitation downloads for HUC12 ", huc)
  }
  unname(files)
}
```

</details>

<details>

<summary>

Forest structure: <code>get_forest()</code>
</summary>

``` r
get_forest <- function(watershed_file, config, refresh = FALSE) {
  ws       <- sf::st_read(watershed_file, quiet = TRUE)
  huc      <- ws$huc12[1]
  products <- unlist(config$forest$products)
  
  out_dir  <- "1_input/forest"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("landfire_", paste(products, collapse = "_"),
                                        "_huc12_", huc, ".zip"))
  
  if (file.exists(out_file) && !refresh) {
    message("Using existing LANDFIRE download: ", out_file)
    return(out_file)
  }
  
  aoi  <- rlandfire::getAOI(sf::st_transform(ws, config$crs), extend = 1000)
  resp <- rlandfire::landfireAPIv2(products   = products,
                                   aoi        = aoi,
                                   email      = config$forest$email,
                                   projection = config$crs,
                                   path       = tempfile(fileext = ".zip"))
  if (is.null(resp$path) || !file.exists(resp$path)) {
    stop("The LANDFIRE request for HUC12 ", huc, " did not return a file. ",
         "The LANDFIRE Product Service may be busy or down; wait and run tar_make() again.")
  }
  file.copy(resp$path, out_file, overwrite = TRUE)
  
  # Record of the request (LANDFIRE's own product metadata is online)
  meta_dir <- "1_input/source_metadata/forest"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  writeLines(c(
    paste("Products:", paste(products, collapse = ", ")),
    paste("AOI (lon/lat):", paste(aoi, collapse = ", ")),
    paste("Projection requested: EPSG", config$crs),
    paste("Requested:", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
    paste("Files in zip:", paste(utils::unzip(out_file, list = TRUE)$Name, collapse = ", "))
  ), file.path(meta_dir, paste0("landfire_request_", huc, ".txt")))
  
  log_retrieval(
    layer   = "forest",
    source  = "LANDFIRE Product Service v2 via rlandfire::landfireAPIv2()",
    url     = "https://lfps.usgs.gov",
    version = paste0(paste(products, collapse = ", "), "; rlandfire ",
                     utils::packageVersion("rlandfire")),
    file    = out_file
  )
  out_file
}
```

</details>

<details>

<summary>

Disturbance history: <code>get_disturbance()</code>
</summary>

``` r
# Year-to-product table: product names come from the protocol file
# 2_protocol/landfire_dist_products.csv (verified against LANDFIRE's product
# table), and each year's attribute table is matched by year from the
# attribute-table download. The attribute file names do not always match
# the product names (2008 is LF2010_Dist08 in the tables but LF2008_Dist08
# in the product service), so they are not used for product names.
dist_products <- function(tables_zip, products_file) {
  prods <- utils::read.csv(products_file, stringsAsFactors = FALSE)
  names <- basename(utils::unzip(tables_zip, list = TRUE)$Name)
  m <- regmatches(names, regexec("^LF[0-9]{4}_Dist([0-9]{2})_([0-9]{8})\\.csv$", names))
  m <- m[lengths(m) == 3]
  tabs <- data.frame(
    csv        = vapply(m, `[`, "", 1),
    yy         = as.integer(vapply(m, `[`, "", 2)),
    table_date = vapply(m, `[`, "", 3),
    stringsAsFactors = FALSE
  )
  tabs$year <- ifelse(tabs$yy >= 90, 1900 + tabs$yy, 2000 + tabs$yy)
  # If a year has more than one table version, keep the newest
  tabs <- tabs[order(tabs$year, tabs$table_date), ]
  tabs <- tabs[!duplicated(tabs$year, fromLast = TRUE), c("year", "table_date", "csv")]
  merge(prods[, c("year", "product")], tabs, by = "year", all.x = TRUE)
}

get_disturbance <- function(watershed_file, config, products_file,
                            refresh = FALSE, batch_size = 10) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  cfg <- config$disturbance
  years <- seq(cfg$start_year, cfg$end_year)
  
  out_dir <- "1_input/disturbance"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  
  # Attribute tables (all years); shared by every watershed
  tables_zip <- file.path(out_dir, "landfire_DistCSV_AllYears.zip")
  if (!file.exists(tables_zip) || refresh) {
    old <- options(timeout = max(600, getOption("timeout")))
    on.exit(options(old), add = TRUE)
    utils::download.file(cfg$tables_url, tables_zip, mode = "wb", quiet = TRUE)
  }
  prods <- dist_products(tables_zip, products_file)
  missing <- setdiff(years, prods$year[!is.na(prods$csv)])
  if (length(missing) > 0) {
    stop("No LANDFIRE Annual Disturbance product or attribute table for year(s) ",
         paste(missing, collapse = ", "), ". Add the year to ", products_file,
         " (after checking the product name in LANDFIRE's product table), or adjust ",
         "start_year or end_year in the config.")
  }
  prods <- prods[prods$year %in% years, ]
  
  # Request in batches
  batches <- split(prods, ceiling(seq_len(nrow(prods)) / batch_size))
  aoi <- NULL
  downloaded <- FALSE
  files <- vapply(batches, function(b) {
    f <- file.path(out_dir, sprintf("landfire_dist_%d_%d_huc12_%s.zip",
                                    min(b$year), max(b$year), huc))
    if (file.exists(f) && !refresh) return(f)
    if (is.null(aoi)) aoi <<- rlandfire::getAOI(sf::st_transform(ws, config$crs), extend = 1000)
    resp <- rlandfire::landfireAPIv2(products = b$product, aoi = aoi,
                                     email = config$forest$email, projection = config$crs,
                                     path = tempfile(fileext = ".zip"))
    if (is.null(resp$path) || !file.exists(resp$path)) {
      stop("The LANDFIRE disturbance request for ", min(b$year), "-", max(b$year),
           " did not return a file. The LANDFIRE Product Service may be busy or down; ",
           "wait and run tar_make() again.")
    }
    file.copy(resp$path, f, overwrite = TRUE)
    downloaded <<- TRUE
    f
  }, character(1))
  files <- unname(files)
  
  meta_dir <- "1_input/source_metadata/disturbance"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(prods, file.path(meta_dir, paste0("dist_products_", huc, ".csv")), row.names = FALSE)
  
  if (downloaded) {
    log_retrieval(
      layer   = "disturbance",
      source  = "LANDFIRE Annual Disturbance (final) via rlandfire::landfireAPIv2(); attribute tables from landfire.gov",
      url     = paste("https://lfps.usgs.gov;", cfg$tables_url),
      version = paste0(min(years), "-", max(years), "; products ",
                       paste(prods$product, collapse = ", "), "; attribute tables dated ",
                       paste(unique(prods$table_date), collapse = ", "),
                       "; rlandfire ", utils::packageVersion("rlandfire")),
      file    = paste(c(files, tables_zip), collapse = "; ")
    )
  } else {
    message("Using existing LANDFIRE disturbance downloads for HUC12 ", huc)
  }
  # Disturbance zips first (the catalog describes the first file), tables last
  c(files, tables_zip)
}
```

</details>

<details>

<summary>

Roads: <code>get_roads()</code>
</summary>

``` r
get_roads <- function(watershed_file, attempts = 3, wait_s = 15, page_size = 2000,
                      refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  layer_url <- "https://apps.fs.usda.gov/arcx/rest/services/EDW/EDW_RoadBasic_01/MapServer/0"
  out_dir  <- "1_input/roads"
  out_file <- file.path(out_dir, paste0("usfs_nfs_roads_huc12_", huc, ".gpkg"))
  
  if (file.exists(out_file) && !refresh) {
    message("Using existing road download: ", out_file)
    return(out_file)
  }
  
  # Is the service up at all?
  service_ok <- tryCatch({
    readLines(paste0(layer_url, "?f=json"), n = 1, warn = FALSE)
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
  if (!service_ok) {
    stop("The USFS road map service is not responding (", layer_url, "). ",
         "This is a service outage, not a problem with HUC12 ", huc, ". ",
         "Wait, then run tar_make() again; finished steps will be skipped.")
  }
  
  # Fields requested: every attribute except internal IDs and the service's
  # own geometry-length field. Numeric fields are listed separately so an
  # empty result still has the right column types.
  num_fields <- c("bmp", "emp", "seg_length", "gis_miles")
  chr_fields <- c("rte_cn", "id", "name", "symbol_code", "symbol_name", "jurisdiction",
                  "system", "route_status", "oper_maint_level", "objective_maint_level",
                  "functional_class", "surface_type", "lanes", "primary_maintainer",
                  "county", "congressional_district", "admin_org", "service_life",
                  "level_of_service", "pfsr_classification", "managing_org", "loc_error",
                  "openforuseto")
  fields <- c(chr_fields, num_fields)
  
  # Query by the watershed's bounding box; segments outside the watershed
  # itself are dropped below
  bb <- sf::st_bbox(sf::st_transform(boundary, 4269))
  
  # One page of results (the service returns at most 2,000 features per
  # request). Returns an sf object, or NULL when the page is empty.
  query_page <- function(offset) {
    params <- c(
      where             = "1=1",
      geometry          = paste(bb[["xmin"]], bb[["ymin"]], bb[["xmax"]], bb[["ymax"]],
                                sep = ","),
      geometryType      = "esriGeometryEnvelope",
      inSR              = "4269",
      spatialRel        = "esriSpatialRelIntersects",
      outFields         = paste(fields, collapse = ","),
      outSR             = "4269",
      orderByFields     = "objectid",
      resultOffset      = as.character(offset),
      resultRecordCount = as.character(page_size),
      f                 = "geojson"
    )
    url <- paste0(layer_url, "/query?",
                  paste0(names(params), "=",
                         vapply(params, utils::URLencode, character(1), reserved = TRUE),
                         collapse = "&"))
    tmp <- tempfile(fileext = ".geojson")
    for (a in seq_len(attempts)) {
      ok <- tryCatch({
        utils::download.file(url, tmp, mode = "wb", quiet = TRUE)
        # The service reports problems as JSON with an "error" member
        !grepl('^\\s*\\{\\s*"error"', paste(readLines(tmp, n = 5, warn = FALSE),
                                            collapse = ""))
      }, error = function(e) FALSE, warning = function(w) FALSE)
      if (ok) break
      if (a < attempts) Sys.sleep(wait_s * a)
    }
    if (!ok) {
      stop("The USFS road service did not return roads for HUC12 ", huc,
           " after ", attempts, " tries. This is most likely a service problem; ",
           "wait, then run tar_make() again.")
    }
    txt <- paste(readLines(tmp, warn = FALSE), collapse = "")
    if (grepl('"features"\\s*:\\s*\\[\\s*\\]', txt)) return(NULL)
    sf::st_read(tmp, quiet = TRUE)
  }
  
  parts  <- list()
  offset <- 0
  repeat {
    p <- query_page(offset)
    if (is.null(p)) break
    parts[[length(parts) + 1]] <- p
    if (nrow(p) < page_size) break
    offset <- offset + page_size
  }
  
  if (length(parts) == 0) {
    # No National Forest System roads here: write an empty layer with the
    # same columns, so later steps work the same way
    cols  <- lapply(fields, function(f) if (f %in% num_fields) numeric(0) else character(0))
    names(cols) <- fields
    roads <- sf::st_sf(as.data.frame(cols, stringsAsFactors = FALSE),
                       geometry = sf::st_sfc(crs = 4269))
  } else {
    roads <- do.call(rbind, parts)
    # GeoJSON is always read as WGS84, but the coordinates were requested in
    # NAD83 (outSR = 4269), so relabel them rather than transform them
    roads <- suppressWarnings(sf::st_set_crs(roads, 4269))
    # Keep segments that touch the watershed itself, not just its bounding box
    ws4269 <- sf::st_transform(sf::st_geometry(boundary), 4269)
    roads  <- roads[lengths(sf::st_intersects(roads, ws4269)) > 0, ]
  }
  
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(roads, out_file, delete_dsn = TRUE, quiet = TRUE)
  
  # Save the provider's metadata: the layer description and metadata record
  # from the service, and the national FGDC metadata record it links to. A failed metadata download
  # gives a warning rather than stopping the pipeline.
  meta_dir <- "1_input/source_metadata/roads"
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  meta <- c(
    "usfs_roads_layer0.json"         = paste0(layer_url, "?f=pjson"),
    "usfs_roads_layer0_metadata.xml" = paste0(layer_url, "/metadata"),
    "S_USA.RoadCore_FS.xml"          = "https://data.fs.usda.gov/geodata/edw/edw_resources/meta/S_USA.RoadCore_FS.xml"
  )
  for (f in names(meta)) {
    tryCatch(
      utils::download.file(meta[[f]], file.path(meta_dir, f), mode = "wb", quiet = TRUE),
      error = function(e) warning("Could not download road metadata: ", meta[[f]])
    )
  }
  
  log_retrieval(
    layer   = "roads",
    source  = "USFS National Forest System Roads (EDW_RoadBasic_01 map service, layer 0)",
    url     = layer_url,
    version = paste0("EDW road data, updated daily from national forest databases; ",
                     nrow(roads), " segments touching the watershed"),
    file    = out_file
  )
  out_file
}
```

</details>

### Stage 1 results for this watershed

The retrieval log, one row per download:

``` r
log <- read.csv("1_input/retrieval_log.csv", stringsAsFactors = FALSE)
log_view <- data.frame(layer     = log$layer,
                       retrieved = log$retrieved,
                       version   = short(log$version, 70),
                       md5       = short(log$md5, 8))
knitr::kable(log_view)
```

| layer | retrieved | version | md5 |
|:---|:---|:---|:---|
| streams | 2026-10-12 17:13:48 MDT | 135 flowlines from 4 tiles; nhdplusTools 1.5.2 | not recorded |
| forest | 2026-10-14 21:17:09 MDT | LF2024_CC, LF2024_CH; rlandfire 2.0.2 | not recorded |
| disturbance | 2026-10-14 22:05:11 MDT | 1999-2025; products LF2001_Dist99, LF2001_Dist00, LF2001_Dist01, LF200… | not recorded |
| watershed_boundary | 2026-10-21 23:38:13 MDT | WBD record load date 2024-08-15; nhdplusTools 1.5.2 | 7459bd2c… |
| roads | 2026-11-11 20:42:58 MST | EDW road data, updated daily from national forest databases; 22 segmen… | 1317b574… |
| dem | 2026-11-11 20:43:08 MST | 3DEP current tiles: n47w111, n48w111, n47w112, n48w112; source dates 1… | ff9a9b65… |
| soils | 2026-11-11 20:43:13 MST | Survey MT632, version date 9/5/2026 2:51:43 PM; soilDB 2.9.2 | 35cc861f… |
| precip | 2026-11-11 21:44:33 MST | NOAA Atlas 14 Volume 12 Version 2 (folder inw); 2-year ARI; durations … | 69e13865… |

The checksum makes it possible to confirm that a raw file is still
exactly what was downloaded. Here the DEM file on disk is checked
against its logged checksum:

``` r
dem_raw <- tar_read(dem_file)
logged  <- utils::tail(log$md5[log$layer == "dem"], 1)
now     <- unname(tools::md5sum(dem_raw))
data.frame(file = basename(dem_raw), logged = logged, on_disk = now,
           unchanged = identical(logged, now))
```

                                     file                           logged
    1 usgs_3dep_13_huc12_100301030801.tif ff9a9b6500ed4f668e50ff54f1f84f01
                               on_disk unchanged
    1 ff9a9b6500ed4f668e50ff54f1f84f01      TRUE

The 3DEP tiles behind the DEM, with source dates and vertical datum read
from each tile’s metadata. The seamless DEM mixes surveys from different
years, so a tile’s date range does not say when a given cell was
surveyed (decision log entry 46):

``` r
tiles <- file.path("1_input", "source_metadata", "dem",
                   paste0("dem_tiles_", config$study_area$huc12, ".csv"))
knitr::kable(read.csv(tiles))
```

| tile    | source_begin | source_end | vertical_datum                        |
|:--------|-------------:|-----------:|:--------------------------------------|
| n47w111 |     19580101 |   20221007 | North American Vertical Datum of 1988 |
| n48w111 |     19520101 |   20221007 | North American Vertical Datum of 1988 |
| n47w112 |     19780101 |   20221007 | North American Vertical Datum of 1988 |
| n48w112 |     19520101 |   20221007 | North American Vertical Datum of 1988 |

## Stage 2: Spatial harmonization

Every raster layer is put onto one template grid built from the
watershed: the output CRS, the configured cell size, and edges snapped
to whole multiples of the cell size, so grids for different watersheds
line up cell for cell. Continuous values (elevation, rainfall) are
resampled bilinearly; classed values (LANDFIRE) use nearest neighbor.
Vector layers are reprojected and clipped to the watershed and written
to `3_incremental/clipped/` for attribute harmonization.

``` r
# Read the watershed boundary in the output CRS.
read_watershed <- function(watershed_file, config) {
  sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), config$crs)
}

# Build the common grid ("template") that every raster is aligned to.
# The extent is the watershed's bounding box, snapped outward to whole
# multiples of the cell size. Snapping means grids for different
# watersheds line up cell-for-cell with each other.
make_template <- function(ws, config) {
  res <- config$resolution_m
  bb  <- sf::st_bbox(ws)
  terra::rast(
    xmin = floor(bb[["xmin"]] / res) * res,
    xmax = ceiling(bb[["xmax"]] / res) * res,
    ymin = floor(bb[["ymin"]] / res) * res,
    ymax = ceiling(bb[["ymax"]] / res) * res,
    resolution = res,
    crs = paste0("EPSG:", config$crs)
  )
}

# DEM: reproject onto the template with bilinear resampling (elevation is
# continuous), then mask to the watershed. Written as a cloud-optimized
# GeoTIFF with -9999 as the NoData value.
harmonize_dem <- function(dem_file, watershed_file, config) {
  ws       <- read_watershed(watershed_file, config)
  huc      <- ws$huc12[1]
  template <- make_template(ws, config)
  
  dem      <- terra::rast(dem_file)
  dem_proj <- terra::project(dem, template, method = "bilinear")
  
  inc_dir <- "3_incremental/reprojected"
  dir.create(inc_dir, recursive = TRUE, showWarnings = FALSE)
  terra::writeRaster(dem_proj, file.path(inc_dir, paste0("dem_", huc, ".tif")),
                     overwrite = TRUE)
  
  dem_final <- terra::mask(dem_proj, terra::vect(ws))
  names(dem_final) <- "elevation_m"
  
  out_dir <- "4_product/data"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("dem_", huc, "_", config$resolution_m, "m.tif"))
  terra::writeRaster(dem_final, out_file, filetype = "COG", datatype = "FLT4S",
                     NAflag = -9999, overwrite = TRUE)
  out_file
}
```

The spatial harmonization for each of the other layers:

<details>

<summary>

Watershed boundary, streams, and roads:
<code>harmonize_watershed()</code>, <code>harmonize_streams()</code>,
<code>harmonize_roads()</code>
</summary>

``` r
# Watershed boundary: reproject to the output CRS.
harmonize_watershed <- function(watershed_file, config) {
  ws  <- read_watershed(watershed_file, config)
  huc <- ws$huc12[1]
  
  out_dir <- "3_incremental/clipped"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("watershed_", huc, ".gpkg"))
  sf::st_write(ws, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}

# Streams: reproject to the output CRS and clip to the watershed.
harmonize_streams <- function(streams_file, watershed_file, config) {
  ws      <- read_watershed(watershed_file, config)
  huc     <- ws$huc12[1]
  streams <- sf::st_transform(sf::st_read(streams_file, quiet = TRUE), config$crs)
  
  # Clip with the boundary geometry only, so no watershed attributes are
  # added to the stream table
  streams_clip <- suppressWarnings(sf::st_intersection(streams, sf::st_geometry(ws)))
  
  out_dir <- "3_incremental/clipped"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("streams_", huc, ".gpkg"))
  sf::st_write(streams_clip, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}

# Roads: reproject to the output CRS and clip to the watershed, the same way
# as streams. Attributes such as GIS length describe the whole road segment,
# not the clipped piece.
harmonize_roads <- function(roads_file, watershed_file, config) {
  ws    <- read_watershed(watershed_file, config)
  huc   <- ws$huc12[1]
  roads <- sf::st_transform(sf::st_read(roads_file, quiet = TRUE), config$crs)
  
  roads_clip <- suppressWarnings(sf::st_intersection(roads, sf::st_geometry(ws)))
  
  out_dir <- "3_incremental/clipped"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("roads_", huc, ".gpkg"))
  sf::st_write(roads_clip, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}
```

</details>

<details>

<summary>

Soils: <code>harmonize_soils()</code>
</summary>

``` r
# K value of the first horizon (by depth) that has one.
first_k <- function(k, depth) {
  v <- k[order(depth)]
  v <- v[!is.na(v)]
  if (length(v) > 0) v[1] else NA_real_
}

# Weighted mean of x by w, using only non-missing x.
weighted_k <- function(x, w) {
  has <- !is.na(x)
  if (any(has)) sum(x[has] * w[has]) / sum(w[has]) else NA_real_
}

harmonize_soils <- function(soils_files, watershed_file, config) {
  polys <- sf::st_read(soils_files[1], quiet = TRUE)
  hz    <- utils::read.csv(soils_files[2],
                           colClasses = c(mukey = "character", cokey = "character"))
  hz$kwfact <- suppressWarnings(as.numeric(hz$kwfact))
  hz$kffact <- suppressWarnings(as.numeric(hz$kffact))
  
  # Step 1: one K value per component
  comp <- do.call(rbind, lapply(split(hz, hz$cokey), function(d) {
    data.frame(mukey     = d$mukey[1],
               comppct_r = d$comppct_r[1],
               kw        = first_k(d$kwfact, d$hzdept_r),
               kf        = first_k(d$kffact, d$hzdept_r))
  }))
  
  # Steps 2 and 3: one row per map unit
  mu <- do.call(rbind, lapply(split(comp, comp$mukey), function(d) {
    data.frame(mukey    = d$mukey[1],
               k_whole  = weighted_k(d$kw, d$comppct_r),
               k_fine   = weighted_k(d$kf, d$comppct_r),
               pct_no_k = 100 * sum(d$comppct_r[is.na(d$kw)]) / sum(d$comppct_r))
  }))
  
  polys$mukey <- as.character(polys$mukey)
  polys <- merge(polys, mu, by = "mukey", all.x = TRUE)
  
  # Rasterize onto the common grid and mask to the watershed
  ws       <- read_watershed(watershed_file, config)
  huc      <- ws$huc12[1]
  template <- make_template(ws, config)
  pv       <- terra::vect(sf::st_transform(polys, config$crs))
  
  out_dir <- "4_product/data"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  layers <- c(soil_kw = "k_whole", soil_kf = "k_fine", soil_pct_no_k = "pct_no_k")
  
  files <- vapply(names(layers), function(nm) {
    r <- terra::rasterize(pv, template, field = layers[[nm]])
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- nm
    f <- file.path(out_dir, paste0(nm, "_", huc, "_", config$resolution_m, "m.tif"))
    terra::writeRaster(r, f, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    f
  }, character(1))
  
  mu_file <- file.path(out_dir, paste0("soil_mapunits_", huc, ".csv"))
  utils::write.csv(mu, mu_file, row.names = FALSE)
  
  c(unname(files), mu_file)
}
```

</details>

<details>

<summary>

Rainfall intensity: <code>harmonize_precip()</code>
</summary>

``` r
harmonize_precip <- function(precip_files, watershed_file, crosswalk_file, config) {
  ws       <- read_watershed(watershed_file, config)
  huc      <- ws$huc12[1]
  template <- make_template(ws, config)
  aoi      <- terra::vect(sf::st_buffer(ws, 2000))
  cw       <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  
  out_dir <- "4_product/data"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  
  files <- vapply(precip_files, function(f) {
    layer <- sub("^[a-z]+([0-9]+yr)([0-9]+[mhd])a\\.zip$", "precip_\\1_\\2", basename(f))
    row   <- cw[cw$layer == layer & toupper(cw$keep) == "TRUE", ]
    if (nrow(row) != 1) stop("Expected one crosswalk row for ", layer, ", found ", nrow(row))
    
    asc <- grep("\\.asc$", utils::unzip(f, list = TRUE)$Name, value = TRUE)[1]
    r   <- terra::rast(paste0("/vsizip/", normalizePath(f, winslash = "/"), "/", asc))
    if (terra::crs(r) == "") terra::crs(r) <- "EPSG:4269"
    
    r <- terra::crop(r, terra::project(aoi, terra::crs(r)))
    r <- r * as.numeric(row$multiply_by)
    r <- terra::project(r, template, method = "bilinear")
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- layer
    
    out <- file.path(out_dir, paste0(layer, "_", huc, "_", config$resolution_m, "m.tif"))
    terra::writeRaster(r, out, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    out
  }, character(1))
  unname(files)
}
```

</details>

<details>

<summary>

Forest structure: <code>harmonize_forest()</code>
</summary>

``` r
harmonize_forest <- function(forest_file, watershed_file, crosswalk_file, config) {
  ws       <- read_watershed(watershed_file, config)
  huc      <- ws$huc12[1]
  template <- make_template(ws, config)
  cw       <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  rows     <- cw[cw$layer %in% c("forest_cc", "forest_ch") & toupper(cw$keep) == "TRUE", ]
  
  tif <- grep("\\.tif$", utils::unzip(forest_file, list = TRUE)$Name, value = TRUE)[1]
  r   <- terra::rast(paste0("/vsizip/", normalizePath(forest_file, winslash = "/"), "/", tif))
  
  out_dir <- "4_product/data"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  
  files <- vapply(seq_len(nrow(rows)), function(i) {
    row  <- rows[i, ]
    band <- grep(paste0("_", row$source_attribute, "_"), names(r), value = TRUE)
    if (length(band) != 1) {
      stop("Expected one LANDFIRE band matching '", row$source_attribute, "', found: ",
           paste(names(r), collapse = ", "))
    }
    x <- r[[band]]
    if (!is.na(row$multiply_by)) x <- x * as.numeric(row$multiply_by)
    x <- terra::project(x, template, method = "near")
    x <- terra::mask(x, terra::vect(ws))
    names(x) <- row$layer
    out <- file.path(out_dir, paste0(row$layer, "_", huc, "_", config$resolution_m, "m.tif"))
    terra::writeRaster(x, out, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    out
  }, character(1))
  unname(files)
}
```

</details>

<details>

<summary>

Disturbance history: <code>harmonize_disturbance()</code> and
<code>severity_rank()</code>
</summary>

``` r
# Severity text to rank. Mixed labels take their first word
# ("Low-Medium" -> 1, "Moderate-High" -> 2); "Unburned/Low" -> 1. Some
# LANDFIRE years label the middle class Medium and others Moderate; both rank 2.
# Any other label ("No Severity", "Increased Green", blank) ranks 0, so a
# disturbance without a severity class still replaces an older severity
# and dist_last_severity always describes the most recent disturbance.
severity_rank <- function(s) {
  s <- tolower(trimws(s))
  ifelse(grepl("^high", s), 3L,
         ifelse(grepl("^medium|^moderate", s), 2L,
                ifelse(grepl("^low|^unburned", s), 1L, 0L)))
}

harmonize_disturbance <- function(dist_files, watershed_file, groups_file,
                                  products_file, config) {
  ws       <- read_watershed(watershed_file, config)
  huc      <- ws$huc12[1]
  template <- make_template(ws, config)
  groups   <- utils::read.csv(groups_file, stringsAsFactors = FALSE)
  group_id <- c(harvest = 1L, fire = 2L, insect = 3L, other = 4L)
  
  tables_zip <- dist_files[length(dist_files)]
  dist_zips  <- dist_files[-length(dist_files)]
  prods      <- dist_products(tables_zip, products_file)
  tdir       <- tempfile(); utils::unzip(tables_zip, exdir = tdir)
  
  # All bands from all batches, one per year, sorted by year
  bands <- do.call(c, lapply(dist_zips, function(z) {
    tif <- grep("\\.tif$", utils::unzip(z, list = TRUE)$Name, value = TRUE)[1]
    terra::rast(paste0("/vsizip/", normalizePath(z, winslash = "/"), "/", tif))
  }))
  band_product <- sub("_CONUS$|_AK$|_HI$", "", names(bands))
  band_year    <- prods$year[match(band_product, prods$product)]
  if (anyNA(band_year)) stop("Could not match LANDFIRE bands to years: ",
                             paste(names(bands)[is.na(band_year)], collapse = ", "))
  bands <- bands[[order(band_year)]]; band_product <- band_product[order(band_year)]
  band_year <- sort(band_year)
  
  last <- list(harvest = NULL, fire = NULL, insect = NULL, severity = NULL)
  count <- NULL
  unknown_types <- character(0)
  codes <- vector("list", length(band_year))
  
  for (i in seq_along(band_year)) {
    y   <- band_year[i]
    csv <- prods$csv[prods$product == band_product[i]]
    csv_path <- list.files(tdir, pattern = paste0("^", csv, "$"), recursive = TRUE,
                           full.names = TRUE)[1]
    tab <- utils::read.csv(csv_path, stringsAsFactors = FALSE)
    tab <- tab[tab$VALUE > 0, ]
    grp <- groups$group[match(tab$DIST_TYPE, groups$dist_type)]
    unknown_types <- c(unknown_types, setdiff(tab$DIST_TYPE[is.na(grp)], "No Disturbance"))
    in_groups <- !is.na(grp)
    grp[is.na(grp)] <- "other"
    
    # Record LANDFIRE's own labels next to the group and rank they were given
    codes[[i]] <- data.frame(
      year           = y,
      product        = band_product[i],
      attribute_csv  = csv,
      value          = tab$VALUE,
      dist_type      = tab$DIST_TYPE,
      severity       = tab$SEVERITY,
      group          = grp,
      in_groups_file = in_groups,
      severity_rank  = severity_rank(tab$SEVERITY),
      stringsAsFactors = FALSE
    )
    
    x   <- bands[[i]]
    g   <- terra::classify(x, cbind(tab$VALUE, group_id[grp]), others = NA)
    sev <- terra::classify(x, cbind(tab$VALUE, severity_rank(tab$SEVERITY)), others = NA)
    any_dist <- !is.na(g)
    
    for (nm in c("harvest", "fire", "insect")) {
      yr <- terra::ifel(g == group_id[[nm]], y, NA)
      last[[nm]] <- if (is.null(last[[nm]])) yr else terra::cover(yr, last[[nm]])
    }
    last$severity <- if (is.null(last$severity)) sev else terra::cover(sev, last$severity)
    count <- if (is.null(count)) terra::ifel(any_dist, 1, 0) else count + terra::ifel(any_dist, 1, 0)
  }
  if (length(unknown_types) > 0) {
    warning("Disturbance types not in ", groups_file, " (treated as 'other'): ",
            paste(unique(unknown_types), collapse = ", "))
  }
  
  layers <- list(dist_last_harvest_year = last$harvest, dist_last_fire_year = last$fire,
                 dist_last_insect_year = last$insect, dist_count = count,
                 dist_last_severity = last$severity)
  
  out_dir <- "4_product/data"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  
  # Code lookup: every LANDFIRE value, DIST_TYPE, and SEVERITY label used in
  # the summary, with the group and severity rank assigned to it. Returned
  # last, after the five rasters, so targets tracks it and the layer catalog
  # lists it as a harmonized file.
  code_file <- file.path(out_dir, paste0("disturbance_codes_", huc, ".csv"))
  utils::write.csv(do.call(rbind, codes), code_file, row.names = FALSE)
  
  files <- vapply(names(layers), function(nm) {
    r <- terra::project(layers[[nm]], template, method = "near")
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- nm
    f <- file.path(out_dir, paste0(nm, "_", huc, "_", config$resolution_m, "m.tif"))
    terra::writeRaster(r, f, filetype = "COG", datatype = "INT2S", NAflag = -9999, overwrite = TRUE)
    f
  }, character(1))
  c(unname(files), code_file)
}
```

</details>

### Stage 2 results for this watershed

The DEM before and after harmonization:

``` r
knitr::kable(rbind(
  raw        = as.data.frame(describe_layer(tar_read(dem_file))),
  harmonized = as.data.frame(describe_layer(tar_read(dem_harmonized)))
))
```

|  | type | crs | resolution | size |
|:---|:---|:---|:---|:---|
| raw | raster | EPSG:4269 (NAD83) | 9.25926e-05 x 9.25926e-05 | 1429 rows x 2560 cols |
| harmonized | raster | EPSG:5070 (NAD83 / Conus Albers) | 10 x 10 | 1398 rows x 1577 cols |

Every harmonized raster on the same grid as the DEM, and the grid’s
edges on whole multiples of the cell size:

``` r
dem <- terra::rast(tar_read(dem_harmonized))
rasters <- c(soils       = tar_read(soils_harmonized)[1],
             precip      = tar_read(precip_harmonized)[1],
             forest      = tar_read(forest_harmonized)[1],
             disturbance = tar_read(dist_harmonized)[1])
data.frame(layer = names(rasters),
           same_grid_as_dem = vapply(rasters, function(f)
             terra::compareGeom(dem, terra::rast(f), stopOnError = FALSE),
             logical(1)),
           row.names = NULL)
```

            layer same_grid_as_dem
    1       soils             TRUE
    2      precip             TRUE
    3      forest             TRUE
    4 disturbance             TRUE

``` r
edges <- as.vector(terra::ext(dem))
edges %% config$resolution_m   # all 0 when snapped
```

    xmin xmax ymin ymax 
       0    0    0    0 

## Stage 3: Attribute harmonization

Vector attributes are renamed, converted, and cleaned following
`2_protocol/crosswalk.csv`. For each attribute kept,
`convert_attribute()` recodes the source NoData value to NA, applies the
unit conversion, converts dates, and the column takes its harmonized
name. The pipeline stops if the crosswalk names an attribute the data no
longer has, for example because a provider renamed a field.

``` r
# Read the crosswalk rows for one layer, keeping only kept attributes.
# All columns are read as text so blank cells stay blank.
read_crosswalk <- function(crosswalk_file, layer) {
  cw <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  cw[cw$layer == layer & toupper(cw$keep) == "TRUE", ]
}

# Apply one crosswalk row to one column of data.
convert_attribute <- function(x, row) {
  if (!is.na(row$nodata_source)) {
    x[!is.na(x) & x == as.numeric(row$nodata_source)] <- NA
  }
  if (!is.na(row$multiply_by)) {
    x <- x * as.numeric(row$multiply_by)
  }
  if (!is.na(row$units) && row$units == "date") {
    if (!is.na(row$source_units) && grepl("milliseconds", row$source_units)) {
      x <- as.Date(as.POSIXct(x / 1000, origin = "1970-01-01", tz = "UTC"))
    } else {
      x <- as.Date(x)
    }
  }
  x
}

harmonize_attributes <- function(in_file, crosswalk_file, layer) {
  v  <- sf::st_read(in_file, quiet = TRUE)
  cw <- read_crosswalk(crosswalk_file, layer)
  
  # Stop if the crosswalk names an attribute the data doesn't have,
  # e.g. because the provider renamed a field
  missing <- setdiff(cw$source_attribute, names(v))
  if (length(missing) > 0) {
    stop("Crosswalk attributes not found in ", layer, ": ",
         paste(missing, collapse = ", "))
  }
  
  out <- lapply(seq_len(nrow(cw)), function(i) {
    convert_attribute(v[[cw$source_attribute[i]]], cw[i, ])
  })
  names(out) <- cw$harmonized_name
  out <- sf::st_sf(as.data.frame(out), geometry = sf::st_geometry(v))
  
  out_dir <- "4_product/data"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, basename(in_file))
  sf::st_write(out, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}
```

### Stage 3 results for this watershed

The crosswalk rows kept for streams:

``` r
cw <- read_crosswalk("2_protocol/crosswalk.csv", "streams")
knitr::kable(cw[, c("source_attribute", "harmonized_name", "source_units",
                    "units", "multiply_by", "nodata_source")], row.names = FALSE)
```

| source_attribute | harmonized_name | source_units | units | multiply_by | nodata_source |
|:---|:---|:---|:---|:---|:---|
| fdate | feature_date | milliseconds since 1970-01-01 | date | NA | NA |
| gnis_name | stream_name | NA | NA | NA | NA |
| lengthkm | length_km | km | km | NA | NA |
| reachcode | reach_code | NA | NA | NA | NA |
| fcode | feature_code | NA | NA | NA | NA |
| nhdplusid | nhdplus_id | NA | NA | NA | NA |
| streamorde | stream_order | NA | NA | NA | NA |
| hydroseq | hydro_seq | NA | NA | NA | NA |
| dnhydroseq | downstream_hydro_seq | NA | NA | NA | NA |
| totdasqkm | drainage_area_km2 | km2 | km2 | NA | NA |
| maxelevsmo | elev_max_m | cm | m | 0.01 | -9998 |
| minelevsmo | elev_min_m | cm | m | 0.01 | -9998 |
| slope | slope_m_per_m | m/m | m/m | NA | -9998 |

The same flowlines before and after, matched by their NHDPlus ID:
elevation goes from centimeters to meters, and the `-9998` NoData code
becomes NA:

``` r
raw <- sf::st_drop_geometry(sf::st_read(tar_read(streams_file), quiet = TRUE))
fin <- sf::st_drop_geometry(sf::st_read(tar_read(streams_final), quiet = TRUE))
both <- merge(raw[, c("nhdplusid", "maxelevsmo", "slope")],
              fin[, c("nhdplus_id", "elev_max_m", "slope_m_per_m")],
              by.x = "nhdplusid", by.y = "nhdplus_id")
both$nhdplusid <- format(both$nhdplusid, scientific = FALSE)   # IDs in full
knitr::kable(utils::head(both, 5), row.names = FALSE)
```

| nhdplusid      | maxelevsmo |     slope | elev_max_m | slope_m_per_m |
|:---------------|-----------:|----------:|-----------:|--------------:|
| 23001300009470 |     187506 | 0.0446718 |    1875.06 |     0.0446718 |
| 23001300009599 |     195595 | 0.1912987 |    1955.95 |     0.1912987 |
| 23001300009600 |     166816 | 0.0814583 |    1668.16 |     0.0814583 |
| 23001300009678 |     206874 | 0.1050247 |    2068.74 |     0.1050247 |
| 23001300009679 |     192649 | 0.1159862 |    1926.49 |     0.1159862 |

LANDFIRE disturbance values are harmonized with two protocol files
instead of the crosswalk: `dist_type_groups.csv` assigns each LANDFIRE
disturbance type to a group, and `severity_rank()` turns LANDFIRE’s
severity labels into classes 0 to 3 (decision log entry 43). For
example:

``` r
labels <- c("Low", "Unburned/Low", "Medium", "Moderate-High", "High",
            "No Severity", "Increased Green")
data.frame(label = labels, severity_class = severity_rank(labels))
```

                label severity_class
    1             Low              1
    2    Unburned/Low              1
    3          Medium              2
    4   Moderate-High              2
    5            High              3
    6     No Severity              0
    7 Increased Green              0

Every LANDFIRE disturbance type found in this watershed, by the group it
was assigned. The full list, with each year’s labels, is in
`4_product/data/disturbance_codes_[HUC12].csv`:

``` r
codes <- read.csv(tar_read(dist_harmonized)[6], stringsAsFactors = FALSE)
types <- unique(codes[!is.na(codes$dist_type), c("dist_type", "group")])
knitr::kable(aggregate(dist_type ~ group, data = types,
                       FUN = function(x) paste(sort(x), collapse = ", ")))
```

| group | dist_type |
|:---|:---|
| fire | Fire, Prescribed Fire, Wildfire, Wildland Fire, Wildland Fire Use |
| harvest | Clearcut, Harvest, Thinning |
| insect | Disease, Insects, Insects/Disease |
| other | Biological, Chemical, Development, Herbicide, Insecticide, Mastication, Mechanical Add, Mechanical Remove, Mechanical Unknown, Other Mechanical, Unknown, Unknown/Fire Doubtful, Unknown/Possibly Fire, Water, Weather |

## Stage 4: Documentation

The documentation is built from the data and the logs, so it updates
whenever the data change. `build_layer_catalog()` combines each layer’s
retrieval log entry with properties of its raw and harmonized files and
the code version that made it; `build_data_dictionary()` combines the
crosswalk with the actual values in the final files; `build_eml()` turns
both into Ecological Metadata Language and validates it.

<details>

<summary>

Layer catalog: <code>describe_layer()</code> and
<code>build_layer_catalog()</code>
</summary>

``` r
# Describe a raster or vector file: type, CRS, resolution, and size.
describe_layer <- function(file) {
  # Grids inside zip archives (e.g. NOAA Atlas 14) are read in place
  if (grepl("\\.zip$", file)) {
    asc  <- grep("\\.(asc|tif)$", utils::unzip(file, list = TRUE)$Name, value = TRUE)[1]
    file <- paste0("/vsizip/", normalizePath(file, winslash = "/"), "/", asc)
  }
  if (grepl("\\.(tif|asc)$", file)) {
    r   <- terra::rast(file)
    crs <- terra::crs(r, describe = TRUE)
    list(
      type       = "raster",
      crs        = if (terra::crs(r) == "") "not defined in source file"
      else paste0(crs$authority, ":", crs$code, " (", crs$name, ")"),
      resolution = paste(signif(terra::res(r), 6), collapse = " x "),
      size       = paste(terra::nrow(r), "rows x", terra::ncol(r), "cols")
    )
  } else {
    v   <- sf::st_read(file, quiet = TRUE)
    crs <- sf::st_crs(v)
    list(
      type       = paste("vector", as.character(sf::st_geometry_type(v, by_geometry = FALSE))),
      crs        = paste0("EPSG:", crs$epsg, " (", crs$Name, ")"),
      resolution = NA_character_,
      size       = paste(nrow(v), "features")
    )
  }
}

# Build the layer catalog: one row per layer, combining the retrieval log
# (source, version, date, checksum) with properties of the raw and
# harmonized files and the code that made them.
# raw and harmonized are named lists of file paths; names must match the
# layer names used in the retrieval log. A layer can have several files
# (e.g. soils); the first file of each is described, and all are listed.
build_layer_catalog <- function(raw, harmonized,
                                log_path = "1_input/retrieval_log.csv") {
  log     <- utils::read.csv(log_path, stringsAsFactors = FALSE)
  version <- code_version()
  
  rows <- lapply(names(raw), function(layer) {
    # The log row for this exact raw file (not just the newest row for the
    # layer, which may describe another watershed after testing or reuse)
    rows  <- log[log$layer == layer &
                   grepl(raw[[layer]][1], log$file, fixed = TRUE), ]
    if (nrow(rows) == 0) {
      stop("No retrieval log entry for ", raw[[layer]][1],
           ". Delete the file and rerun to download and log it again.")
    }
    entry <- utils::tail(rows, 1)
    md5   <- if (is.null(entry$md5) || is.na(entry$md5)) {
      "not recorded (downloaded before checksums were logged)"
    } else entry$md5
    nat   <- describe_layer(raw[[layer]][1])
    out   <- describe_layer(harmonized[[layer]][1])
    data.frame(
      layer              = layer,
      source             = entry$source,
      source_url         = entry$url,
      version            = entry$version,
      retrieved          = entry$retrieved,
      source_md5         = md5,
      data_type          = out$type,
      native_crs         = nat$crs,
      native_resolution  = nat$resolution,
      output_crs         = out$crs,
      output_resolution  = out$resolution,
      output_size        = out$size,
      processing         = unname(processing_notes[layer]),
      scripts            = unname(layer_scripts[layer]),
      code_version       = version,
      raw_file           = paste(raw[[layer]], collapse = "; "),
      harmonized_file    = paste(harmonized[[layer]], collapse = "; "),
      stringsAsFactors   = FALSE
    )
  })
  catalog <- do.call(rbind, rows)
  
  out_file <- "4_product/layer_catalog.csv"
  utils::write.csv(catalog, out_file, row.names = FALSE)
  out_file
}
```

</details>

<details>

<summary>

Data dictionary: <code>build_data_dictionary()</code>
</summary>

``` r
# Build the data dictionary: one row per variable in the final dataset,
# combining the crosswalk (names, units, descriptions, processing) with
# the actual values in the final files (data type, range, missing count).
# files is a named vector of final file paths; names match crosswalk layers.
build_data_dictionary <- function(crosswalk_file, files) {
  cw <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  cw <- cw[toupper(cw$keep) == "TRUE", ]
  
  # Summarize one vector of values: data type, range, and missing count
  summarize_values <- function(x) {
    type <- class(x)[1]
    # Large whole numbers (IDs such as nhdplus_id) are written out in full,
    # not in scientific notation, which would hide their digits
    fmt <- function(v) {
      if (is.numeric(v) && abs(v) >= 1e6 && v == round(v)) {
        format(v, scientific = FALSE, big.mark = "")
      } else format(v)
    }
    rng <- if (is.numeric(x) || inherits(x, "Date")) {
      if (all(is.na(x))) NA_character_
      else paste(fmt(min(x, na.rm = TRUE)), "to", fmt(max(x, na.rm = TRUE)))
    } else {
      paste(length(unique(stats::na.omit(x))), "distinct values")
    }
    list(type = type, range = rng, n_missing = sum(is.na(x)))
  }
  
  rows <- lapply(seq_len(nrow(cw)), function(i) {
    row  <- cw[i, ]
    file <- files[[row$layer]]
    
    is_raster <- grepl("\\.tif$", file)
    if (is_raster) {
      r    <- terra::rast(file)
      mm   <- terra::global(r, c("min", "max"), na.rm = TRUE)
      # A layer with no values at all (e.g. no harvest recorded) gives NaN
      rng  <- if (!is.finite(mm$min)) "no values (none recorded)" else
        paste(signif(mm$min, 6), "to", signif(mm$max, 6))
      vals <- list(type = "numeric (raster)", range = rng, n_missing = NA_integer_)
    } else {
      d    <- sf::st_drop_geometry(sf::st_read(file, quiet = TRUE))
      vals <- summarize_values(d[[row$harmonized_name]])
    }
    
    steps <- c(
      # Raster values are computed from the source, not a renamed field
      if (!identical(row$source_attribute, row$harmonized_name))
        paste0(if (is_raster) "derived from " else "renamed from ", row$source_attribute),
      if (!is.na(row$nodata_source)) paste0("source NoData ", row$nodata_source, " set to NA"),
      if (!is.na(row$multiply_by))   paste0("multiplied by ", row$multiply_by,
                                            " (", row$source_units, " to ", row$units, ")"),
      if (!is.na(row$units) && row$units == "date") "converted to date"
    )
    
    data.frame(
      variable         = row$harmonized_name,
      layer            = row$layer,
      description      = row$description,
      units            = ifelse(is.na(row$units), "", row$units),
      data_type        = vals$type,
      range            = vals$range,
      n_missing        = vals$n_missing,
      source_attribute = row$source_attribute,
      processing       = paste(steps, collapse = "; "),
      stringsAsFactors = FALSE
    )
  })
  dictionary <- do.call(rbind, rows)
  
  out_file <- "4_product/data_dictionary.csv"
  utils::write.csv(dictionary, out_file, row.names = FALSE)
  out_file
}
```

</details>

<details>

<summary>

EML: <code>read_changelog()</code> and <code>build_eml()</code>
</summary>

``` r
# Changelog columns: revision (integer), date (YYYY-MM-DD), scope (what
# changed, e.g. "soils layer"), change (one-sentence description).
read_changelog <- function(changelog_file) {
  if (!file.exists(changelog_file)) return(NULL)
  # UTF-8-BOM handles files saved by Excel
  cl <- utils::read.csv(changelog_file, stringsAsFactors = FALSE,
                        fileEncoding = "UTF-8-BOM")
  if (nrow(cl) == 0) return(NULL)
  # Excel rewrites 2026-10-21 as 10/21/2026 when it saves a CSV, so accept
  # either and convert to the YYYY-MM-DD form EML requires
  parse_date <- function(x) {
    for (f in c("%Y-%m-%d", "%m/%d/%Y")) {
      d <- as.Date(trimws(x), format = f)
      if (!is.na(d)) return(format(d, "%Y-%m-%d"))
    }
    NA_character_
  }
  cl$date <- vapply(as.character(cl$date), parse_date, character(1), USE.NAMES = FALSE)
  bad <- is.na(cl$date)
  if (any(bad)) stop("Unreadable dates in ", changelog_file, " (use YYYY-MM-DD); ",
                     "check revision(s) ", paste(cl$revision[bad], collapse = ", "))
  cl[order(cl$revision), ]
}

build_eml <- function(dictionary_file, catalog_file, settings_file,
                      watershed_file, files, config,
                      changelog_file = "2_protocol/changelog.csv") {
  dict     <- utils::read.csv(dictionary_file, stringsAsFactors = FALSE)
  catalog  <- utils::read.csv(catalog_file, stringsAsFactors = FALSE)
  settings <- yaml::read_yaml(settings_file)
  
  # Stop if the settings still have placeholders
  who <- unlist(settings$creator)
  if (any(grepl("^\\[", who))) {
    stop("Fill in the creator details in ", settings_file, " before building EML metadata.")
  }
  
  ws    <- sf::st_read(watershed_file, quiet = TRUE)
  bb    <- sf::st_bbox(sf::st_transform(ws, 4326))
  huc   <- ws$huc12[1]
  wname <- ws$watershed_name[1]
  
  changelog <- read_changelog(changelog_file)
  revision  <- if (is.null(changelog)) 1L else max(changelog$revision)
  
  # Attribute list for one layer, from the data dictionary
  make_attributes <- function(layer, is_raster) {
    d <- dict[dict$layer == layer, ]
    if (nrow(d) == 0) stop("No data dictionary rows for layer ", layer)
    d$units[is.na(d$units)] <- ""
    # Identifiers and codes are labels, not quantities, even when stored as
    # numbers (e.g. nhdplus_id, hydro_seq, feature_code): describe them as text
    is_id <- grepl("(_id|_seq|_code)$", d$variable)
    is_coded <- d$variable %in% eml_code_lists$attributeName
    cls  <- ifelse(is_coded, "factor",
                   ifelse(d$data_type == "character" | is_id, "character",
                          ifelse(d$data_type == "Date", "Date", "numeric")))
    unit <- ifelse(cls != "numeric", NA,
                   ifelse(d$units == "", "dimensionless", unname(eml_unit_map[d$units])))
    missing_unit <- cls == "numeric" & is.na(unit)
    if (any(missing_unit)) {
      stop("No EML unit for: ", paste(unique(d$units[missing_unit]), collapse = ", "),
           ". Add it to eml_unit_map (and custom_units if needed) in build_eml.R.")
    }
    d$units[is_id] <- ""
    attrs <- data.frame(
      attributeName       = d$variable,
      attributeDefinition = d$description,
      unit                = unit,
      numberType          = ifelse(cls == "numeric",
                                   ifelse(d$data_type == "integer", "integer", "real"), NA),
      formatString        = ifelse(cls == "Date", "YYYY-MM-DD", NA),
      definition          = ifelse(cls == "character", d$description, NA),
      stringsAsFactors    = FALSE
    )
    # Rasters store NoData as -9999 (vector layers use true NULLs instead)
    if (is_raster) {
      attrs$missingValueCode            <- "-9999"
      attrs$missingValueCodeExplanation <- paste("NoData: cell outside the watershed",
                                                 "boundary or no source value")
    }
    codes <- eml_code_lists[eml_code_lists$attributeName %in% d$variable, ]
    # EML warns about every unit not in its standard dictionary. Those units
    # are defined in custom_units (written to the file's unitList), so that
    # specific reminder is muffled; any other warning still shows.
    withCallingHandlers(
      EML::set_attributes(attrs, factors = if (nrow(codes) > 0) codes else NULL,
                          col_classes = cls),
      warning = function(w) {
        if (grepl("not a recognized standard unit", conditionMessage(w))) {
          invokeRestart("muffleWarning")
        }
      }
    )
  }
  
  # One entity per final file
  make_entity <- function(layer, file) {
    is_raster <- grepl("\\.tif$", file)
    fmt <- if (is_raster) "GeoTIFF (cloud-optimized)" else "GeoPackage"
    list(
      entityName        = basename(file),
      entityDescription = paste0(if (is_raster) "Raster" else "Vector", " layer '", layer,
                                 "' for HUC12 ", huc, "; EPSG:", config$crs,
                                 if (is_raster) paste0("; ", config$resolution_m, " m grid") else ""),
      physical = list(
        objectName     = basename(file),
        size           = list(unit = "bytes", size = as.character(file.size(file))),
        authentication = list(method = "MD5", authentication = unname(tools::md5sum(file))),
        dataFormat     = list(externallyDefinedFormat = list(formatName = fmt))
      ),
      attributeList = make_attributes(layer, is_raster),
      entityType    = fmt
    )
  }
  
  # Methods: an overview, then one step per layer from the layer catalog
  steps <- lapply(seq_len(nrow(catalog)), function(i) {
    list(description = list(para = paste0(
      catalog$layer[i], ": ", catalog$source[i], " (", catalog$source_url[i], "). ",
      "Version: ", catalog$version[i], ". Retrieved: ", catalog$retrieved[i], ". ",
      "Raw file MD5: ", catalog$source_md5[i], ". ",
      "Processing: ", catalog$processing[i], " ",
      "Scripts: ", catalog$scripts[i], ".")))
  })
  overview <- paste0(settings$methods_overview, " Pipeline code version: ",
                     catalog$code_version[1], ".")
  methods <- list(methodStep = c(list(list(description = list(para = overview))),
                                 steps))
  
  # Maintenance: revision number and one changeHistory entry per revision
  maintenance <- list(description = list(para = paste0(
    "Revision ", revision, ". The dataset is rebuilt by rerunning the pipeline; ",
    "each revision is logged in ", changelog_file, " with its date and what changed.")))
  if (!is.null(changelog)) {
    maintenance$changeHistory <- lapply(seq_len(nrow(changelog)), function(i) list(
      changeScope = changelog$scope[i],
      oldValue    = if (changelog$revision[i] <= 1) "none (first release)"
      else paste("revision", changelog$revision[i] - 1),
      changeDate  = changelog$date[i],
      comment     = paste0("Revision ", changelog$revision[i], ": ", changelog$change[i])
    ))
  }
  
  creator <- list(
    individualName        = list(givenName = settings$creator$given_name,
                                 surName   = settings$creator$sur_name),
    organizationName      = settings$creator$organization,
    electronicMailAddress = settings$creator$email
  )
  
  dataset <- list(
    title              = paste0(settings$title, ": ", wname, " (HUC12 ", huc, ")"),
    creator            = creator,
    pubDate            = format(Sys.Date()),
    abstract           = list(para = settings$abstract),
    keywordSet         = list(list(keyword = as.list(settings$keywords))),
    intellectualRights = list(para = settings$intellectual_rights),
    coverage = list(geographicCoverage = list(
      geographicDescription = paste0(wname, " watershed (HUC12 ", huc, "), ", ws$states[1]),
      boundingCoordinates = list(
        westBoundingCoordinate  = as.character(round(bb[["xmin"]], 5)),
        eastBoundingCoordinate  = as.character(round(bb[["xmax"]], 5)),
        northBoundingCoordinate = as.character(round(bb[["ymax"]], 5)),
        southBoundingCoordinate = as.character(round(bb[["ymin"]], 5))
      )
    )),
    maintenance = maintenance,
    contact     = creator,
    methods     = methods,
    otherEntity = mapply(make_entity, names(files), files, SIMPLIFY = FALSE, USE.NAMES = FALSE)
  )
  
  eml <- list(
    packageId          = paste0("huc12-", huc, "-harmonized.", revision),
    system             = "local",
    dataset            = dataset,
    additionalMetadata = list(metadata = list(unitList = EML::set_unitList(custom_units)))
  )
  
  out_file <- "4_product/eml.xml"
  EML::write_eml(eml, out_file)
  
  valid <- EML::eml_validate(out_file)
  if (!isTRUE(valid)) {
    stop("EML metadata did not validate:\n", paste(attr(valid, "errors"), collapse = "\n"))
  }
  out_file
}
```

</details>

<details>

<summary>

Code version: <code>code_version()</code> and <code>find_git()</code>
</summary>

``` r
# Version of the pipeline code: the current git commit, flagged if tracked
# files have uncommitted changes. Recorded in the layer catalog and EML so
# each product can be traced to the exact code that made it.
code_version <- function() {
  git_exe <- find_git()
  if (is.na(git_exe)) return("not under git version control (git not found)")
  git <- function(args) {
    tryCatch(suppressWarnings(system2(git_exe, args, stdout = TRUE, stderr = FALSE)),
             error = function(e) character(0))
  }
  commit <- git(c("rev-parse", "--short", "HEAD"))
  if (length(commit) == 0 || !is.null(attr(commit, "status"))) {
    return("not under git version control")
  }
  # Only code and protocol files count. Files the pipeline itself writes are
  # left out, since they change on every run: outputs in 1_input/ and
  # 4_product/, the rendered processing guide, and the random-test log.
  dirty <- length(git(c("status", "--porcelain", "--untracked-files=no", "--",
                        "2_protocol", "_targets.R", "run.R",
                        ":(exclude)2_protocol/processing_guide.md",
                        ":(exclude)2_protocol/testing_log.csv"))) > 0
  paste0("git commit ", commit[1], if (dirty) " (with uncommitted changes)" else "")
}

# Path to a git program: the one on the system PATH if there is one,
# otherwise the copy bundled with GitHub Desktop on Windows (newest version).
# Returns NA if neither is found.
find_git <- function() {
  on_path <- Sys.which("git")
  if (nzchar(on_path)) return(unname(on_path))
  bundled <- Sys.glob(file.path(Sys.getenv("LOCALAPPDATA"), "GitHubDesktop", "app-*",
                                "resources", "app", "git", "cmd", "git.exe"))
  if (length(bundled) > 0) return(utils::tail(sort(bundled), 1))
  NA_character_
}
```

</details>

### Stage 4 results for this watershed

The layer catalog’s provenance columns:

``` r
catalog <- read.csv(tar_read(layer_catalog), stringsAsFactors = FALSE)
knitr::kable(data.frame(layer        = catalog$layer,
                        retrieved    = catalog$retrieved,
                        source_md5   = short(catalog$source_md5, 8),
                        code_version = catalog$code_version))
```

| layer | retrieved | source_md5 | code_version |
|:---|:---|:---|:---|
| watershed_boundary | 2026-10-21 23:38:13 MDT | 7459bd2c… | git commit e86bfe5 (with uncommitted changes) |
| dem | 2026-11-11 20:43:08 MST | ff9a9b65… | git commit e86bfe5 (with uncommitted changes) |
| streams | 2026-10-12 17:13:48 MDT | not reco… | git commit e86bfe5 (with uncommitted changes) |
| soils | 2026-11-11 20:43:13 MST | 35cc861f… | git commit e86bfe5 (with uncommitted changes) |
| precip | 2026-11-11 21:44:33 MST | 69e13865… | git commit e86bfe5 (with uncommitted changes) |
| forest | 2026-10-14 21:17:09 MDT | not reco… | git commit e86bfe5 (with uncommitted changes) |
| disturbance | 2026-10-14 22:05:11 MDT | not reco… | git commit e86bfe5 (with uncommitted changes) |
| roads | 2026-11-11 20:42:58 MST | 1317b574… | git commit e86bfe5 (with uncommitted changes) |

The first rows of the data dictionary:

``` r
dictionary <- read.csv(tar_read(data_dictionary), stringsAsFactors = FALSE)
knitr::kable(utils::head(dictionary[, c("variable", "layer", "units", "range")], 12),
             row.names = FALSE)
```

| variable         | layer              | units | range                            |
|:-----------------|:-------------------|:------|:---------------------------------|
| wbd_load_date    | watershed_boundary | date  | 2024-08-15 to 2024-08-15         |
| area_km2         | watershed_boundary | km2   | 105.73 to 105.73                 |
| states           | watershed_boundary |       | 1 distinct values                |
| huc12            | watershed_boundary |       | 1 distinct values                |
| watershed_name   | watershed_boundary |       | 1 distinct values                |
| downstream_huc12 | watershed_boundary |       | 1 distinct values                |
| feature_date     | streams            | date  | 2012-02-15 to 2012-02-15         |
| stream_name      | streams            |       | 9 distinct values                |
| length_km        | streams            | km    | 0.019 to 2.539                   |
| reach_code       | streams            |       | 72 distinct values               |
| feature_code     | streams            |       | 46003 to 55800                   |
| nhdplus_id       | streams            |       | 23001300009470 to 23001300091403 |

The EML file checked against the EML 2.2 schema, and the revision
history it carries:

``` r
valid <- EML::eml_validate(tar_read(eml_file))
as.logical(valid)
```

    [1] TRUE

``` r
attr(valid, "errors")
```

    character(0)

``` r
knitr::kable(read_changelog("2_protocol/changelog.csv"), row.names = FALSE)
```

| revision | date | scope | change |
|---:|:---|:---|:---|
| 1 | 2026-10-21 | entire dataset | First release: watershed, DEM, streams, soils, precipitation, LANDFIRE forest structure, and LANDFIRE disturbance summaries on the common grid. |
| 2 | 2026-10-21 | disturbance layers and metadata | dist_last_severity: Moderate labels now rank 2 (they were unranked, so older severities showed through) and code 0 marks disturbances without a severity class; added the disturbance code lookup file; data dictionary says derived from for raster values; crosswalk and EML settings updated for the LANDFIRE layers. |
| 3 | 2026-11-11 | roads layer | Added USFS National Forest System roads (road number, name, length, jurisdiction, status, maintenance levels, functional class, surface type, open for use to), clipped to the watershed. |

The code version recorded in the catalog and EML:

``` r
code_version()
```

    [1] "git commit e86bfe5 (with uncommitted changes)"

The catalog records the commit that was current when it was last built.
It says “with uncommitted changes” if code or protocol files had been
edited but not committed at that time. Because `targets` does not track
git, committing alone does not rebuild the catalog; after committing,
run `targets::tar_invalidate(layer_catalog)` and rerun the pipeline to
record the new commit.

## Protocol files

Edit all CSV files in RStudio or a text editor, not Excel, which can
reformat values and dates.

### `crosswalk.csv`

Maps each source attribute to its harmonized name, units, and
conversions. Columns:

| Column | Meaning |
|----|----|
| `layer`, `source_attribute` | Which layer and source field |
| `keep` | TRUE to include in the final data; FALSE rows document what was dropped |
| `harmonized_name`, `units`, `description` | The final name, units, and definition (these feed the data dictionary and EML) |
| `source_units`, `multiply_by` | Unit conversion, e.g. 0.01 for centimeters to meters |
| `nodata_source` | Source NoData code to convert to NA, e.g. -9998 |

To keep a dropped attribute, set `keep` to TRUE and fill in its name,
units, and description.

### `atlas14_volumes.csv`

Maps NOAA Atlas 14 volume numbers to download folders. To support a new
volume, confirm its folder on NOAA’s site holds files named like
`[folder]2yr30ma.zip`, then add a row.

### `landfire_dist_products.csv`

The LANDFIRE Annual Disturbance product name for each year (for example,
`LF2020_Dist17` for 2017). To extend the years, add rows from LANDFIRE’s
product table, then change the years in `study_area.yml`.

### `dist_type_groups.csv`

Maps each LANDFIRE disturbance type (`dist_type`) to a group: harvest,
fire, insect, or other, with a note citing LANDFIRE’s definition. A type
found in the data but missing from this file is counted as other, with a
warning in the pipeline and CHECK in the report. Base each assignment on
LANDFIRE’s own definition of the type. Changing a group changes the
disturbance layers, so add a changelog row.

### `changelog.csv`

One row per revision of the data products: `revision` (whole number),
`date` (YYYY-MM-DD; M/D/YYYY is also accepted), `scope` (what part
changed), and `change` (one or two sentences). The highest revision
becomes part of the EML package ID, and every row becomes an entry in
the EML’s change history. Add a row whenever a change alters the
products, not for comments or report wording.

### `decision_log.md`

Add a numbered entry for every processing decision: the decision,
alternatives considered, the reason, and what it affects.

### `testing_log.csv`

Written automatically by `run.R` for random-watershed tests: each
watershed and its result.

## Quality checks

The report’s quality checks (`4_product/data_summary.html`) run every
time the data change. Each row is marked:

- **PASS**: the check passed.
- **CHECK**: something is unexpected. Not always an error; look at the
  Result column and the decision log.
- **INFO**: describes the watershed rather than testing the data (for
  example, the share that is rock or water).

Checks cover:

- **All layers:** one CRS; grid size and alignment; every raster on the
  DEM’s grid.
- **Terrain and streams:** no missing DEM cells inside the watershed;
  elevations within the lower 48 range; streams inside the watershed and
  consistent with DEM elevations.
- **Soils:** no missing soil data inside the watershed; K-factors in
  SSURGO’s range; K missing only in map units with no soil.
- **Rainfall:** intensity at the watershed center within 1 mm/hr of
  NOAA’s published value; shorter storms more intense than longer ones
  in every cell.
- **Forest:** values are still LANDFIRE classes (20 or fewer distinct
  values per layer).
- **Roads:** all roads inside the watershed; total National Forest
  System road length and density (information).
- **Disturbance:** years within the requested range; counts no greater
  than the number of years; severity values 0 to 3; every LANDFIRE
  disturbance type listed in `dist_type_groups.csv`.

## Adding a layer

1.  Write `get_[layer]()` in `2_protocol/R/`: download to
    `1_input/[layer]/` unchanged, save the provider’s metadata to
    `1_input/source_metadata/[layer]/`, call `log_retrieval()`, and
    return the file path(s).
2.  Write the harmonization function: reproject with `read_watershed()`
    and `make_template()` (in `harmonize_grid.R`), write rasters to
    `4_product/data/` and vectors via `3_incremental/` and
    `harmonize_attributes()`.
3.  Add crosswalk rows for its variables.
4.  Add both targets to `_targets.R`, and add the layer to the
    `layer_catalog`, `data_dictionary`, and `eml_file` targets.
5.  In `metadata.R`, add a processing note to `processing_notes` and the
    layer’s scripts to `layer_scripts`. Don’t use angle brackets in
    processing notes; EML reads them as XML tags.
6.  If a variable is a code (classes rather than measurements), add its
    codes and definitions to `eml_code_lists` in `build_eml.R`.
7.  Add maps and checks to `4_product/data_summary.qmd`, and its
    functions to the stage sections of this guide.
8.  Run, check the report, add decision log entries and a changelog row,
    and commit.

## Troubleshooting

| Problem | Cause and fix |
|----|----|
| `cannot open file '2_protocol/R/...': No such file or directory` | R is in the wrong folder. Open the project with `project.Rproj`, or run `setwd()` to the folder containing `_targets.R`. |
| `there is no package called '...'` or “project is out-of-sync” | Run `renv::restore()`. If you installed something new, run `renv::snapshot()` to record it. |
| Package installs fail with `'make' not found` after updating R | The lockfile’s older package versions need compiling for the new R. Either accept the latest versions when `renv` offers them and run `renv::snapshot()`, or install Rtools (Windows) and restore again. |
| `NHDPlus HR web service is not responding` | USGS stream service outage. Wait and rerun; finished steps are kept. Check `https://hydro.nationalmap.gov/arcgis/rest/services/NHDPlus_HR/MapServer` in a browser. |
| `NHDPlus HR did not return flowlines for ... tiles` or `Request failed [504]` | The service is timing out (it reports timeouts the same way as an area with no streams). Test with the pilot: if `nhdplusTools::get_nhdphr()` fails there too, the service is struggling; wait and rerun. |
| `NRCS Soil Data Access did not return ...` | Soil service outage. NRCS runs daily maintenance from about 12:30 to 12:45 AM Central. Wait and rerun. To check the service: `soilDB::SDA_query("SELECT TOP 1 areasymbol FROM legend")`. |
| `The USFS road map service is not responding` or `did not return roads` | Forest Service service outage. Wait and rerun. Check `https://apps.fs.usda.gov/arcx/rest/services/EDW/EDW_RoadBasic_01/MapServer` in a browser. |
| `No HUC12 boundary returned for ...` | Usually a USGS Watershed Boundary Dataset service outage (the log shows `Request failed [504]`). Wait and rerun. If the HUC12 code is new, check it with `find_huc12()`. |
| `NOAA Atlas 14 has no coverage` | The watershed is in Oregon or Washington. Not supported until NOAA Atlas 15 is published. |
| `Atlas 14 Volume N is not in atlas14_volumes.csv` | Add that volume’s folder (see Protocol files). |
| `No retrieval log entry for ...` | A raw file exists without a log entry. Delete the file and rerun to download and log it again. |
| Warning: `Disturbance types not in dist_type_groups.csv` | LANDFIRE uses a type the groups file doesn’t list; it was counted as other. Add it to `dist_type_groups.csv` (see Protocol files). |
| `Unreadable dates in 2_protocol/changelog.csv` | A date isn’t in YYYY-MM-DD or M/D/YYYY form. Fix it in a text editor. |
| `Duplicate map key` in `eml_settings.yml` | Settings were pasted below old ones. Keep one copy of each setting. |
| `incomplete final line found on '...yml'` | Harmless: the file doesn’t end with a newline. Fix with `f <- "2_protocol/eml_settings.yml"; writeLines(readLines(f, warn = FALSE), f)`. |
| `Opening and ending tag mismatch` when building EML | A processing note or description contains an angle bracket. Replace it, e.g. `[HUC12]` instead of a bracketed placeholder. |
| Layer catalog says “not under git version control” | R can’t find git. `find_git()` looks on the system PATH and then for GitHub Desktop’s own copy; install Git for Windows or GitHub Desktop, restart RStudio, and check that `find_git()` returns a path. |
| Stream elevation check says CHECK, with constant or zero stream elevations | NHDPlus HR has placeholder elevations in some flat areas. The data is unusable there; use the DEM for elevation. |
| A step reruns every time with no changes | A step is overwriting another step’s output file. Check `targets::tar_read()` paths for two steps writing the same file. |
| This guide fails to render | Usually a target it reads hasn’t been built yet. Run the pipeline first; the error names the chunk that failed. |
| Pasted commands are ignored, or `Unrecognized response` | R was waiting for an answer to a `[Y/n]` prompt or menu. Answer it first, then paste the next command. |
| `Permission denied` or “file in use” errors | A sync service (such as OneDrive) is locking files. Pause syncing or move the project to a non-synced folder. |
| A downloaded layer needs refreshing (e.g. a provider published an update) | Delete its raw file in `1_input/` and rerun. Watershed boundary, stream, road, precipitation, forest, and disturbance files are reused until deleted. |
