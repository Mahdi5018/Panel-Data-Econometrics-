# ================================================================
# Panel Data Econometrics Project
# The Geopolitics of Oil: Macroeconomic Impact of Oil Price Shocks
# Team: Mahdi Haddad, Minyar Ghabri, Lyna Mezni, Chahd Ben Othman
# ================================================================

required_packages <- c(
  "tidyverse", "plm", "lmtest", "sandwich", "stargazer",
  "forecast", "zoo", "broom"
)

missing_packages <- required_packages[
  !sapply(required_packages, requireNamespace, quietly = TRUE)
]

if (length(missing_packages) > 0) {
  install.packages(missing_packages)
}

library(tidyverse)
library(plm)
library(lmtest)
library(sandwich)
library(stargazer)
library(forecast)
library(zoo)
library(broom)

# -----------------------------
# 1. Load data
# -----------------------------

raw <- read.csv("output/panel_data_completed.csv", stringsAsFactors = FALSE)

raw <- raw %>%
  mutate(
    date = as.Date(date),
    country = as.factor(country),
    economy_group = as.factor(economy_group),
    development = as.factor(economy_group),
    oil_balance = as.factor(oil_balance)
  ) %>%
  arrange(country, date)

# -----------------------------
# 2. Optional ARIMA forecasting function
# -----------------------------
# This is only needed if future values are still missing.
# The final dataset used here was already completed by the data collector.

forecast_missing_by_country <- function(df, var_name) {
  df %>%
    arrange(date) %>%
    group_by(country) %>%
    group_modify(~ {
      x <- .x[[var_name]]

      if (all(!is.na(x)) || sum(!is.na(x)) < 12) {
        return(.x)
      }

      last_observed_index <- max(which(!is.na(x)))
      missing_after_last <- which(
        is.na(x) & seq_along(x) > last_observed_index
      )

      if (length(missing_after_last) == 0) {
        return(.x)
      }

      ts_x <- ts(x[1:last_observed_index], frequency = 12)
      fit <- auto.arima(ts_x)
      fc <- forecast(fit, h = length(missing_after_last))$mean

      .x[[var_name]][missing_after_last] <- as.numeric(fc)
      .x
    }) %>%
    ungroup()
}

# -----------------------------
# 3. Prepare panel variables
# -----------------------------

# Create oil shock once from the global Brent series.
oil_shock_data <- raw %>%
  distinct(date, brent) %>%
  arrange(date) %>%
  mutate(
    oil_pct_change = (brent / dplyr::lag(brent) - 1) * 100,
    oil_pct_change = ifelse(is.na(oil_pct_change), 0, oil_pct_change)
  ) %>%
  select(date, oil_pct_change)

panel <- raw %>%
  select(
    -any_of(c(
      "oil_pct_change",
      "oil_importer_interaction",
      "oil_emerging_interaction"
    ))
  ) %>%
  left_join(oil_shock_data, by = "date") %>%
  arrange(country, date) %>%
  group_by(country) %>%
  mutate(
    ln_cpi = log(cpi),
    ln_ipi = log(ipi),
    ln_neer = log(neer),

    post_crisis = ifelse(date >= as.Date("2026-03-01"), 1, 0),

    importer_dummy = ifelse(oil_balance == "importer", 1, 0),
    exporter_dummy = ifelse(oil_balance == "exporter", 1, 0),
    emerging_dummy = ifelse(economy_group == "emerging", 1, 0),

    oil_importer_interaction = oil_pct_change * importer_dummy,
    oil_emerging_interaction = oil_pct_change * emerging_dummy
  ) %>%
  ungroup()

# If no geopolitical proxy exists, use post_crisis as the proxy.
if (!"geopolitical_proxy" %in% names(panel)) {
  panel$geopolitical_proxy <- panel$post_crisis
}

panel <- panel %>%
  filter(
    !is.na(ln_cpi),
    !is.na(ln_ipi),
    !is.na(ln_neer),
    !is.na(policy_rate),
    !is.na(vix)
  )

# Balanced panel check
print(paste("Countries:", length(unique(panel$country))))
print(paste("Months:", length(unique(panel$date))))
print(table(panel$country))

pdata <- pdata.frame(panel, index = c("country", "date"))

# -----------------------------
# 4. Exploratory graphs
# -----------------------------

