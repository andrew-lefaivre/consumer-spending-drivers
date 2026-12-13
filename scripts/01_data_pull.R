# ---- 01_data_pull.R ----
# Pulls every FRED series, builds the modeling tables, and saves them to data/
# Run from the project root (the consumer-spending-model project must be open)
#
# Series used
#   Drivers:  DSPIC96 (real disposable income, SA), UNRATE (unemployment, SA),
#             UMCSENT (consumer sentiment), CPIAUCSL (CPI, SA)
#   Extras:   GASREGM (gas price), MORTGAGE30US (30-yr mortgage rate, weekly),
#             CPIUFDSL (food CPI, SA)
#   Spending: Census retail sales, NOT seasonally adjusted (IDs below).
#             Confirm each title on fred.stlouisfed.org before publishing.

# ---- Packages ----
pkgs <- c("quantmod", "dplyr", "lubridate", "broom", "car", "sandwich", "lmtest")
missing_pkgs <- pkgs[!pkgs %in% rownames(installed.packages())]
if (length(missing_pkgs) > 0) install.packages(missing_pkgs)

library(quantmod)
library(dplyr)
library(lubridate)

options(scipen = 999)
dir.create("data", showWarnings = FALSE)
dir.create("output", showWarnings = FALSE)

# Start a year early so the first percent change lands in January 2010
start_date <- "2009-01-01"

# ---- Helper: pull one FRED series into a data frame ----
pull_fred <- function(id, col) {
  x <- getSymbols(id, src = "FRED", from = start_date, auto.assign = FALSE)
  out <- data.frame(date = index(x), value = as.numeric(x[, 1]))
  names(out)[2] <- col
  out
}

# ---- Core drivers ----
# Income, sentiment, and CPI use percent change; unemployment uses
# percentage-point change because it is already a rate
income <- pull_fred("DSPIC96", "income") %>%
  mutate(income_pct = (income / dplyr::lag(income) - 1) * 100)

unemp <- pull_fred("UNRATE", "unrate") %>%
  mutate(unrate_chg = unrate - dplyr::lag(unrate))

sent <- pull_fred("UMCSENT", "sentiment") %>%
  mutate(sentiment_pct = (sentiment / dplyr::lag(sentiment) - 1) * 100)

cpi <- pull_fred("CPIAUCSL", "cpi") %>%
  mutate(inflation_pct = (cpi / dplyr::lag(cpi) - 1) * 100)

# ---- Category-specific drivers (levels) ----
gas  <- pull_fred("GASREGM", "gas")
food <- pull_fred("CPIUFDSL", "food")

# Mortgage rate is weekly, so average it to one value per month
mort <- pull_fred("MORTGAGE30US", "rate") %>%
  mutate(date = floor_date(date, "month")) %>%
  group_by(date) %>%
  summarise(mortgage = mean(rate, na.rm = TRUE), .groups = "drop")

# ---- Spending by category (not seasonally adjusted), deflated by CPI ----
spend_ids <- c(Restaurants = "MRTSSM722USN",
               Clothing    = "MRTSSM448USN",
               Groceries   = "MRTSSM4451USN",
               Furniture   = "MRTSSM442USN",
               Electronics = "MRTSSM443USN",
               Leisure     = "MRTSSM451USN")

spending <- bind_rows(lapply(names(spend_ids), function(cat_name) {
  pull_fred(spend_ids[[cat_name]], "spend") %>%
    left_join(cpi %>% select(date, cpi), by = "date") %>%
    mutate(category = cat_name,
           real_spend = spend / cpi * 100,
           real_spend_pct = (real_spend / dplyr::lag(real_spend) - 1) * 100)
})) %>%
  select(date, category, spend, real_spend, real_spend_pct)

# ---- Monthly driver table ----
drivers <- income %>% select(date, income_pct) %>%
  inner_join(unemp %>% select(date, unrate_chg), by = "date") %>%
  inner_join(sent %>% select(date, sentiment_pct), by = "date") %>%
  inner_join(cpi %>% select(date, inflation_pct), by = "date")

# ---- Modeling table: spending + drivers, January 2010 onward ----
model_data <- spending %>%
  inner_join(drivers, by = "date") %>%
  filter(date >= as.Date("2010-01-01")) %>%
  mutate(month = factor(month(date, label = TRUE), ordered = FALSE))

# ---- Driver levels (used by the year-over-year models) ----
driver_levels <- income %>% select(date, income) %>%
  inner_join(unemp %>% select(date, unrate), by = "date") %>%
  inner_join(sent %>% select(date, sentiment), by = "date") %>%
  inner_join(gas, by = "date") %>%
  inner_join(mort, by = "date") %>%
  inner_join(food, by = "date") %>%
  arrange(date)

# ---- Checks ----
cat("model_data rows:", nrow(model_data), "(expect 6 x months from Jan 2010)\n")
print(table(model_data$category))
print(colSums(is.na(model_data)))

no_gaps <- all(driver_levels$date ==
                 seq(min(driver_levels$date), by = "month",
                     length.out = nrow(driver_levels)))
if (!no_gaps) warning("driver_levels has a skipped month; YoY math would be off")

# ---- Save ----
write.csv(model_data,    "data/model_data.csv",    row.names = FALSE)
write.csv(spending,      "data/spending_all.csv",  row.names = FALSE)
write.csv(drivers,       "data/drivers.csv",       row.names = FALSE)
write.csv(driver_levels, "data/driver_levels.csv", row.names = FALSE)

cat("Saved 4 files to data/. Pulled on", format(Sys.Date()), "\n")