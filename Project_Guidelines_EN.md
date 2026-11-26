# Project Specification & Guidelines: Retail & Operational Analytics for "Shefa Issachar" (Yavne Branch) & the "Shefa BaKafa" App

## 1. Business Background & Context
Welcome to the **"Shefa Issachar"** supermarket chain. In this project, we step into the role of the chain's **Data Analyst** to help the Yavne Branch Manager (Shira Steinbuch) and the Chain VP (Avichai Gratzian) understand customer and staff behavior, increase revenue, improve the shopping experience, and make data-driven operational and strategic decisions.

Recently, the branch launched a new location-based loyalty app called **"Shefa BaKafa"**. Customers who install the app receive checkout discounts, while the store collects anonymized indoor location signals (`GPS Pings`) to measure store traffic, queues, and operations.

### Core Project Objectives:
1. Perform **Exploratory Data Analysis (`EDA`)** and **Descriptive Statistics** on a multi-table dataset with over 1.3 million records.
2. Write advanced **`BigQuery SQL` queries** for behavioral segmentation, data quality checks, staffing models, and national market analysis.
3. Build and evaluate **`Linear Regression`** models to measure weekly customer growth and the financial value of customer dwell time.
4. Translate data findings into practical recommendations for store management, HR, and Payroll.
5. Build an interactive 3-page **`Looker Studio` BI Dashboard**.
6. Perform complementary data analysis in **`Python`** (`Pandas`, `Matplotlib`, `Seaborn`) and present the story in a concise Executive Presentation.

---

## 2. Dataset Overview & System Rules
The dataset records a full 6-month period from **`01/06/2025` to `30/11/2025`**, capturing device location pings (staff, suppliers, and customers) alongside paid checkout transactions.
*Privacy Note: All user and device IDs in this dataset are synthetic pseudo-identifiers created strictly for analytical purposes.*

### How the App & Store Operate:
- **Unique Identifier:** Every app user (worker, supplier, or customer) has one unique `device_id`.
- **Signal Sampling Rate (`Reception Rate`):** Once a user enters the store parking area, the app sends a location signal once per minute with a **planned reception probability of ~`40%` per minute** (meaning a signal is not recorded every single minute).
- **User Groups in the Branch:**
  - **Store Staff & Suppliers:** Required to use the app for safety and shift monitoring.
  - **App Customers (`repeat_customer` / `one_time_customer`):** Receive discounts and appear in both `geolocation` and `log_sales`.
  - **Non-Paying Visitors (`not_paying`):** Family members shopping together or visitors who left without buying; they appear in `geolocation`, but do **not** appear in `log_sales`.
  - **Non-App Customers (`no_phone`):** Shoppers who pay at checkout without installing the app; they appear in `log_sales` (with `NULL` values for `customer_id` and `dwell_minutes`), and do **not** appear in `geolocation`.
- **Official Store Hours & Supply Schedule:**
  - Sun-Tue: `07:30-21:00` | Wed-Thu: `07:30-22:00` | Friday: `07:00-15:00` | Saturday & Official Holidays: Closed.
  - Regular supplier deliveries arrive on **Mondays and Thursdays around `06:00` AM** (before store opening).

---

## 3. BigQuery Tables (`bqproj26.Final_Project_2026`)

| Table Name | Description | Key Columns |
| :--- | :--- | :--- |
| `geolocation` | Minute-level location pings (~`40%` reception rate) | `device_id`, `lat`, `lon`, `timestamp`, `accuracy_m` (GPS deviation in meters), `role` (staff/customer type), `area` (`PARKING`, `SUPERMARKET`, `CASH_REGISTERS`, `BUTCHERY`, `WAREHOUSE`, `HEAD_OFFICE`) |
| `log_sales` | Paid checkout transactions | `sale_id`, `timestamp`, `customer_id` (joins with `device_id`), `subtotal`, `tax` (`18%`), `total`, `payment_method` (`cash`, `credit_card`, `debit_card`, `mobile_pay`), `dwell_minutes` |
| `Lamas_Israel_2026` | Israeli locality population data (CBS, Sept 2025) | `city_name`, `napa` (district), `total_population` |
| `supermarkets_il` | Supermarkets and grocery stores in Israel (`OpenStreetMap`) | `id`, `lat`, `lon`, `name` (store/chain name), `city` |

