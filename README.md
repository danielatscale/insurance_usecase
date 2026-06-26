# Global Commercial KPI — AtScale SML Model

A governed semantic model over a monthly-snapshot Global Commercial insurance KPI fact:
one fact (`TFACT_KPI`) surrounded by eight conformed dimensions, with premium, loss,
expense and ratio definitions held once so a BI user and an MCP/NLQ agent return the same
number. Target warehouse: **Snowflake**.

## Inputs

- **`context/use_case.md`** — Use case: Global Commercial Reporting (GCR) KPI demo (customer name genericized) —
  personas, sample questions, named metrics (loss/expense/commission/combined/operating
  ratios, premium growth, results), dimensions, hierarchies, additivity rules, NLQ fit.
- **`context/data_profile.yaml`** — Tabular data profile (row counts, primary keys, column
  inventory + `likely_role` per column) for all nine tables. Used as the column source of
  truth and for uniqueness/additivity decisions. (No live MCP connection used.)
- **`context/erd.mmd`** — Mermaid ERD: the ten `TFACT_KPI` → dimension foreign keys
  (including the three role-played `TDIM_DATE` references) and representative columns.
- **`context/load.sh`** — Snowflake loader script; source of the concrete `database` /
  `schema` defaults (`SE_DEMO_LIBRARY.AIG_POT`).
- **`context/context.zip`** — the original input archive, copied verbatim.
- **DDL** — (not provided as a standalone file in the archive; schema derived from the data
  profile + ERD, which agree on tables, keys and foreign keys).
- **NLQs** — (embedded in `use_case.md` §2/§5; not a separate file).
- **`build.yaml`** — (not provided; all parameters derived from inputs + documented defaults).

## Build parameters

- `unrelated_dimension_handling` = **repeat** (default; set explicitly on every base metric)
- `warehouse` = **Snowflake** → UPPERCASE storage identifiers
- `model_unique_name` = **global_commercial_kpi**
- `catalog_unique_name` = **global_commercial_kpi_catalog**
- `database` / `schema` = **SE_DEMO_LIBRARY** / **AIG_POT** (concrete; Rule 17)
- `currency` = **USD** (single-currency, stated in use case)
- `time_window` = **fiscal** (fiscal month-end role + complete fiscal years 2024–2025)
- `use_cases_covered` = **all ten NLQs** (Q1–Q10)
- `use_cases_excluded` = Insurance Density (needs external population reference); ceded-loss
  recovery detail (out of scope per use case §6)
- `semi_additive_default` = **last_non_empty** (snapshot fact; applied to the four loss balances)
- SML catalog `version` = **1.7**

## Assumptions and decisions

- **warehouse = Snowflake** — use case §6 ("Snowflake only") and `load.sh` (Snow CLI);
  drives UPPERCASE identifiers (Rule 1).
- **database = SE_DEMO_LIBRARY, schema = AIG_POT** — `load.sh` defaults; emitted concrete,
  never as placeholders (Rule 17).
- **Retained company name in physical schema `AIG_POT`** — Rule 18 exception: the physical
  schema must match where the data lives (Rule 17 wins). It is the ONLY company-named
  reference in the build; all logical metadata (model/catalog/connection/dimension/level/
  metric names, this README) is genericized to `global_commercial_kpi` / "Global Commercial
  KPI". To remove it, reload the data into a generically-named schema and re-point the
  connection.
- **model_unique_name = global_commercial_kpi** — genericized from the customer-named use
  case title to the domain (Rule 18); `catalog = <model>_catalog` (Rule 8c).
- **Date role-plays = Snapshot / Fiscal / Accident** — the three `TDIM_DATE` foreign keys on
  the fact (snapshot, fiscal month-end, accident month-end); each modeled as a role-played
  relationship to the Date Dimension `Day` level (Rule 2).
