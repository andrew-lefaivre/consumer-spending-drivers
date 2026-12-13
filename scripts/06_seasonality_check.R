# ---- 06_seasonality_check.R ----
# How much of monthly spending growth does calendar month alone explain?
# Compares a months-only model with the full model, excluding COVID.
# Reads:  data/model_data.csv
# Writes: output/seasonality_check.csv

library(dplyr)
library(lubridate)

model_data <- read.csv("data/model_data.csv") %>%
  mutate(date = as.Date(date),
         month = factor(month(date, label = TRUE), ordered = FALSE))

covid_start <- as.Date("2020-03-01")
covid_end   <- as.Date("2021-12-01")

seasonality_check <- bind_rows(lapply(unique(model_data$category), function(cat_name) {
  
  # Same rows for both models so the comparison is fair
  d <- model_data %>%
    filter(category == cat_name, date < covid_start | date > covid_end) %>%
    filter(!is.na(real_spend_pct), !is.na(income_pct),
           !is.na(unrate_chg), !is.na(sentiment_pct))
  
  m_month <- lm(real_spend_pct ~ month, data = d)
  m_full  <- lm(real_spend_pct ~ income_pct + unrate_chg + sentiment_pct + month, data = d)
  
  tibble(category = cat_name,
         n_obs = nrow(d),
         adj_r2_months_only = summary(m_month)$adj.r.squared,
         adj_r2_full_model  = summary(m_full)$adj.r.squared,
         drivers_add = summary(m_full)$adj.r.squared - summary(m_month)$adj.r.squared)
}))

write.csv(seasonality_check, "output/seasonality_check.csv", row.names = FALSE)

print(seasonality_check %>% mutate(across(where(is.numeric), ~ round(.x, 3))))