---

## 4. Analytical Requirements

### Part 1: Data Presentation & Descriptive Statistics
1. **Single-Variable Analysis:** Create 3 charts showing important patterns or anomalies across 3 individual variables (e.g., dwell time distribution, hourly transaction volume, payment method share) and explain their business meaning.
2. **Multi-Variable Analysis:** Create 3 charts showing relationships between 2 or more variables (e.g., basket size by customer segment, basket size by dwell time, and basket size by hour and payment method).

### Part 2: Business Metrics, Segmentation & Quality Control
1. **Customer Behavioral Segmentation:** Map and compare all 4 customer segments (`repeat_customer`, `one_time_customer`, `not_paying`, `no_phone`).
2. **Internal Staff Segmentation:** Map branch staff by role (`manager`, `cashier`, `butcher`, `general_worker`, `senior_general_worker`, `security_guy`, `delivery_guy`). **Advanced Challenge:** Write behavioral SQL rules to classify every `device_id` **without** using the `role` column.
3. **Outlier Handling & App Performance Analysis:**
   - Count GPS pings with `accuracy_m > 30` meters, find which role has consistent outliers, explain why, and apply a smart handling method (flagging/capping vs. deleting).
   - Test whether the app's actual `Reception Rate` meets the `40%` design target.
   - Identify additional `Outliers` in purchase totals and `Dwell Time`.
4. **Supply Chain Monitoring:** Identify supplier devices (with and without the `role` column) and find scheduled delivery dates when zero suppliers arrived.
5. **Top Loyal Customers:** Identify the `Top 5` most frequent shoppers and the `Top 5` highest-spending shoppers.
6. **Actual Store Operating Hours:** Build a 3-variable **`Heatmap`** connecting hour of day, day of week, and average unique customer devices.

### Part 3: Strategic & Operational Recommendations for Management
1. **National Expansion Strategy:** Recommend where the chain should open its next branch in Israel vs. `Saturated Markets` to avoid (using supermarkets per 10,000 residents and competitor chain presence).
2. **Promotions Timing:** Recommend the best days and hours to run store promotions in Yavne.
3. **HR Shift Scheduling:** Estimate how many cashiers are needed per hour across the week, identify peak `Bottlenecks`, recommend `Self-Checkout` stations, and address low-traffic hours.
4. **Payroll Audit:** Identify dates with zero store activity, peak anomaly dates, and mid-week holiday eve operating hours for the payroll controller.

### Part 4: Statistical Models & Linear Regression
1. **Regression 1 (Weekly Customer Growth):** Weekly `Unique Customers` (Dependent Variable `Y`) vs. Week Number (Independent Variable `X`).
2. **Regression 2 (Value of Dwell Time):** Purchase Amount / `Average Basket Size` (Dependent Variable `Y`) vs. `Dwell Time` in minutes (Independent Variable `X`), including a calculated ratio metric between stay duration and spend.
3. **Model Evaluation:** Calculate and explain `Pearson Correlation`, `R-squared` (`R²`), and `P-value` (`Statistical Significance`), plot `Trend Lines`, provide profit-growth recommendations, and suggest additional external variables for future analysis.

### Part 5: Looker Studio Dashboard & Executive Presentation
- Build an interactive **`Looker Studio`** dashboard (up to 3 pages) with dynamic date/time filters, an hourly-weekly activity `Heatmap`, customer tracking `KPIs`, revenue metrics, and a national expansion map.
- Prepare a clean, business-focused **Executive Presentation** covering methodology, key charts, regression results, dashboard preview, and strategic recommendations.

---

## 5. Complementary Task: Python Data Analytics
Develop a **`Python` Jupyter Notebook** (`Pandas`, `Matplotlib`, `Seaborn`) to:
1. Connect to `BigQuery` and load `geolocation`, `log_sales`, and `supermarkets_il` into `Pandas` DataFrames.
2. Display row counts, column names, and data types for each table.
3. Plot the average number of location transmissions per hour of the day and provide a clear written interpretation.
4. Evaluate GPS quality: calculate the count and percentage of inaccurate pings (`accuracy_m > 30`), and write a reusable Python function that verifies whether customer `Reception Rate` meets the `40%` target.