- **Four loss balances are semi-additive (last non-empty over Snapshot date)** —
  `INCURRED_LOSS_AMT`, `PAID_LOSS_AMT`, `OUTSTANDING_RESERVE_AMT`, `CLAIM_EXPENSE_AMT` are
  cumulative balances (use case §3 Additivity); modeled with `semi_additive: {position:
  last, relationships: [TFACT_KPI_Date_Dimension_Snapshot]}`. All other measures are additive
  `sum`. `POLICY_COUNT` / `CLAIM_COUNT` follow the profile's `additive_measure` role.
- **Premium Growth Rate uses the Fiscal date role** — Rule 4 (premium is booked on the fiscal
  axis); implemented with `ParallelPeriod` + a `PRIOR_YEAR_NUM` calculated column and
  `parallel_periods` blocks on the Quarter and Month levels (Rule 13). A `YEAR_NUM` numeric
  calculated column backs the Year-level key so the parallel-period key types match.
- **Accident-Year Loss Ratio** is not a separate calc — it is **Loss Ratio sliced by the
  Accident date role / Claim `Accident Year`** (identical MDX, different axis); exposing a
  duplicate calc would only add noise.
- **`is_unique_key`** derived from the profile's declared primary keys (the profile carries no
  per-column `distinct` counts): set `true` on each dimension's leaf/grain level (the PK),
  omitted on rollup levels (Rule 16).
- **Mixed-grain fact** — premium rows (`DIM_CLAIM_ID` null) and loss rows (`DIM_CLAIM_ID`
  populated) share `TFACT_KPI`; the null-FK premium rows simply do not join to the Claim
  dimension. Exposed as one fact with additive premium/financial measures and semi-additive
  loss balances rather than split measure groups.
- **`name_column` choices** — human-readable names everywhere (e.g. `COVERAGE_NM`,
  `COMPANY_NM`, `LOCATION_LEVEL_5_NODE_DS`); exception: Policy uses `ORIGINAL_POLICY_NO` (the
  policy number is the meaningful label). Codes/flags exposed as secondary attributes.
- **Column set** — every column in the data profile is emitted on each dataset (SML requires
  all physical columns); only a subset participate in hierarchies/metrics.
- **All ratio calcs use plain MDX division/addition** — mirrors the bundled `Average Sales
  per Order` reference pattern; every function used (`ISEMPTY`, `ParallelPeriod`,
  `CurrentMember`, `CASE`) is in `references/mdx-reference/INDEX.md`.

## Generation summary

- **Datasets:** 9 (8 dimension tables + `TFACT_KPI`)
- **Dimensions:** 8 — Date (`type: time`, role-played 3×), Policy Coverage, Business Unit,
  Location, Company, Client, Policy, Claim
- **Base metrics:** 14 — 10 additive (premium / financial / counts) + 4 semi-additive loss
  balances (last-non-empty over Snapshot date)
- **Calculated metrics:** 11 — Loss / Expense / Commission / Investment-Income / Combined /
  Operating / Paid-to-Incurred ratios, Operating Result, Net Result, Gross Written Premium
  Prior Year, Premium Growth Rate
- **Model relationships:** 10 (3 role-played Date + 7 dimension joins)
- **Role-play prefixes:** Snapshot, Fiscal, Accident (on Date Dimension)
- **Snowflake bridges:** none (every dimension is single-table)
- **Calculated columns added:** `YEAR_NUM`, `PRIOR_YEAR_NUM` on `TDIM_DATE` (for ParallelPeriod)
- **Caveats:** mixed-grain fact (filter `DIM_CLAIM_ID` to isolate premium vs loss);
  semi-additive balances must be read as-of a snapshot; complete fiscal years are 2024–2025
  (2023 H2-only, 2026 H1-only); single currency USD; `AIG_POT` retained as the physical schema.

## Reproducing this build

`context/` holds verbatim copies of every input the skill consumed — the original
`context.zip` plus the extracted `use_case.md`, `data_profile.yaml`, `erd.mmd` and
`load.sh`. No `build.yaml` was supplied; all parameters above were derived from these inputs
and the skill's documented defaults. Re-running the `atscale-sml-model-generator` skill with
the same inputs and build parameters should produce an equivalent model.