if (!dir.exists("outputs")) {
  dir.create("outputs")
}

p_oil <- ggplot(
  panel %>% distinct(date, brent),
  aes(x = date, y = brent)
) +
  geom_line(linewidth = 1) +
  geom_vline(
    xintercept = as.Date("2026-02-27"),
    linetype = "dashed"
  ) +
  labs(
    title = "Brent Crude Oil Price Around the Gulf Crisis",
    x = "Date",
    y = "USD per Barrel"
  ) +
  theme_minimal()

ggsave(
  "outputs/figure_1_brent_price.png",
  p_oil,
  width = 8,
  height = 4.5,
  dpi = 300
)

p_cpi <- ggplot(
  panel,
  aes(x = date, y = ln_cpi, group = country)
) +
  geom_line(alpha = 0.35) +
  stat_summary(
    aes(group = economy_group),
    fun = mean,
    geom = "line",
    linewidth = 1
  ) +
  geom_vline(
    xintercept = as.Date("2026-02-27"),
    linetype = "dashed"
  ) +
  facet_wrap(~ economy_group) +
  labs(
    title = "Average Log CPI by Economy Group",
    x = "Date",
    y = "Log(CPI)"
  ) +
  theme_minimal()

ggsave(
  "outputs/figure_2_log_cpi_by_group.png",
  p_cpi,
  width = 9,
  height = 5,
  dpi = 300
)

p_ipi <- ggplot(
  panel,
  aes(x = date, y = ln_ipi, group = country)
) +
  geom_line(alpha = 0.35) +
  stat_summary(
    aes(group = economy_group),
    fun = mean,
    geom = "line",
    linewidth = 1
  ) +
  geom_vline(
    xintercept = as.Date("2026-02-27"),
    linetype = "dashed"
  ) +
  facet_wrap(~ economy_group) +
  labs(
    title = "Average Log Industrial Production by Economy Group",
    x = "Date",
    y = "Log(IPI)"
  ) +
  theme_minimal()

ggsave(
  "outputs/figure_3_log_ipi_by_group.png",
  p_ipi,
  width = 9,
  height = 5,
  dpi = 300
)

# -----------------------------
# 5. Model formulas
# -----------------------------

formula_cpi <- ln_cpi ~ oil_pct_change +
  ln_neer +
  policy_rate +
  vix +
  geopolitical_proxy

formula_ipi <- ln_ipi ~ oil_pct_change +
  ln_neer +
  policy_rate +
  vix +
  geopolitical_proxy

# -----------------------------
# 6. CPI models
# -----------------------------

pols_cpi <- plm(
  formula_cpi,
  data = pdata,
  model = "pooling"
)

fe_cpi <- plm(
  formula_cpi,
  data = pdata,
  model = "within",
  effect = "individual"
)

re_cpi <- plm(
  formula_cpi,
  data = pdata,
  model = "random",
  effect = "individual"
)

# -----------------------------
# 7. Industrial production models
# -----------------------------

pols_ipi <- plm(
  formula_ipi,
  data = pdata,
  model = "pooling"
)

fe_ipi <- plm(
  formula_ipi,
  data = pdata,
  model = "within",
  effect = "individual"
)

re_ipi <- plm(
  formula_ipi,
  data = pdata,
  model = "random",
  effect = "individual"
)

# -----------------------------
# 8. Diagnostic tests
# -----------------------------

safe_pvalue <- function(test_object) {
  tryCatch(
    {
      as.numeric(test_object$p.value)
    },
    error = function(e) {
      NA_real_
    }
  )
}

run_tests <- function(pols_model, fe_model, re_model, model_name) {
  cat("\n==============================\n")
  cat("Diagnostic tests for:", model_name, "\n")
  cat("==============================\n")

  f_test <- pFtest(fe_model, pols_model)
  bp_lm_test <- plmtest(
    pols_model,
    type = "bp",
    effect = "individual"
  )
  hausman_test <- phtest(fe_model, re_model)
  serial_test <- pbgtest(fe_model)
  hetero_test <- bptest(fe_model)

  cd_test <- tryCatch(
    {
      pcdtest(fe_model, test = "cd")
    },
    error = function(e) {
      NA
    }
  )

  print(f_test)
  print(bp_lm_test)
  print(hausman_test)
  print(serial_test)
  print(hetero_test)
  print(cd_test)

  tibble(
    model = model_name,
    test = c(
      "F-test FE vs Pooled OLS",
      "Breusch-Pagan LM test",
      "Hausman test",
      "Serial correlation test",
      "Heteroskedasticity test",
      "Pesaran CD test"
    ),
    p_value = c(
      safe_pvalue(f_test),
      safe_pvalue(bp_lm_test),
      safe_pvalue(hausman_test),
      safe_pvalue(serial_test),
      safe_pvalue(hetero_test),
      if (is.list(cd_test)) safe_pvalue(cd_test) else NA_real_
    )
  )
}

