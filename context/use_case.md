# Use Case — AIG Global Commercial Reporting (GCR) KPI Demo

A monthly-snapshot Global Commercial insurance dataset for the AIG AtScale Proof of
Technology. One KPI fact (`TFACT_KPI`) surrounded by eight conformed dimensions, built
so AIG's underwriting, premium, and loss KPIs are answerable through a governed semantic
layer — by BI tools (Power BI / Tableau / Sigma) and by NLQ / Cortex / MCP agents.

The dimension DDL is reproduced verbatim from AIG's supplied schema. The fact table's
measure columns (a placeholder in the source DDL — *"all KPIs apart from loss ratios"*)
are materialized here as **base additive measures**; every ratio is left to the AtScale
model as a **calculated measure**, which is the behavior the PoT is meant to demonstrate.

## 1. Business Context

AIG runs reporting across Power BI, Tableau, Sigma, and Cognos, each carrying its own
metric definitions. "Loss ratio" or "GPW" computed one way in a Power BI dashboard and
another way in a Sigma exploration erodes trust and multiplies QA. The PoT asks whether a
universal semantic layer can hold these definitions **once** — so a human in Tableau and
an LLM agent over MCP return the same governed number.

This bundle anchors that narrative to a realistic slice of AIG's Global Commercial book:
~5,000 commercial policies across 11 coverages and nine lines of business, ~9,100 claims,
36 monthly valuation snapshots (Jul 2023 – Jun 2026), single currency USD. Total gross
written premium is ~$1.44B; net earned premium ~$1.08B; the as-of-latest portfolio loss
ratio is ~65.5%, with a combined ratio that straddles profitability by line.

## 2. Personas & Sample Questions

### Chief Underwriting Officer / Finance
- *"What's our combined ratio by business unit this fiscal year?"*
- *"Operating and net result by line of business?"*
- *"Which lines are running above a 100% combined ratio?"*

### Portfolio / Line-of-Business Manager
- *"Loss ratio trend by accident year for General Liability."*
- *"Where are reserves developing adversely?"*
- *"Premium growth by market segment, year over year."*

### Claims / Reserving Analyst
- *"Paid-to-incurred ratio by coverage — which lines look under-reserved?"*
- *"Total incurred by catastrophe event and location."*
- *"Accident-year loss ratio excluding prior-year development."*

## 3. Key Metrics

The base measures live in `TFACT_KPI`; the semantic layer defines the ratios as governed,
canonical calculated measures.

| Metric | Definition |
|---|---|
| **Gross / Net Written Premium** | `GROSS_WRITTEN_PREMIUM_AMT` / `NET_WRITTEN_PREMIUM_AMT` (booked at inception) |
| **Net Earned Premium** | `NET_EARNED_PREMIUM_AMT` (accrued monthly over the term) |
| **Loss Ratio** | Incurred Loss ÷ Net Earned Premium |
| **Expense Ratio** | Underwriting Expense ÷ Net Written Premium |
| **Commission Ratio** | Net Commission ÷ Net Earned Premium |
| **Combined Ratio** | Loss Ratio + Expense Ratio (`< 100%` = underwriting profit) |
| **Operating Ratio** | Combined Ratio − Investment Income Ratio |
| **Accident Year Loss Ratio** | AY Incurred ÷ AY Earned (group by the accident-month-end date role) |
| **Paid-to-Incurred Ratio** | Paid Loss ÷ Incurred Loss (reserve-adequacy signal) |
| **Premium Growth Rate** | YoY % change in Gross Written Premium |
| **Operating / Net Result** | Earned − Incurred − UW Expense − Commission (+ Financial Income − Tax) |

### Additivity (important for the semantic model)

Premium, commission, expense, and financial measures are **additive** over time. The four
loss measures (`INCURRED_LOSS_AMT`, `PAID_LOSS_AMT`, `OUTSTANDING_RESERVE_AMT`,
`CLAIM_EXPENSE_AMT`) are **cumulative balances** — semi-additive over the snapshot date.
Read them *as of* a snapshot date (the latest snapshot for "current" views); summing them
across snapshots double-counts. This is itself a good AtScale demo: a semi-additive,
last-non-empty measure over the snapshot-date dimension.

## 4. Dimensions & Hierarchies

**Time (`TDIM_DATE`, role-playing).** Daily date dimension referenced three times by the
fact: snapshot month-end, fiscal month-end, and accident month-end. Day → month → quarter
→ year. Accident-year analysis uses the accident-month-end role; everything else uses
fiscal/snapshot.

**Coverage (`TDIM_POLICY_COVERAGE`).** Coverage → product, rolling up to line of business
and coverage group (P&C / Financial Lines / Specialty). Carries a `LONG_TAIL_IN` flag.

