# ---- 05_out_of_sample.R ----
# Do the drivers help forecast months the model has never seen?
# Fit on early months, score on January 2023 onward, compare with a baseline
# that predicts the training-period average growth every month.
# Reads:  data/yoy_data.csv
# Writes: output/out_of_sample_results.csv, output/furniture_actual_vs_predicted.png

library(dplyr)
library(tibble)

yoy_data <- read.csv("data/yoy_data.csv") %>%
  mutate(date = as.Date(date))

extras <- c(Restaurants = "gas_yoy", Leisure = "gas_yoy",
            Furniture = "mort_yoy", Groceries = "food_yoy")

# Test period starts here; the model never sees data from this month onward
test_start <- as.Date("2023-01-01")

# Two training windows to compare
train_windows <- list(
  "Pre-COVID (2010 to Feb 2020)" = function(x) x <= as.Date("2020-02-01"),
  "Through 2022 (incl. COVID)"   = function(x) x <= as.Date("2022-12-01")
)

# ---- Fit on the training window, score on the test period ----
score_one <- function(cat_name, train_label, train_fn, extra = NULL, model_label = "Core") {
  predictors <- c("income_yoy", "unrate_yoy", "sent_yoy", extra)
  
  # Drop months with missing values (this removes the October 2025 gap)
  d <- yoy_data %>%
    filter(category == cat_name) %>%
    filter(if_all(all_of(c("spend_yoy", predictors)), ~ !is.na(.x)))
  
  train <- d %>% filter(train_fn(date))
  test  <- d %>% filter(date >= test_start)
  
  f <- as.formula(paste("spend_yoy ~", paste(predictors, collapse = " + ")))
  m <- lm(f, data = train)
  
  pred <- predict(m, newdata = test)
  base <- mean(train$spend_yoy)
  
  err_model <- test$spend_yoy - pred
  err_base  <- test$spend_yoy - base
  
  tibble(
    category = cat_name,
    model = model_label,
    training = train_label,
    n_train = nrow(train),
    n_test = nrow(test),
    mae_model  = mean(abs(err_model)),
    mae_base   = mean(abs(err_base)),
    rmse_model = sqrt(mean(err_model^2)),
    rmse_base  = sqrt(mean(err_base^2)),
    mae_improve_pct  = (1 - mean(abs(err_model)) / mean(abs(err_base))) * 100,
    rmse_improve_pct = (1 - sqrt(mean(err_model^2)) / sqrt(mean(err_base^2))) * 100
  )
}

# ---- Run every category and training window ----
oos_runs <- list()
for (cat_name in unique(yoy_data$category)) {
  for (tw in names(train_windows)) {
    oos_runs[[length(oos_runs) + 1]] <- score_one(cat_name, tw, train_windows[[tw]])
    if (cat_name %in% names(extras)) {
      oos_runs[[length(oos_runs) + 1]] <- score_one(cat_name, tw, train_windows[[tw]],
                                                    extra = extras[[cat_name]],
                                                    model_label = "Core + category driver")
    }
  }
}

oos_results <- bind_rows(oos_runs)

write.csv(oos_results, "output/out_of_sample_results.csv", row.names = FALSE)

oos_results %>%
  arrange(training, category, model) %>%
  mutate(across(where(is.numeric), ~ round(.x, 2))) %>%
  print(n = 40, width = Inf)

# ---- Plot: furniture, core + mortgage driver, trained pre-COVID ----
d <- yoy_data %>%
  filter(category == "Furniture") %>%
  filter(if_all(all_of(c("spend_yoy", "income_yoy", "unrate_yoy", "sent_yoy", "mort_yoy")),
                ~ !is.na(.x)))
m <- lm(spend_yoy ~ income_yoy + unrate_yoy + sent_yoy + mort_yoy,
        data = d %>% filter(date <= as.Date("2020-02-01")))
test <- d %>% filter(date >= test_start)

png("output/furniture_actual_vs_predicted.png", width = 900, height = 500)
plot(test$date, test$spend_yoy, type = "l",
     ylab = "Real spending growth, YoY (%)", xlab = "",
     main = "Furniture: actual (black) vs. predicted (red), 2023 onward")
lines(test$date, predict(m, newdata = test), col = "red")
dev.off()