tests_cpi <- run_tests(
  pols_cpi,
  fe_cpi,
  re_cpi,
  "Inflation / Log CPI"
)

tests_ipi <- run_tests(
  pols_ipi,
  fe_ipi,
  re_ipi,
  "Industrial Production / Log IPI"
)

diagnostic_results <- bind_rows(tests_cpi, tests_ipi)
write_csv(diagnostic_results, "outputs/diagnostic_test_results.csv")

# -----------------------------
# 9. Robust standard errors
# -----------------------------

robust_se <- function(model) {
  sqrt(
    diag(
      vcovHC(
        model,
        method = "arellano",
        type = "HC1",
        cluster = "group"
      )
    )
  )
}

# -----------------------------
# 10. Regression tables
# -----------------------------

stargazer(
  pols_cpi,
  fe_cpi,
  re_cpi,
  se = list(
    robust_se(pols_cpi),
    robust_se(fe_cpi),
    robust_se(re_cpi)
  ),
  title = "Inflation Models: Pooled OLS, Fixed Effects, Random Effects",
  column.labels = c("Pooled OLS", "Fixed Effects", "Random Effects"),
  type = "text",
  out = "outputs/table_1_cpi_models.txt",
  keep.stat = c("n", "rsq", "adj.rsq")
)

stargazer(
  pols_ipi,
  fe_ipi,
  re_ipi,
  se = list(
    robust_se(pols_ipi),
    robust_se(fe_ipi),
    robust_se(re_ipi)
  ),
  title = "Industrial Production Models: Pooled OLS, Fixed Effects, Random Effects",
  column.labels = c("Pooled OLS", "Fixed Effects", "Random Effects"),
  type = "text",
  out = "outputs/table_2_ipi_models.txt",
  keep.stat = c("n", "rsq", "adj.rsq")
)

# -----------------------------
# 11. Heterogeneity models
# -----------------------------

formula_cpi_het <- ln_cpi ~ oil_pct_change +
  oil_importer_interaction +
  oil_emerging_interaction +
  ln_neer +
  policy_rate +
  vix +
  geopolitical_proxy

formula_ipi_het <- ln_ipi ~ oil_pct_change +
  oil_importer_interaction +
  oil_emerging_interaction +
  ln_neer +
  policy_rate +
  vix +
  geopolitical_proxy

fe_cpi_het <- plm(
  formula_cpi_het,
  data = pdata,
  model = "within",
  effect = "individual"
)

fe_ipi_het <- plm(
  formula_ipi_het,
  data = pdata,
  model = "within",
  effect = "individual"
)

stargazer(
  fe_cpi_het,
  fe_ipi_het,
  se = list(
    robust_se(fe_cpi_het),
    robust_se(fe_ipi_het)
  ),
  title = "Heterogeneity: Oil Shock Effects by Importer and Emerging Status",
  column.labels = c("Log CPI", "Log IPI"),
  type = "text",
  out = "outputs/table_3_heterogeneity.txt",
  keep.stat = c("n", "rsq", "adj.rsq")
)

# -----------------------------
# 12. Export cleaned dataset and coefficient summaries
# -----------------------------

write.csv(panel, "outputs/cleaned_panel_data.csv", row.names = FALSE)

coef_summary <- bind_rows(
  tidy(fe_cpi) %>% mutate(model = "FE Log CPI"),
  tidy(fe_ipi) %>% mutate(model = "FE Log IPI"),
  tidy(fe_cpi_het) %>% mutate(model = "FE Log CPI Heterogeneity"),
  tidy(fe_ipi_het) %>% mutate(model = "FE Log IPI Heterogeneity")
)

write_csv(coef_summary, "outputs/fe_coefficient_summary.csv")

cat("\nDONE. Files created in the 'outputs' folder.\n")
