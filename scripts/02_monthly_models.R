# ---- 02_monthly_models.R ----
# Monthly regressions: month-over-month real spending growth on income,
# unemployment, and sentiment, plus month dummies.
# Runs every category with and without the COVID window.
# Reads:  data/model_data.csv
# Writes: output/all_coefficients.csv, output/driver_coefficients.csv,
#         output/model_fit.csv

library(dplyr)
library(lubridate)
library(broom)

# ---- Load data and rebuild the month factor (January is the baseline) ----
model_data <- read.csv("data/model_data.csv") %>%
  mutate(date = as.Date(date),
         month = factor(month(date, label = TRUE), ordered = FALSE))

# COVID window excluded in the "Excluding COVID" version
covid_start <- as.Date("2020-03-01")
covid_end   <- as.Date("2021-12-01")

cats <- unique(model_data$category)

# ---- Fit one regression for one category ----
fit_one <- function(cat_name, exclude_covid) {
  d <- model_data %>% filter(category == cat_name)
  if (exclude_covid) {
    d <- d %>% filter(date < covid_start | date > covid_end)
  }
  
  m <- lm(real_spend_pct ~ income_pct + unrate_chg + sentiment_pct + month, data = d)
  
  sample_label <- ifelse(exclude_covid, "Excluding COVID", "Full sample")
  
  coefs <- tidy(m, conf.int = TRUE) %>%
    mutate(category = cat_name, sample = sample_label)
  
  # RMSE and MAE are in-sample (computed on the data the model was fit to)
  fit <- glance(m) %>%
    transmute(category = cat_name,
              sample = sample_label,
              n_obs = nobs,
              r_squared = r.squared,
              adj_r_squared = adj.r.squared,
              rmse = sqrt(mean(residuals(m)^2)),
              mae = mean(abs(residuals(m))))
  
  list(coefs = coefs, fit = fit)
}

# ---- Run all categories, both samples ----
runs <- list()
for (cat_name in cats) {
  for (excl in c(FALSE, TRUE)) {
    runs[[length(runs) + 1]] <- fit_one(cat_name, excl)
  }
}

coef_results <- bind_rows(lapply(runs, function(r) r$coefs))
fit_results  <- bind_rows(lapply(runs, function(r) r$fit))

driver_results <- coef_results %>%
  filter(term %in% c("income_pct", "unrate_chg", "sentiment_pct")) %>%
  select(category, sample, term, estimate, std.error, p.value, conf.low, conf.high) %>%
  mutate(significant = p.value < 0.05)

# ---- Save ----
write.csv(coef_results,   "output/all_coefficients.csv",   row.names = FALSE)
write.csv(driver_results, "output/driver_coefficients.csv", row.names = FALSE)
write.csv(fit_results,    "output/model_fit.csv",          row.names = FALSE)

# ---- Print ----
options(scipen = 999)
print(driver_results %>% arrange(sample, category, term), n = 50, width = Inf)
print(fit_results, n = 12, width = Inf)
# n_obs should be 199 (full sample) and 177 (excluding COVID) in every category