# ---- 04_yoy_models.R ----
# Year-over-year models with Newey-West standard errors and
# category-specific drivers (no month dummies: YoY removes seasonality).
# Reads:  data/spending_all.csv, data/driver_levels.csv
# Writes: data/yoy_data.csv, output/yoy_results.csv

library(dplyr)
library(lubridate)
library(broom)
library(sandwich)
library(lmtest)

spending <- read.csv("data/spending_all.csv") %>%
  mutate(date = as.Date(date))

levels_tbl <- read.csv("data/driver_levels.csv") %>%
  mutate(date = as.Date(date)) %>%
  arrange(date)

# ---- Driver changes vs. 12 months earlier ----
# Percent change for indexes and dollar values; percentage-point change for rates
yoy_drivers <- levels_tbl %>%
  mutate(income_yoy = (income / dplyr::lag(income, 12) - 1) * 100,
         unrate_yoy = unrate - dplyr::lag(unrate, 12),
         sent_yoy   = (sentiment / dplyr::lag(sentiment, 12) - 1) * 100,
         gas_yoy    = (gas / dplyr::lag(gas, 12) - 1) * 100,
         mort_yoy   = mortgage - dplyr::lag(mortgage, 12),
         food_yoy   = (food / dplyr::lag(food, 12) - 1) * 100) %>%
  select(date, ends_with("_yoy"))

# ---- YoY real spending by category ----
yoy_spend <- spending %>%
  group_by(category) %>%
  arrange(date, .by_group = TRUE) %>%
  mutate(spend_yoy = (real_spend / dplyr::lag(real_spend, 12) - 1) * 100) %>%
  ungroup() %>%
  select(date, category, spend_yoy)

yoy_data <- yoy_spend %>%
  inner_join(yoy_drivers, by = "date") %>%
  filter(date >= as.Date("2010-01-01"))

write.csv(yoy_data, "data/yoy_data.csv", row.names = FALSE)

# ---- COVID window for YoY: extended through Dec 2022 because 2022 months
# are compared against COVID-affected 2021 months ----
covid_start   <- as.Date("2020-03-01")
yoy_covid_end <- as.Date("2022-12-01")

# One category-specific driver per category, where there is an economic reason
extras <- c(Restaurants = "gas_yoy", Leisure = "gas_yoy",
            Furniture = "mort_yoy", Groceries = "food_yoy")

# ---- Fit one YoY model ----
fit_yoy <- function(cat_name, exclude_covid, extra = NULL, model_label = "Core") {
  d <- yoy_data %>% filter(category == cat_name)
  if (exclude_covid) d <- d %>% filter(date < covid_start | date > yoy_covid_end)
  
  predictors <- c("income_yoy", "unrate_yoy", "sent_yoy", extra)
  f <- as.formula(paste("spend_yoy ~", paste(predictors, collapse = " + ")))
  m <- lm(f, data = d)
  
  # Newey-West standard errors (12-month lag) because YoY windows overlap
  ct <- coeftest(m, vcov. = NeweyWest(m, lag = 12, prewhite = FALSE))
  
  tidy(ct, conf.int = TRUE) %>%
    filter(term != "(Intercept)") %>%
    mutate(category = cat_name,
           sample = ifelse(exclude_covid, "Excluding COVID", "Full sample"),
           model = model_label,
           n_obs = nobs(m),
           adj_r_squared = glance(m)$adj.r.squared,
           significant = p.value < 0.05)
}

# ---- Run: every category gets a core model; some also get a second model ----
yoy_runs <- list()
for (cat_name in unique(yoy_data$category)) {
  for (excl in c(FALSE, TRUE)) {
    yoy_runs[[length(yoy_runs) + 1]] <- fit_yoy(cat_name, excl)
    if (cat_name %in% names(extras)) {
      yoy_runs[[length(yoy_runs) + 1]] <- fit_yoy(cat_name, excl,
                                                  extra = extras[[cat_name]],
                                                  model_label = "Core + category driver")
    }
  }
}

yoy_results <- bind_rows(yoy_runs) %>%
  select(category, sample, model, term, estimate, std.error, p.value,
         conf.low, conf.high, n_obs, adj_r_squared, significant)

write.csv(yoy_results, "output/yoy_results.csv", row.names = FALSE)

# ---- Print ----
options(scipen = 999)
yoy_results %>% filter(significant) %>%
  arrange(sample, category, model) %>%
  print(n = 60, width = Inf)

yoy_results %>%
  distinct(category, sample, model, n_obs, adj_r_squared) %>%
  arrange(category, sample, model) %>%
  print(n = 40)
# n_obs should be about 200 (full sample) and 166 (excluding COVID)