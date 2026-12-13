# What Drives U.S. Consumer Spending? A Demand-Driver Analysis by Retail Category

How sensitive is U.S. retail spending in each category to income, unemployment, consumer sentiment, and seasonality, and do those drivers actually help forecast demand? This project models six retail categories in R and presents the results in a five-page Power BI dashboard, with a focus on what the findings mean for demand planning and inventory.

**Author:** Andrew Lefaivre ([GitHub](https://github.com/andrew-lefaivre))
**Data:** FRED and U.S. Census Bureau, monthly, January 2010 to September 2026 (pulled December 2026)
**Tools:** R (quantmod, dplyr, broom, car, sandwich, lmtest) and Power BI

![Dashboard overview](images/overview.png)

## Headline findings

1. **Seasonality dominates monthly movement.** Excluding the COVID period, calendar month alone explains 86% to 98% of the variation in month-over-month spending growth, depending on category. Adding income, unemployment, and sentiment improves adjusted R² by 0.001 or less in every category.
2. **Unemployment shows up year over year, not month to month.** Excluding COVID, a 1-point higher unemployment rate versus a year earlier is associated with lower real spending growth in furniture (-5.3 points), restaurants (-2.6), and groceries (-1.6). Clothing, electronics, and leisure show no detectable relationship.
3. **Consumer sentiment is never significant** in any model, with or without COVID.
4. **Most apparent monthly effects are COVID artifacts.** With COVID included, unemployment is significant in every monthly model. With March 2020 to December 2021 excluded, none of the 18 monthly driver coefficients (and none of 54 lag tests) is significant.
5. **Only one category-specific driver survived out-of-sample testing.** Mortgage rates for furniture improved forecasts on unseen 2023 to 2026 data. Gas prices (restaurants) and food prices (groceries) were significant in-sample but made forecasts worse.
6. **The drivers help forecast furniture, restaurants, and groceries, but not clothing, electronics, or leisure.** Trained on 2010 to February 2020 and tested on 2023 to September 2026, forecast error was 14% to 21% lower than a simple baseline for the first three, and no better (or worse) for the other three.

### What this suggests for planners
These are suggestions drawn from the associations above, not model outputs.
- **Furniture:** unemployment and mortgage rates are useful early signals.
- **Restaurants and groceries:** unemployment is a useful signal, but seasonality drives most of the variation.
- **Clothing, electronics, leisure:** plan around the calendar. These drivers did not improve forecasts.

## Out-of-sample results (trained 2010 to Feb 2020, tested Jan 2023 to Sep 2026)

| Category | Model | MAE improvement vs. baseline |
|---|---|---|
| Furniture | Core + mortgage rate | +20.6% |
| Furniture | Core | +16.4% |
| Groceries | Core | +16.4% |
| Restaurants | Core | +13.8% |
| Clothing | Core | -2.1% |
| Leisure | Core | -11.2% |
| Electronics | Core | -12.3% |

The baseline predicts the training-period average growth every month. A positive number means the model's typical miss was smaller than the baseline's.

## Approach

1. **Data:** pulled drivers and spending series from FRED (`01_data_pull.R`). Spending is deflated by CPI into real (CPI-adjusted) terms.
2. **Monthly models:** month-over-month real spending growth regressed on income growth, unemployment change, sentiment change, and month dummies, with and without the COVID window (March 2020 to December 2021). Drivers were checked for multicollinearity (all VIF below 1.5).
3. **Lag test:** the same drivers lagged 1 to 3 months, one lag at a time.
4. **Year-over-year models:** growth versus the same month a year earlier, with Newey-West standard errors because year-over-year windows overlap. The COVID window is extended through December 2022 because 2022 months are compared with COVID-affected 2021 months. Category-specific drivers are added only where there is an economic reason.
5. **Out-of-sample test:** models fit on early data and scored on January 2023 onward against a baseline.
6. **Seasonality check:** a months-only model compared with the full model, to measure how much of monthly growth the calendar explains.

## Data sources

All series are public. FRED series are pulled with the `quantmod` package, and no API key is needed.

| Series ID | Description | Adjustment |
|---|---|---|
| DSPIC96 | Real disposable personal income | Seasonally adjusted |
| UNRATE | Unemployment rate | Seasonally adjusted |
| UMCSENT | University of Michigan consumer sentiment | Not adjusted |
| CPIAUCSL | CPI, all items | Seasonally adjusted |
| CPIUFDSL | CPI, food | Seasonally adjusted |
| GASREGM | Regular gasoline price | Not adjusted |
| MORTGAGE30US | 30-year mortgage rate (weekly, averaged to monthly) | Not adjusted |
| MRTSSM722USN | Retail sales: restaurants (food services and drinking places) | Not seasonally adjusted |
| MRTSSM448USN | Retail sales: clothing | Not seasonally adjusted |
| MRTSSM4451USN | Retail sales: groceries | Not seasonally adjusted |
| MRTSSM442USN | Retail sales: furniture | Not seasonally adjusted |
| MRTSSM443USN | Retail sales: electronics and appliances | Not seasonally adjusted |
| MRTSSM451USN | Retail sales: sporting goods, hobby, music, and book stores (proxy for leisure) | Not seasonally adjusted |

Sources: [FRED](https://fred.stlouisfed.org/), Federal Reserve Bank of St. Louis; U.S. Census Bureau Monthly Retail Trade Survey; U.S. Bureau of Labor Statistics; U.S. Bureau of Economic Analysis; University of Michigan; Freddie Mac.

## Repository structure

```
consumer-spending-model/
├── scripts/
│   ├── 00_run_all.R             Runs everything below in order
│   ├── 01_data_pull.R           Pulls FRED data, builds modeling tables
│   ├── 02_monthly_models.R      Monthly regressions, with and without COVID
│   ├── 03_lag_test.R            Lag 1 to 3 test
│   ├── 04_yoy_models.R          Year-over-year models and category-specific drivers
│   ├── 05_out_of_sample.R       Train/test split against a baseline
│   └── 06_seasonality_check.R   Months-only vs. full model
├── data/                        Saved modeling tables (CSV)
├── output/                      Result tables used by the dashboard (CSV)
├── images/                      Dashboard screenshots
├── dashboard/                   Power BI file and PDF export
└── README.md
```

## How to run it

1. Install R and RStudio.
2. Open `consumer-spending-model.Rproj` in RStudio, so the working directory is the project root.
3. Run `source("scripts/00_run_all.R")` in the Console.

Script 01 installs any missing packages and pulls data from FRED, so it needs an internet connection. Scripts 02 to 06 run from the saved CSVs in `data/`. Because FRED revises recent values and publishes new months, rerunning later may give slightly different numbers than the ones shown here. Results in this README and the dashboard are from the December 2026 pull.

## Dashboard pages

| Page | What it shows |
|---|---|
| Overview | Real spending trends by category, with average year-over-year growth |
| Drivers | Year-over-year coefficients by category and driver, plus category-specific drivers |
| Forecast test | Model vs. baseline error on 2023 to 2026 data |
| Seasonality | Typical month-over-month growth for each month and category |
| Takeaways and Methodology | Key findings, metric definitions, and limitations |

![Drivers page](images/drivers.png)
![Forecast test page](images/forecast_test.png)
![Seasonality page](images/seasonality.png)

## Limitations

- **Data gaps and revisions.** October 2025 unemployment and CPI were not published because of the federal government shutdown, so October and November 2025 are excluded (199 usable months per category in the monthly models). The latest months are preliminary and get revised.
- **What the spending data measures.** Census retail sales come from a survey of roughly 5,000 businesses and carry sampling error. They cover retail store sales, not total consumer spending, so most services are missing. Categories are store types, not products, and leisure (sporting goods, hobby, music, and book stores) is a weak proxy. Spending is deflated with all-items CPI, not category-specific prices.
- **Modeling choices.** Spending is not seasonally adjusted (modeled with month dummies), while income, unemployment, and CPI are seasonally adjusted. Unemployment and mortgage rates are measured in percentage-point changes and the other drivers in percent changes, so coefficients are comparable across categories for a given driver, not across drivers. More than 100 coefficients were tested without multiple-testing correction, so results near p = 0.05 are tentative. Food CPI is a component of the CPI used to deflate spending.
- **COVID and sample window.** 2020 to 2022 distorts the results, so models are shown with and without it. The sample starts in 2010 and reflects the post-2009 economy only.
- **Testing.** The test period is about 44 months with overlapping year-over-year windows, so the effective sample is smaller. It is a single train/test split with a simple baseline. The RMSE and MAE in `output/model_fit.csv` are in-sample.
- **Interpretation.** Findings show association, not causation.

## License and data use

Code in this repository is available under the MIT License (add a `LICENSE` file if you want this). Data is from public sources listed above, and each source's terms apply.
