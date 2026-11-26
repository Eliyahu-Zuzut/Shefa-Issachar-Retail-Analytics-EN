# Strategic & Operational Retail Analytics: "Shefa Issachar" (Yavne Branch) & the "Shefa BaKafa" App

**Author:** Eliyahu Zuzut | `Data Analyst`  
**Tools & Stack:** `Google BigQuery (SQL)` • `Python (Pandas, Matplotlib, Seaborn)` • `Looker Studio (BI)` • `Linear Regression`

🔗 **[Open Interactive Live `Looker Studio` Dashboard](https://datastudio.google.com/reporting/f222029d-9779-4edf-826c-84a2a2af7fbd)**  
📊 **[View Full 4-Page Exported Dashboard (`PDF`)](dashboard/Shefa_BaKafa_Executive_Dashboard_EN.pdf)**  
📄 **[Read the Full Executive & Technical Report (`PDF`, 12 Pages)](report/Shefa_Issachar_Analytics_Report_Eliyahu_Zuzut_EN.pdf)**  
💻 **[Inspect the Complete `BigQuery SQL` Script](sql/Shefa_Issachar_SQL_Queries_EN.sql)**  
🐍 **[Explore the `Python` Jupyter Notebook](notebooks/Python_Solution_Eliyahu_Zuzut_EN.ipynb)**  
📽️ **[View the Executive Presentation (`PDF`, 8 Slides)](presentation/Shefa_Issachar_Yavne_Presentation_EN.pdf)**  
🌐 **[Hebrew Edition Repository (`Shefa-Issachar-Retail-Analytics-HE`)](https://github.com/Eliyahu-Zuzut/Shefa-Issachar-Retail-Analytics-HE)**

---

## 1. Project Overview & Business Challenge
This is an end-to-end retail data analytics and business intelligence (`BI`) project built for the **Yavne Branch** of the **"Shefa Issachar"** supermarket chain following the launch of its location-based mobile app, **"Shefa BaKafa"**.

The study analyzes **6 full months of store operations (`01/06/2025` to `30/11/2025`)** — **183 calendar days**, split into **151 active operating days** and **32 closed days** (26 Saturdays plus 6 official mid-week Jewish holidays).

### Core Objectives
1. **Customer Segmentation & Basket Behavior:** Profile shopper groups, identify the core revenue drivers, and measure `Organic Growth` vs. `Growth Ceiling`.
2. **Operational Optimization & Data Quality Controls:** Validate `GPS` reception & extreme `Outliers`, model cashier `Shift Scheduling` capacity against peak `Bottlenecks`, audit holiday `Payroll`, and monitor `Supply Chain` deliveries.
3. **Proactive `Data Enrichment`:** Build an external calendar & weather dataset (`calendar_il_bigquery`) covering the Hebrew calendar, holidays, school vacations, emergency security events (*Operation Rising Lion*), and daily Yavne temperature & rainfall.
4. **National `Expansion Strategy`:** Evaluate supermarket saturation across **1,269 localities** (`2,178` stores) and classify all **101 Israeli cities (> 20,000 residents)** into actionable opening recommendations.

---

## 2. Data Architecture (`Google BigQuery`)

| Table Name | Record Scope | Analytical Role |
| :--- | :--- | :--- |
| `geolocation` | **1,308,624 rows** | Minute-level indoor/outdoor `GPS Pings` (`44.80%` weighted reception vs. `40%` target) from **1,080 unique devices** across 6 zones (`SUPERMARKET`, `CASH_REGISTERS`, `PARKING`, `BUTCHERY`, `HEAD_OFFICE`, `WAREHOUSE`) |
| `log_sales` | **34,589 rows** | Paid checkout transactions totaling **16,550,318 ILS** gross revenue (**14,025,694 ILS** net; `Average Basket Size`: **478.48 ILS**) |
| `Lamas_Israel_2026` | **1,269 localities** | Official Central Bureau of Statistics (`CBS`) population & demographic distribution across Israel |
| `supermarkets_il` | **2,178 stores** | Nationwide supermarket, grocery & mini-market mapping from `OpenStreetMap` across 333 localities |
| `calendar_il_bigquery` | **183 days** | **Custom External Enrichment Table:** Hebrew dates, official holidays & eves, school breaks, emergency events, and daily Yavne temperature/rain classification |

---

## 3. Key Findings & Strategic Recommendations

### A. Customer Segmentation & Breaking the Weekly Growth Ceiling
- Among app users, **352 `Repeat Customers`** generate **91.87% of gross branch revenue** (`15.20M ILS`; `Average Basket Size`: **505.43 ILS**; avg `Dwell Time`: **62.9 min**).
- Alongside them sit **409 `One-Time Customers`** (`2.05%` of revenue; `373.47 ILS` avg basket), **276 `Non-Paying Visitors`**, and **3,596 `No-App Customer` transactions** (`6.08%` of revenue; `279.66 ILS` avg basket).
- **Recommendation:** Because unique weekly shoppers flattened at **~386 customers/week** (`Slope = -0.2451`, `R² = 0.1839`), launch checkout sign-up perks and a Loyalty Club credit card to convert `No-App` buyers and `One-Time Customers` into loyal repeat members.

### B. Dwell Time Value (`+7.41 ILS / min`) & "The Missing Butchery Opportunity"
- `Linear Regression` confirms that **each extra minute spent in the store raises the basket by `+7.41 ILS`** (`R² = 0.9991`, `P-value = 0.0000`).
- Indoor `GPS` analysis revealed **0 customer pings inside the `BUTCHERY` zone** despite 4 full-time butchers on shift — customers stay concentrated in the main supermarket aisles (`968,850` zone pings).
- **Recommendation:** Trigger location-based `Push Promotions` inviting shoppers to visit deep-store zones (`Butchery` and `Bakery`) to extend shopping routes and lift basket size.

### C. Cashier Shift Allocation & Self-Checkout Stations
- Service-time modeling (`3.66 min` per app customer; `2.04 min` per non-app customer with a `20%` buffer) sets a standard capacity of **17 customers/hour per cashier**.
- Midday windows (`12:00–16:00`) run with up to `3.5` surplus cashiers, whereas severe `Bottlenecks` occur on **Friday afternoons (`13:00–14:00`)** (`7` cashiers required vs. `4.4` staffed) and **Thursday evenings (`19:00–21:00`)**.
- **Recommendation:** Reallocate shifts from quiet midday hours to Thursday evenings and Fridays, and deploy **4 `Self-Checkout` stations** to absorb small impulse baskets (`Cash` & `Mobile Pay`).

### D. Supply Chain, Weather Impact & Payroll Audit
- **Supply Chain Alerts:** Detected **3 open Thursdays** (`26/06`, `07/08`, `27/11/2025`) with **zero supplier deliveries**, risking weekend stockouts — recommended automated `06:30 AM` warehouse alerts.
- **Weather & Security Sensitivity:** Stormy/rainy days cut transactions by **-15.0%** and revenue by **-11.9%**, while heatwaves raise transactions by **+4.1%**. The single highest-revenue day (`13/06/2025`, **210,165 ILS**) matched the outbreak of *Operation Rising Lion*.
- **Payroll Audit:** Holiday closures recorded `0` pings (holiday pay only), while **5 mid-week holiday eves** logged transactions until `19:38` and staff pings until `22:00` — flagged for payroll overtime verification.

---

## 4. Statistical Modeling Summary (`Linear Regression`)

| Model Metric | Regression 1: Weekly Unique Customers (`Y`) vs. Week (`X`) | Regression 2: Avg Basket Size (`Y`) vs. Dwell Time Bin (`X`) |
| :--- | :--- | :--- |
| **Sample Size** | `26` full operating weeks | `15` 10-minute dwell bins (`0–9` to `140–149 min`) |
| **Regression Equation** | `Y = -0.2451 * X + 388.96` | `Y = 7.4134 * X + 70.02` |
| **Pearson `r`** | `-0.4288` (weak trend) | `0.9995` (near-perfect positive correlation) |
| **Goodness of Fit (`R²`)** | **`0.1839`** (`18.4%` variance explained) | **`0.9991`** (`99.91%` variance explained) |
| **Statistical Significance (`P-value`)** | `0.0288` | `0.0000` |
| **Business Takeaway** | Branch reached an **`Organic Growth` ceiling** (~`386` weekly shoppers) | Longer **`Dwell Time`** directly drives higher basket value (`+7.41 ILS/min`) |

---

## 5. Live Interactive `BI` Dashboard (`Looker Studio`) & Verified `KPI` Snapshot

🔗 **[Open Live Dashboard (`Looker Studio`)](https://datastudio.google.com/reporting/f222029d-9779-4edf-826c-84a2a2af7fbd)** • 📄 **[Download Full 4-Page Dashboard (`PDF`)](dashboard/Shefa_BaKafa_Executive_Dashboard_EN.pdf)**

### Page 1 — `Welcome` Cover
Opening executive slide introducing the **"Shefa BaKafa"** analytics story (`"Without data, you are just another person with an opinion... The Full Picture into a Complete Story"` — *Shira Steinbuch (Bossga)*).

![Page 1 - Welcome Cover](dashboard/images/cover_page_en.png)

---

### Page 2 — `Customer Tracking` (`Customer Tracking & Store Traffic Monitoring`)

| Executive KPI (`Customer Tracking`) | Verified Value | Quality & Loyalty KPI | Verified Value |
| :--- | :--- | :--- | :--- |
| `Daily Active Customers (DAU)` | **232** | `Payment Conversion Rate (%)` | **73.38%** |
| `Weekly Active Customers (WAU)` | **497** | `Non-Paying Visitor Rate (%)` | **26.62%** |
| `Monthly Active Customers (MAU)` | **741** | `Repeat Customer Share (%)` | **46.25%** |
| `Daily Stickiness (DAU/MAU)` | **31.31%** | `Accurate GPS Pings (%)` | **68.24%** |
| `Weekly Stickiness (WAU/MAU)` | **67.04%** | `Extreme GPS Outliers (%)` | **2.78%** |
| `Weekly Frequency (DAU/WAU)` | **46.70%** | `GPS Reception Rate (%)` | **44.80%** (`+4.80%` vs `40%` target) |

- **10 Interactive Filters:** `Select date range`, `User Group`, `Role / Segment`, `Store Area`, `GPS Accuracy`, `Day of Week`, `Week Number`, `Month`, `Hour`, and `Day / Event Type`.
- **Visual Highlights:** Hourly Store Activity Heatmap (`Sunday`–`Friday`, `05:00`–`23:00`), Weekly Unique Active Customers scatter/trend, Store Visitors Pie (`70.5%` Paying Customers, `25.6%` Non-Paying Visitors, `~4%` Branch Staff), and GPS Pings by Store Area (`Supermarket Floor`: **968,850**; `Cash Registers`: **121,154**; `Parking Lot`: **91,290**; `Butchery`: **60,458**; `Head Office`: **29,408**; `Warehouse`: **1,115**).

![Page 2 - Customer Tracking & Store Traffic Monitoring](dashboard/images/screen1_customer_tracking.png)

---

### Page 3 — `Revenue Metrics` (`Revenue Overview & Payment Methods`)

| Financial KPI (`Revenue Metrics`) | Verified Value | Behavior & Efficiency KPI | Verified Value |
| :--- | :--- | :--- | :--- |
| `Total Revenue (gross)` | **16,550,318 ₪** | `Total Transactions` | **34,589** |
| `Total Revenue (Net)` | **14,025,694 ₪** | `Average Basket Size` | **478.48 ₪** |
| `Avg Daily Revenue` | **109,605 ₪** | `Avg Customer Dwell Time` | **62.4 min** |
| `Avg Weekly Revenue` | **767,233 ₪** | `Avg Revenue per Dwell Minute` | **8.04 ₪** |
| `App Customer Transactions (%)` | **89.60%** | `App Customer Revenue (%)` | **93.92%** |

- **10 Interactive Filters:** `Select date range`, `Day of Week`, `Week Number`, `Month`, `Hour`, `Weather Condition`, `Payment Method`, `Customer Segment`, `Event Type`, and `Dwell Time Range`.
- **Gross Revenue by Payment Method (Live Dashboard Breakdown):** `Credit Card` (**7,885,100.10 ₪**), `Debit Card` (**7,838,184.46 ₪**), `Mobile Pay` (**415,464.70 ₪**), and `Cash` (**411,568.40 ₪**), alongside `Quarter`-to-`Hour` `Drill-Down` revenue trends and the `10-Minute` Dwell Time regression plot.

![Page 3 - Revenue Overview & Payment Methods](dashboard/images/screen2_revenue_overview.png)

---

### Page 4 — `Expansion Map` (`Supermarket Density vs. Population & Expansion Opportunities`)

| National Expansion KPI | Verified Value | City Tier Classification (`101` Cities > 20k) | City Count |
| :--- | :--- | :--- | :--- |
| `Total Localities in Israel` | **1,269** | `Balanced Market` | **48** |
| `Total Supermarkets in Israel` | **2,178** | `Opportunity 0 Supermarkets` | **22** |
| `Cities > 20,000 Residents` | **101** | `Green Light to Open` | **18** |
| `Avg Supermarkets per 10k Residents` | **1.6** | `Competitive Market` (Saturated) | **12** |
| — | — | `Competition Trap` (Do Not Open) | **1** |

- **4 Interactive Filters:** `Select Locality (Map)`, `Has Supermarkets?`, `Recommendation`, and `City (>20k Residents)`.
- **Visual Highlights:** National `Google Maps` bubble layer (`1,269` localities sized by store count and colored by presence), horizontal bar chart by recommendation tier, and a color-coded `101`-city expansion table translated cleanly into English via component-level `CASE` `Calculated Fields` (`Zikhron Ya'akov`, `Yokneam Illit`, `Yehud-Monosson`, `Yavne`, etc.).

![Page 4 - Supermarket Density vs. Population & Expansion Opportunities](dashboard/images/screen3_expansion_map.png)

---

## 6. Repository Structure

| File / Folder | Description |
| :--- | :--- |
| [`Project_Guidelines_EN.md`](Project_Guidelines_EN.md) | Consolidated project specification, dataset schema, analytical scope, and Python bonus requirements |
| [`report/Shefa_Issachar_Analytics_Report_Eliyahu_Zuzut_EN.pdf`](report/Shefa_Issachar_Analytics_Report_Eliyahu_Zuzut_EN.pdf) | **Full Executive & Technical Report (`PDF` & [`DOCX`](report/Shefa_Issachar_Analytics_Report_Eliyahu_Zuzut_EN.docx)):** Methodology, charts, staffing models, regressions & recommendations |
| [`sql/Shefa_Issachar_SQL_Queries_EN.sql`](sql/Shefa_Issachar_SQL_Queries_EN.sql) | **Complete `BigQuery SQL` Script:** `CTEs`, `Window Functions`, behavioral mapping, GPS outlier checks, payroll audit, national ranking & BI queries |
| [`notebooks/Python_Solution_Eliyahu_Zuzut_EN.ipynb`](notebooks/Python_Solution_Eliyahu_Zuzut_EN.ipynb) | **`Python` Jupyter Notebook:** `BigQuery` integration, hourly traffic EDA chart, outlier analysis & `40%` reception validation |
| [`data/calendar_il_bigquery_en.csv`](data/calendar_il_bigquery_en.csv) | **Custom Enrichment Dataset (`183` Days):** Calendar events, expected store status, temperatures, rainfall & weather tiers in Yavne |
| [`presentation/Shefa_Issachar_Yavne_Presentation_EN.pdf`](presentation/Shefa_Issachar_Yavne_Presentation_EN.pdf) | **8-Slide Executive Presentation (`PDF` & [`PPTX`](presentation/Shefa_Issachar_Yavne_Presentation_EN.pptx)):** Executive storytelling deck with embedded live Expansion Map preview |
| [`dashboard/`](dashboard/) | **Live `Looker Studio` Export (`PDF` & `4` High-Res Page Previews):** [`Shefa_BaKafa_Executive_Dashboard_EN.pdf`](dashboard/Shefa_BaKafa_Executive_Dashboard_EN.pdf) and [`dashboard/images/`](dashboard/images/) |
