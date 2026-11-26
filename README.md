# The Geopolitics of Oil: Panel Data Econometrics

An academic R project examining the relationship between oil price changes, a geopolitical-period proxy, consumer prices and industrial production across **7 countries and 42 months**.

The analysis compares Pooled OLS, Fixed Effects and Random Effects, runs panel diagnostic tests and explores differences by oil-importer and emerging-economy status.

**Main finding:** The reported panel estimates associate the period from March 2026 onward with higher consumer price levels and lower industrial production. The direct monthly oil-price coefficient does not consistently support the original hypotheses.

These are exploratory associations: substantial forecast-filled data and identification limitations prevent a causal interpretation.

## Research Questions

- How are monthly Brent oil price changes associated with consumer prices and industrial production?
- Is the project's geopolitical-period proxy associated with these outcomes after controlling for exchange rates, interest rates and global uncertainty?
- Do oil-importing and emerging economies exhibit different responses?

The initial hypotheses anticipate higher consumer prices and weaker industrial production following oil price increases, with larger effects among importing and emerging economies.

## Dataset

The included `cleaned_panel_data.csv` contains **294 country-month observations**, covering January 2023–June 2026.

### Country Classification

| Countries | Project classification |
|---|---|
| Germany, France, Italy | Advanced oil importers |
| Poland, Turkey | Emerging oil importers |
| United States, Canada | Advanced oil exporters |

These are the classifications used in the project, rather than universal country labels.

### Variables

| Variable | Definition |
|---|---|
| `ln_cpi` | Natural logarithm of the Consumer Price Index |
| `ln_ipi` | Natural logarithm of the Industrial Production Index |
| `oil_pct_change` | Monthly percentage change in Brent crude oil prices |
| `ln_neer` | Log nominal effective exchange rate |
| `policy_rate` | Official rate or interbank/call money rate proxy |
| `vix` | Global uncertainty indicator |
| `geopolitical_proxy` | Dummy equal to 1 from March 2026 onward |

**Outcome interpretation:**

- Log CPI measures the consumer price level, not the inflation rate.
- Log IPI measures the level of industrial production, not its growth rate.

The report attributes the underlying series to FRED/EIA, FRED/CBOE, OECD, BIS and monetary-rate sources. Country series identifiers and observation-status fields are retained in the CSV.

### Observed and Forecast-Filled Values

The report records the following counts across the 294 panel rows:

| Variable | Observed | ARIMA forecasted | Interpolated |
|---|---:|---:|---:|
| CPI | 191 | 103 | 0 |
| Industrial production | 105 | 189 | 0 |
| Effective exchange rate | 280 | 14 | 0 |
| Policy-rate variable | 273 | 12 | 9 |
| Brent | 287 | 7 | 0 |
| VIX | 287 | 7 | 0 |

Approximately **35% of CPI values** and **64% of industrial-production values** are forecasted. These shares are calculated from the reported counts.

Brent and VIX are common monthly series repeated across countries, so their counts are panel-row counts, not independent observations.

## Methods

### 1. Data Preparation

- Sort observations by country and month.
- Create log transformations.
- Calculate the oil-price change from the common Brent series.
- Set the first month's unavailable oil-price change to zero.
- Construct importer and emerging-economy interactions.

An optional ARIMA function is included, but the main workflow uses already-completed data; it does not call that function to reconstruct the supplied forecasts.

### 2. Panel Estimation

The baseline model is:

```text
Y_it = beta_0 + beta_1 * OilShock_t + beta_2 * ln(NEER_it)
     + beta_3 * PolicyRate_it + beta_4 * VIX_t
     + beta_5 * GeoProxy_t + country_effect_i + error_it
```

`Y_it` is either `ln_cpi` or `ln_ipi`.

| Model | Purpose and assumptions |
|---|---|
| Pooled OLS | Benchmark without country-specific effects |
| Fixed Effects (FE) | Controls for time-invariant country characteristics |
| Random Effects (RE) | Assumes country-specific effects are uncorrelated with the regressors |

The Fixed Effects specifications use country effects. Full month effects would absorb the common oil, VIX and period-dummy regressors.

Additional Fixed Effects models include oil-price interactions with importer and emerging-economy indicators.

### 3. Diagnostics and Inference

The script runs the following diagnostic tests:

- F-tests
- Breusch–Pagan LM tests
- Hausman tests
- Serial-correlation tests
- Heteroskedasticity tests
- Pesaran cross-sectional dependence tests

Regression tables use country-clustered HC1 standard errors, calculated with:

```r
vcovHC(
    method = "arellano",
    type = "HC1",
    cluster = "group"
)
```

## Findings

### Model Diagnostics

| Diagnostic | Log CPI | Log IPI |
|---|---|---|
| FE versus Pooled OLS | Reject pooled specification | Reject pooled specification |
| RE versus Pooled OLS | Reject pooled specification | Reject pooled specification |
| Hausman p-value | 0.630 | 0.960 |
| Serial correlation | Detected | Detected |
| Heteroskedasticity p-value | 0.066 | 0.023 |
| Cross-sectional dependence | Detected | Not significant at 5% |

The Hausman tests do not reject Random Effects. This is not proof that the Random Effects assumptions hold, especially in a small sample.

