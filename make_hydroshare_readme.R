# Writes README.md for the HydroShare deposit, next to the 4_product folder
# in LRES511/hydroshare_upload. Run from the project (open project.Rproj).

up   <- file.path(dirname(getwd()), "hydroshare_upload")
dict <- read.csv(file.path(up, "4_product", "data_dictionary.csv"), stringsAsFactors = FALSE)

# Variable table from whichever of these columns the dictionary has
cols <- intersect(c("file", "layer", "variable", "description", "units", "range"), names(dict))
cell <- function(x) gsub("|", "/", gsub("[\r\n]+", " ", ifelse(is.na(x), "", x)), fixed = TRUE)
tab  <- c(paste0("| ", paste(cols, collapse = " | "), " |"),
          paste0("|", paste(rep("---", length(cols)), collapse = "|"), "|"),
          apply(dict[cols], 1, function(r) paste0("| ", paste(cell(r), collapse = " | "), " |")))

files <- sort(list.files(file.path(up, "4_product"), recursive = TRUE))

readme <- c(
  "# Harmonized geospatial layers for Upper Tenderfoot Creek, Montana (HUC12 100301030801)",
  "",
  "Public geospatial layers for one HUC12 watershed, downloaded and harmonized by a reproducible R `targets` pipeline:",
  "https://github.com/joelwise92/lres511-watershed-pipeline (code version 9dd7a2a, data revision 3).",
  "Contact: Joel Wise, Montana State University. License: CC BY 4.0.",
  "",
  "## Files",
  "",
  "- `4_product/data_dictionary.csv`: every variable in every layer, with its description, units, range, and missing-value count (summarized below).",
  "- `4_product/layer_catalog.csv`: one row per layer: source, provider version, retrieval date, MD5 checksum of the source download, processing notes, and the code version that produced it.",
  "- `4_product/eml.xml`: Ecological Metadata Language (EML) record for the whole dataset.",
  "- `4_product/data_summary.html`: report with maps of each layer and the pipeline's quality checks. Open in a web browser.",
  "- `4_product/data/soil_mapunits_100301030801.csv`: the SSURGO map units in the watershed and the soil values computed for each, which the soil rasters are built from.",
  "- `4_product/data/disturbance_codes_100301030801.csv`: every LANDFIRE disturbance type in the watershed, its group (fire, harvest, insect, other), and its severity code.",
  "- `4_product/data/`: the harmonized layers. File names are `<layer>_<HUC12>_10m.tif` for rasters and `<layer>_<HUC12>.gpkg` for vectors.",
  "",
  "All files in this resource:",
  "",
  paste0("- `4_product/", files, "`"),
  "",
  "## Spatial reference and formats",
  "",
  "- All layers: NAD83 / Conus Albers (EPSG:5070). Rasters share one 10 m grid, aligned to the DEM and clipped to the watershed boundary.",
  "- `.tif`: GeoTIFF raster. Cells outside the watershed or without data are -9999 (declared as the NoData value in each file).",
  "- `.gpkg`: GeoPackage, an open SQLite-based vector format readable by QGIS, ArcGIS Pro, R (`sf`), and Python (`geopandas`).",
  "- `.csv`: comma-separated, UTF-8, with a header row.",
  "- `.xml`: EML 2.2 metadata.",
  "",
  "## Variables",
  "",
  tab,
  "",
  "`dist_last_severity` codes: 0 = no severity class recorded, 1 = low or unburned, 2 = moderate or medium, 3 = high.",
  "",
  "## Abbreviations",
  "",
  "- 3DEP: USGS 3D Elevation Program",
  "- ARI: average recurrence interval (for example, `2yr` = 2-year storm); `30m`, `60m`, `06h` in precipitation file names are storm durations (30 minutes, 60 minutes, 6 hours)",
  "- CC / CH: LANDFIRE forest canopy cover / canopy height",
  "- DEM: digital elevation model",
  "- EML: Ecological Metadata Language",
  "- EPSG: coordinate reference system code registry",
  "- HUC12: 12-digit hydrologic unit code (subwatershed)",
  "- Kf / Kw: soil erodibility factor without / with rock fragments (SSURGO)",
  "- LANDFIRE / LF2024: Landscape Fire and Resource Management Planning Tools; LF2024 is the product version",
  "- MD5: checksum used to verify a file has not changed",
  "- NAVD88: North American Vertical Datum of 1988 (DEM elevations)",
  "- NHDPlus HR: National Hydrography Dataset Plus High Resolution",
  "- NOAA Atlas 14: NOAA precipitation-frequency estimates (Volume 12 covers Montana)",
  "- SSURGO: Soil Survey Geographic Database (USDA NRCS)",
  "- USFS / NFS: U.S. Forest Service / National Forest System (roads)",
  "- WBD: Watershed Boundary Dataset",
  "",
  "## Notes",
  "",
  "- LANDFIRE keeps only its three most recent updates available, so the LF2024 layers here may no longer be downloadable from LANDFIRE.",
  "- Roads come from a database the USFS updates continually; a later run of the pipeline may return different roads.",
  "- Rerunning the pipeline on another computer reproduced every variable in the data dictionary exactly (December 2026)."
)

writeLines(readme, file.path(up, "README.md"))
message("Wrote ", file.path(up, "README.md"), " (", length(files), " files listed, ", nrow(dict), " variables)")