**Business Unit (`TDIM_BUSINESS_UNIT`).** Global Commercial → LOB group → line of business
(Property, GL, Commercial Auto, Workers Comp, Financial Lines, Marine, Energy, Aviation).

**Location (`TDIM_LOCATION`).** Global → region (Americas/EMEA/APAC) → sub-region →
country → city, across 16 risk locations.

**Company (`TDIM_COMPANY`).** AIG → General Insurance → region entity → legal entity
(National Union, Lexington, AIG Specialty, AIG Europe, AIG UK, AIG Asia Pacific).

**Client (`TDIM_CLIENT`).** 800 multinational corporations with market segment / sub-segment
(industry), domicile country, and HQ region.

**Policy (`TDIM_POLICY`).** 5,000 commercial policies with effective/expiration dates,
limit, deductible, commission ratio, market segment, and insured name.

**Claim (`TDIM_CLAIM`).** 9,110 claims with loss/report dates, type of loss, accident year,
and catastrophe code/name where applicable.

## 5. Dataset Fit — the demo NLQs

| | NLQ | Status |
|---|---|---|
| Q1 | Combined ratio by business unit | ✓ Range ~0.60–0.86; General Liability highest (long-tail), Marine lowest |
| Q2 | Loss ratio trend by accident year (General Liability) | ✓ AY2024 ~0.83, AY2025 ~0.71 — elevated vs portfolio, the long-tail story |
| Q3 | Top regions by GWP, YoY growth | ✓ Americas largest; all regions grow 2024→2025 |
| Q4 | Paid-to-incurred by coverage (reserve adequacy) | ✓ Long-tail GL/Product/D&O/WC ~0.41–0.50 (low); short-tail Property/Energy ~0.88 (high) |
| Q5 | Top 10 clients by net earned premium + loss ratio | ✓ Spread of client loss ratios from ~0.10 to ~0.69 |
| Q6 | Expense & commission ratio by company | ✓ Expense ~0.14, commission ~0.12–0.13 across entities |
| Q7 | Operating & net result by business unit | ✓ Most BUs profitable; General Liability ~breakeven/negative (the troubled line) |
| Q8 | Catastrophe incurred by event & location | ✓ Hurricane Delphine 2024 ~$22M (Houston + Miami); European Floods 2025 ~$6.9M (Frankfurt + Paris) |
| Q9 | Accident-year loss ratio (ex prior-year development) | ✓ AY2024 ~0.74, AY2025 ~0.60 (recent year still developing) |
| Q10 | Premium growth rate YoY by market segment | ✓ Healthcare/Construction grow fastest; Manufacturing flat-to-down |

Runnable SQL for all ten is in `nlq_smoke_tests.sql`, fully qualified to
`SE_DEMO_LIBRARY.AIG_POT`.

### Engineered narratives baked into the data

- **Catastrophe clusters.** Hurricane Delphine (accident month 2024-09) hits Commercial
  Property / BI / Energy in Houston and Miami; European Floods (2025-06) hit Property in
  Frankfurt and Paris. Both surface as incurred spikes by catastrophe and location.
- **Adverse reserve development.** Long-tail General Liability accident years 2023–2024
  emerge slowly: incurred strengthens across successive snapshots while paid-to-incurred
  stays low (~0.41) — a reserve-adequacy story that needs the snapshot grain to tell.
- **Loss-development tails.** Short-tail lines settle within ~9 months; long-tail lines
  develop over ~30–36 months. Recent accident years therefore show lower loss ratios
  (genuine IBNR / immaturity).
- **Premium growth.** Cyber and D&O grow fastest year over year; mature Property and
  Marine are roughly flat.

## 6. Known Limitations

- **Mixed-grain fact.** Premium/financial rows (`DIM_CLAIM_ID` NULL) and loss rows
  (`DIM_CLAIM_ID` populated) share one fact, mirroring the source DDL. Filter on
  `DIM_CLAIM_ID IS NULL` / `IS NOT NULL` when isolating premium vs. loss measures; the
  semantic layer should expose them as distinct measure groups.
- **Semi-additive balances.** Incurred/paid/reserve/claim-expense are cumulative — read
  as of a snapshot date; do not sum across snapshots.
- **Partial edge years.** Complete fiscal/underwriting years are **2024 and 2025**. 2023
  is H2-only (window opens 2023-07) and 2026 is H1-only; flow-ratio metrics should use the
  complete years.
- **Accident date on premium rows.** Premium rows set `DIM_ACCIDENT_MONTH_END_DATE_ID` to
  the fiscal month-end (there is no accident on a premium row) to satisfy the source DDL's
  NOT NULL constraint.
- **Insurance Density** (premium ÷ population) is omitted — it needs an external
  population reference outside this dataset.
- **Reinsurance** is reflected only as a cession factor (GWP → NWP); ceded-loss recovery
  detail is out of scope.
- **Single currency (USD); Snowflake only** for this bundle.
