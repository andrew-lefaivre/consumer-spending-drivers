# ---- 00_run_all.R ----
# Runs the whole analysis from scratch, in order.
# Open the consumer-spending-model project first, so the working
# directory is the project root.

if (!dir.exists("scripts")) {
  stop("Working directory is not the project root. Open the .Rproj file first.")
}

source("scripts/01_data_pull.R")
source("scripts/02_monthly_models.R")
source("scripts/03_lag_test.R")
source("scripts/04_yoy_models.R")
source("scripts/05_out_of_sample.R")
source("scripts/06_seasonality_check.R")

cat("All scripts finished. Results are in output/.\n")