### Main Regression Results

The following values summarize the Random Effects columns in the supplied regression tables:

| Term | Log CPI | Log IPI |
|---|---|---|
| Monthly oil-price change | -0.0002; reported significant at 5% | Approximately 0.00001; not significant |
| Geopolitical-period dummy | 0.052; reported significant at 1% | -0.005; reported significant at 5% |

Using the rounded coefficients, the period dummy corresponds to the following associations, conditional on the controls:

- **Consumer price level:** Approximately 5.3% higher.
- **Industrial production:** Approximately 0.5% lower.

The percentage conversion is calculated using:

```text
100 × (exp(coefficient) - 1)
```

The negative oil coefficient in the CPI model runs against the initial hypothesis. The oil coefficient in the industrial-production model is not statistically significant.

These findings do not establish that oil price increases cause lower prices or that the period dummy isolates a geopolitical effect.

### Differences Across Country Groups

The importer and emerging-economy interactions are:

- Positive in the CPI model.
- Negative in the IPI model.
- Not statistically significant in the supplied tables.

The sample does not provide strong evidence of systematic differences between those groups.

## Economic Interpretation

The project demonstrates how model choice, data completion and error assumptions affect macroeconomic interpretation.

The period dummy may capture several simultaneous changes, so its larger association cannot establish that geopolitical uncertainty is the dominant causal channel.

## Limitations

- **Forecast dependence:** Much of the outcome data is forecast-filled. Standard regression uncertainty does not automatically account for uncertainty in those forecasts.

- **Short period of interest:** The dummy covers only March–June 2026, limiting assessment of persistent effects.

- **Causal identification:** Contemporaneous controls and country effects do not eliminate omitted global shocks, reverse causality or common trends.

- **Small number of clusters:** Only seven countries contribute to country-clustered inference. Reported significance should be treated cautiously.

- **Cross-country dependence:** Country clustering does not by itself resolve the cross-sectional dependence detected in the CPI residuals.

- **Different inference exports:** `fe_coefficient_summary.csv` uses `broom::tidy()` on the original FE models and does not apply the clustered covariance estimator used in the text tables. Its standard errors and p-values therefore differ; they should not be mixed with the tables' inference.

- **Measurement and dynamics:** The outcomes are log levels, policy rates are proxies for some countries, and lagged oil effects and stationarity are not assessed in the included workflow.

- **Data provenance:** The upstream data-collection script is not included, so the package cannot independently reconstruct the source downloads and forecast-filled series.

## Project Files

| File | Contents |
|---|---|
| `Panel_Data_Project_Final_Report.docx` | Written analysis, tables and figures |
| `panel_project_code_final.R` | Data preparation, regressions, diagnostics and plots |
| `cleaned_panel_data.csv` | Completed panel and observation-status fields |
| `diagnostic_test_results.csv` | Diagnostic p-values |
| `fe_coefficient_summary.csv` | FE coefficients with default model inference |
| `table_1_cpi_models.txt` | CPI regression comparison |
| `table_2_ipi_models.txt` | Industrial-production regression comparison |
| `table_3_heterogeneity.txt` | Country-group interaction models |
| `figure_1_brent_price.png` | Brent price series |
| `figure_2_log_cpi_by_group.png` | CPI trends by economy group |
| `figure_3_log_ipi_by_group.png` | Industrial-production trends by economy group |
| `README_submission.txt` | Original submission notes |

## Running the Analysis

### Prerequisites

The script checks for and installs the following missing R packages:

- `tidyverse`
- `plm`
- `lmtest`
- `sandwich`
- `stargazer`
- `forecast`
- `zoo`
- `broom`

Package installation requires internet access.

### Step 1: Prepare the Working Directory

Extract the package and set the R working directory to that folder.

### Step 2: Adjust the Input File Path

**Required adjustment:** The supplied script reads `output/panel_data_completed.csv`, which is absent from the ZIP. The included `cleaned_panel_data.csv` contains the columns needed by the downstream workflow.

In a working copy of `panel_project_code_final.R`, replace the input line with:

```r
raw <- read.csv(
    "cleaned_panel_data.csv",
    stringsAsFactors = FALSE
)
```

### Step 3: Run the Script

```r
source("panel_project_code_final.R")
```

Generated tables, figures and CSVs are written to `outputs/`.

### Reproducibility Note

These instructions are based on inspection of the supplied code and CSV schema. The models have not been independently rerun for this README, and exact numerical reproduction has not been verified. R and package versions are not pinned in the package.

## Possible Next Steps

- Compare estimates with an observed-data-only sample and explicitly propagate forecast uncertainty.
- Investigate lagged effects, trends and alternative outcome transformations.
- Use inference methods appropriate to the small number of countries and detected dependence.
- Export coefficients and inference consistently from the same covariance estimator.
- Include the data-collection script, extraction dates and dependency versions.

## Contributors

- Mahdi Haddad
- Minyar Ghabri
- Lyna Mezni
- Chahd Ben Othman

## Source

This README summarizes the supplied final project report, R script, dataset and exported results for *The Geopolitics of Oil: Panel Data Econometrics*.

It distinguishes reported estimates from interpretation and additional methodological observations.
