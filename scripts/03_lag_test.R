# ---- 03_lag_test.R ----
# Do drivers from 1 to 3 months earlier explain spending growth?
# Each lag is tested separately so extra variables don't pile up.
# Reads:  data/model_data.csv, data/drivers.csv
# Writes: output/lag_results.csv

library(dplyr)
library(lubridate)
library(broom)

model_data <- read.csv("data/model_data.csv") %>%
  mutate(date = as.Date(date),
         month = factor(month(date, label = TRUE), ordered = FALSE))

# drivers.csv starts in 2009, so January 2010 still has lagged values
drivers <- read.csv("data/drivers.csv") %>%
  mutate(date = as.Date(date))

covid_start <- as.Date("2020-03-01")
covid_end   <- as.Date("2021-12-01")

# ---- Build lagged drivers (lag() works by row; one row per month) ----
drivers_lag <- drivers %>%
  arrange(date) %>%
  mutate(
    income_lag1 = dplyr::lag(income_pct, 1),
    income_lag2 = dplyr::lag(income_pct, 2),
    income_lag3 = dplyr::lag(income_pct, 3),
    unrate_lag1 = dplyr::lag(unrate_chg, 1),
    unrate_lag2 = dplyr::lag(unrate_chg, 2),
    unrate_lag3 = dplyr::lag(unrate_chg, 3),
    sent_lag1   = dplyr::lag(sentiment_pct, 1),
    sent_lag2   = dplyr::lag(sentiment_pct, 2),
    sent_lag3   = dplyr::lag(sentiment_pct, 3)
  ) %>%
  select(date, starts_with("income_lag"), starts_with("unrate_lag"), starts_with("sent_lag"))

lag_data <- model_data %>%
  left_join(drivers_lag, by = "date")

# ---- Fit one lagged model ----
fit_lag <- function(cat_name, k, exclude_covid) {
  d <- lag_data %>% filter(category == cat_name)
  
  # The exclusion window is pushed back k months, because those months
  # would otherwise use COVID-period values as their lagged drivers
  if (exclude_covid) {
    d <- d %>% filter(date < covid_start | date > (covid_end %m+% months(k)))
  }
  
  f <- as.formula(paste0("real_spend_pct ~ income_lag", k,
                         " + unrate_lag", k,
                         " + sent_lag", k, " + month"))
  m <- lm(f, data = d)
  
  tidy(m, conf.int = TRUE) %>%
    filter(grepl("lag", term)) %>%
    mutate(category = cat_name,
           lag = k,
           sample = ifelse(exclude_covid, "Excluding COVID", "Full sample"),
           n_obs = nobs(m),
           adj_r_squared = glance(m)$adj.r.squared)
}

# ---- Run 6 categories x 3 lags x 2 samples = 36 models ----
lag_runs <- list()
for (cat_name in unique(model_data$category)) {
  for (k in 1:3) {
    for (excl in c(FALSE, TRUE)) {
      lag_runs[[length(lag_runs) + 1]] <- fit_lag(cat_name, k, excl)
    }
  }
}

lag_results <- bind_rows(lag_runs) %>%
  select(category, sample, lag, term, estimate, std.error, p.value,
         conf.low, conf.high, n_obs, adj_r_squared) %>%
  mutate(significant = p.value < 0.05)

write.csv(lag_results, "output/lag_results.csv", row.names = FALSE)

# ---- Print ----
options(scipen = 999)
lag_results %>%
  filter(significant) %>%
  arrange(sample, category, lag) %>%
  print(n = 50, width = Inf)

lag_results %>%
  group_by(sample) %>%
  summarise(tests = n(), significant = sum(significant))