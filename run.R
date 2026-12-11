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

# LANDFIRE requires an email with each request. Ask once per computer and
# save it in ~/.Renviron, outside the project, so it never goes into git.
if (!nzchar(Sys.getenv("LANDFIRE_EMAIL"))) {
  email <- trimws(readline("LANDFIRE requires an email address with each request. Your email: "))
  cat("\nLANDFIRE_EMAIL=", email, "\n", sep = "", file = path.expand("~/.Renviron"), append = TRUE)
  Sys.setenv(LANDFIRE_EMAIL = email)
  message("Saved in ", path.expand("~/.Renviron"), "; you won't be asked again on this computer.")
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
  # Open the report when someone is at the computer. Automated runs (such as
  # the GitHub platform tests) have no screen, so they skip this.
  if (interactive()) utils::browseURL("4_product/data_summary.html")
} else {
  message("Pipeline stopped: ", result)
  # Automated runs exit with an error, so a stopped pipeline counts as a failure
  if (!interactive()) quit(status = 1)
}