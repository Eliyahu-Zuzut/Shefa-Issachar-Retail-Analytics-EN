-- ============================================================================
-- SQL Analysis File: "Shefa BaKafa" App & "Shefa Issachar" Chain (Yavne Branch)
-- Author: Eliyahu Zuzut | Data Analyst
-- ============================================================================
-- All SQL queries are organized in the exact order of the project sections.
-- They support the insights, charts, statistical models, and business
-- recommendations in the main report.
--
-- Data Enrichment Step:
-- Because the dataset covers 6 months (June to November 2025) across different
-- seasons, holidays, and major national events that directly affect customer
-- and staff behavior, I first built an external Hebrew calendar and daily
-- weather table (`calendar_il_bigquery`) and uploaded it to BigQuery:
-- FROM `bqproj26.my_tables.calendar_il_bigquery`
-- ============================================================================


-- ============================================================================
-- PART 1: Descriptive Statistics & Relationships Between Variables
-- ============================================================================

-- 1.1 Distribution of customer dwell time (in 15-minute groups) and share of sales.
-- Used for Bar Chart: Paying app customers' dwell time vs. percentage of transactions.
SELECT
    CASE
        WHEN s.dwell_minutes < 15 THEN '00-14 min'
        WHEN s.dwell_minutes < 30 THEN '15-29 min'
        WHEN s.dwell_minutes < 45 THEN '30-44 min'
        WHEN s.dwell_minutes < 60 THEN '45-59 min'
        WHEN s.dwell_minutes < 75 THEN '60-74 min'
        WHEN s.dwell_minutes < 90 THEN '75-89 min'
        WHEN s.dwell_minutes < 105 THEN '90-104 min'
        WHEN s.dwell_minutes < 120 THEN '105-119 min'
        ELSE '120+ min'
    END AS dwell_bracket,
    COUNT(*) AS transactions_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_of_sales
FROM `bqproj26.Final_Project_2026.log_sales` s
WHERE s.dwell_minutes IS NOT NULL
  AND s.customer_id IN (
      SELECT DISTINCT device_id
      FROM `bqproj26.Final_Project_2026.geolocation`
      WHERE role IN ('repeat_customer', 'one_time_customer')
  )
GROUP BY 1
ORDER BY MIN(s.dwell_minutes);


-- 1.2 Store activity by hour of day (transaction count and share of daily sales).
-- Used for Line Chart: Hour of day vs. total number of checkout transactions.
SELECT
    EXTRACT(HOUR FROM timestamp) AS hour_of_day,
    COUNT(*) AS transactions_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_of_day_sales
FROM `bqproj26.Final_Project_2026.log_sales`
GROUP BY 1
ORDER BY hour_of_day;


-- 1.3 Revenue and transaction distribution by payment method.
-- Used for Bar Chart: Share of total revenue from each payment method.
SELECT
    payment_method,
    COUNT(*) AS transactions_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS pct_transactions,
    ROUND(SUM(total), 2) AS total_revenue_ils,
    ROUND(SUM(total) * 100.0 / SUM(SUM(total)) OVER(), 2) AS pct_revenue
FROM `bqproj26.Final_Project_2026.log_sales`
GROUP BY payment_method
ORDER BY total_revenue_ils DESC;


-- ----------------------------------------------------------------------------
-- Multi-Variable Analysis (2 or More Variables)
-- ----------------------------------------------------------------------------

-- 1.4 Average basket size and transaction count by customer type.
SELECT
    COALESCE(g.role, 'no_phone') AS customer_type,
    COUNT(DISTINCT s.sale_id) AS transactions_count,
    ROUND(AVG(s.total), 2) AS avg_basket_ils
FROM `bqproj26.Final_Project_2026.log_sales` s
LEFT JOIN (
    SELECT DISTINCT device_id, role
    FROM `bqproj26.Final_Project_2026.geolocation`
) g ON s.customer_id = g.device_id
GROUP BY customer_type
ORDER BY avg_basket_ils DESC;


-- 1.5 Relationship between dwell time (10-minute bins) and average basket size.
SELECT
    CAST(FLOOR(s.dwell_minutes / 10) * 10 AS INT64) AS dwell_bin_10min,
    CONCAT(
        CAST(FLOOR(s.dwell_minutes / 10) * 10 AS STRING),
        '-',
        CAST(FLOOR(s.dwell_minutes / 10) * 10 + 9 AS STRING),
        ' min'
    ) AS dwell_range,
    ROUND(AVG(s.total), 2) AS avg_basket_ils
FROM `bqproj26.Final_Project_2026.log_sales` s
WHERE s.dwell_minutes IS NOT NULL
GROUP BY 1, 2
ORDER BY dwell_bin_10min;


-- 1.6 Three-variable relationship: Shopping hour, payment method, and average basket size.
-- Key insight: The sharp jump in credit/debit card basket size comes from late evening
-- family shopping on Thursdays (20:00-21:00), not from Fridays.
SELECT
    EXTRACT(HOUR FROM timestamp) AS sale_hour,
    payment_method,
    ROUND(AVG(total), 2) AS avg_basket_ils
FROM `bqproj26.Final_Project_2026.log_sales`
GROUP BY sale_hour, payment_method
ORDER BY sale_hour ASC, payment_method;


-- ============================================================================
-- PART 2: Business Metrics, Customer/Staff Segmentation & Quality Checks
-- ============================================================================

-- 2.1 Customer Segmentation Mapping:
-- Full profile per customer device (visit days, purchases, total spend, average
-- basket size, and average dwell time) across all 4 customer groups.
-- Important Note: Customers without the app (`no_phone`) have no `device_id`,
-- so each checkout receipt appears as a separate record, even though one real
-- person without the app may visit more than once.
WITH
    geo_users AS (
        SELECT
            device_id AS customer_identifier,
            role AS segment,
            COUNT(DISTINCT DATE(timestamp)) AS store_visit_days,
            COUNT(*) AS total_pings
        FROM `bqproj26.Final_Project_2026.geolocation`
        WHERE role IN ('repeat_customer', 'one_time_customer', 'not_paying')
        GROUP BY 1, 2
    ),
    sales_per_customer AS (
        -- Purchase metrics for customers who installed the app
        SELECT
            customer_id,
            COUNT(*) AS total_purchases,
            ROUND(SUM(total), 2) AS total_spent_ils,
            ROUND(AVG(total), 2) AS avg_basket_ils,
            ROUND(AVG(dwell_minutes), 1) AS avg_dwell_minutes
        FROM `bqproj26.Final_Project_2026.log_sales`
        WHERE customer_id IS NOT NULL
        GROUP BY 1
    ),
    no_phone_users AS (
        -- Customers who paid at checkout without the app (each sale as a separate record)
        SELECT
            CONCAT('no_phone_sale_', sale_id) AS customer_identifier,
            'no_phone' AS segment,
            1 AS store_visit_days,
            0 AS total_pings,
            1 AS total_purchases,
            ROUND(total, 2) AS total_spent_ils,
            ROUND(total, 2) AS avg_basket_ils,
            CAST(NULL AS FLOAT64) AS avg_dwell_minutes
        FROM `bqproj26.Final_Project_2026.log_sales`
        WHERE customer_id IS NULL
    )
-- Combine all customer groups into one sorted list
SELECT
    g.customer_identifier,
    g.segment,
    g.store_visit_days,
    COALESCE(s.total_purchases, 0) AS total_purchases,
    COALESCE(s.total_spent_ils, 0.0) AS total_spent_ils,
    COALESCE(s.avg_basket_ils, 0.0) AS avg_basket_ils,
    s.avg_dwell_minutes
FROM geo_users g
LEFT JOIN sales_per_customer s
    ON g.customer_identifier = s.customer_id
UNION ALL
SELECT
    customer_identifier,
    segment,
    store_visit_days,
    total_purchases,
    total_spent_ils,
    avg_basket_ils,
    avg_dwell_minutes
FROM no_phone_users
ORDER BY total_spent_ils DESC, total_purchases DESC;


-- 2.2 Statistical summary table for each customer segment.
WITH
    app_customers AS (
        SELECT
            g.role AS customer_segment,
            COUNT(DISTINCT g.device_id) AS distinct_devices,
            COUNT(s.sale_id) AS total_transactions,
            CAST(ROUND(SUM(total), 0) AS NUMERIC) AS total_revenue_ils,
            ROUND(COALESCE(AVG(s.total), 0), 2) AS avg_basket_ils,
            ROUND(AVG(s.dwell_minutes), 1) AS avg_dwell_minutes,
            ROUND(AVG(g.active_days), 1) AS avg_visit_days,
            ROUND(COUNT(s.sale_id) / COUNT(DISTINCT g.device_id), 1) AS avg_purchases_per_customer
        FROM (
            SELECT device_id, role, COUNT(DISTINCT DATE(timestamp)) AS active_days
            FROM `bqproj26.Final_Project_2026.geolocation`
            WHERE role IN ('repeat_customer', 'one_time_customer', 'not_paying')
            GROUP BY 1, 2
        ) g
        LEFT JOIN `bqproj26.Final_Project_2026.log_sales` s
            ON g.device_id = s.customer_id
        GROUP BY 1
    ),
    no_phone_customers AS (
        SELECT
            'no_phone' AS customer_segment,
            CAST(NULL AS INT64) AS distinct_devices,
            COUNT(*) AS total_transactions,
            CAST(ROUND(SUM(total), 0) AS NUMERIC) AS total_revenue_ils,
            ROUND(AVG(total), 2) AS avg_basket_ils,
            CAST(NULL AS FLOAT64) AS avg_dwell_minutes,
            CAST(NULL AS FLOAT64) AS avg_visit_days,
            CAST(NULL AS FLOAT64) AS avg_purchases_per_customer
        FROM `bqproj26.Final_Project_2026.log_sales`
        WHERE customer_id IS NULL
    )
SELECT * FROM app_customers
UNION ALL
SELECT * FROM no_phone_customers
ORDER BY total_revenue_ils DESC;


-- 2.3 Internal Staff Segmentation:
-- Summary of work days, total GPS pings, main work area, shift hours, and GPS accuracy per worker device.
SELECT
    CASE g.role
        WHEN 'manager' THEN 'Managers'
        WHEN 'senior_general_worker' THEN 'Senior Staff'
        WHEN 'cashier' THEN 'Cashiers'
        WHEN 'butcher' THEN 'Butchers'
        WHEN 'general_worker' THEN 'General Staff'
        WHEN 'security_guy' THEN 'Security'
        WHEN 'delivery_guy' THEN 'Supply Workers'
    END AS role_category,
    g.device_id,
    COUNT(DISTINCT DATE(g.timestamp)) AS active_work_days,
    COUNT(*) AS total_shift_pings,
    ANY_VALUE(g.area) AS primary_work_area,
    MIN(TIME(g.timestamp)) AS typical_shift_start,
    MAX(TIME(g.timestamp)) AS typical_shift_end,
    ROUND(AVG(g.accuracy_m), 1) AS avg_accuracy_meters
FROM `bqproj26.Final_Project_2026.geolocation` g
WHERE g.role NOT IN ('repeat_customer', 'one_time_customer', 'not_paying')
GROUP BY g.role, g.device_id
ORDER BY
    CASE g.role
        WHEN 'manager' THEN 1
        WHEN 'senior_general_worker' THEN 2
        WHEN 'cashier' THEN 3
        WHEN 'butcher' THEN 4
        WHEN 'general_worker' THEN 5
        WHEN 'security_guy' THEN 6
        WHEN 'delivery_guy' THEN 7
    END,
    g.device_id;


-- 2.4 Bonus Query: Rule-based behavioral classification of every `device_id`
-- (staff, suppliers, and customers) WITHOUT using the `role` column.
WITH
    device_behavioral_features AS (
        SELECT
            device_id,
            COUNT(*) AS total_pings,
            COUNT(DISTINCT DATE(timestamp)) AS active_days,
            ROUND(COUNT(*) / COUNT(DISTINCT DATE(timestamp)), 1) AS avg_pings_per_day,
            MIN(TIME(timestamp)) AS earliest_time,
            MAX(TIME(timestamp)) AS latest_time,
            -- Share of time spent in each area of the branch
            ROUND(COUNTIF(area = 'HEAD_OFFICE') * 100.0 / COUNT(*), 1) AS pct_in_office,
            ROUND(COUNTIF(area = 'BUTCHERY') * 100.0 / COUNT(*), 1) AS pct_in_butchery,
            ROUND(COUNTIF(area = 'WAREHOUSE') * 100.0 / COUNT(*), 1) AS pct_in_warehouse,
            ROUND(COUNTIF(area = 'CASH_REGISTERS') * 100.0 / COUNT(*), 1) AS pct_in_cash_registers,
            ROUND(COUNTIF(area = 'SUPERMARKET') * 100.0 / COUNT(*), 1) AS pct_in_supermarket,
            ROUND(COUNTIF(area = 'PARKING') * 100.0 / COUNT(*), 1) AS pct_in_parking
        FROM `bqproj26.Final_Project_2026.geolocation`
        GROUP BY 1
    ),
    sales_behavior AS (
        SELECT
            customer_id,
            COUNT(*) AS total_sales
        FROM `bqproj26.Final_Project_2026.log_sales`
        WHERE customer_id IS NOT NULL
        GROUP BY 1
    )
SELECT
    d.device_id,
    d.active_days,
    d.avg_pings_per_day,
    COALESCE(s.total_sales, 0) AS total_purchases_count,
    CASE
        WHEN d.pct_in_office >= 50 THEN 'manager'
        WHEN d.pct_in_butchery >= 50 THEN 'butcher'
        WHEN d.pct_in_warehouse >= 50 THEN 'delivery_guy'
        WHEN d.pct_in_cash_registers >= 80 AND d.avg_pings_per_day >= 100 THEN 'cashier'
        WHEN d.pct_in_parking >= 80 AND d.avg_pings_per_day >= 100 THEN 'security_guy'
        WHEN d.pct_in_supermarket >= 80
             AND d.avg_pings_per_day >= 100
             AND d.active_days >= 100 THEN 'senior_general_worker'
        WHEN d.pct_in_supermarket >= 80 AND d.avg_pings_per_day >= 100 THEN 'general_worker'
        WHEN COALESCE(s.total_sales, 0) = 0 THEN 'not_paying'
        WHEN s.total_sales >= 10 THEN 'repeat_customer'
        ELSE 'one_time_customer'
    END AS predicted_role
FROM device_behavioral_features d
LEFT JOIN sales_behavior s
    ON d.device_id = s.customer_id
ORDER BY predicted_role, d.device_id;


-- 2.5 GPS Accuracy Outliers: Count and share of pings with `accuracy_m > 30` meters.
SELECT
    COUNT(*) AS total_pings_count,
    COUNTIF(accuracy_m > 30) AS outliers_count_above_30m,
    COUNTIF(accuracy_m <= 30) AS normal_pings_count,
    ROUND(COUNTIF(accuracy_m > 30) * 100.0 / COUNT(*), 2) AS pct_outliers_above_30m,
    ROUND(MIN(accuracy_m), 1) AS min_accuracy_meters,
    ROUND(MAX(accuracy_m), 1) AS max_accuracy_meters,
    ROUND(AVG(accuracy_m), 1) AS avg_accuracy_meters
FROM `bqproj26.Final_Project_2026.geolocation`;


-- 2.6 Finding the role with consistent GPS accuracy outliers:
-- Security guards (`security_guy`) have the highest outlier rate (88.65%), likely due to
-- concrete shielding in the parking area, standing on the boundary between the parking lot
-- and store entrance, and interference from their security scanning equipment.
-- Frequent movement across multiple zones (such as the branch manager and butchers) also raises outlier rates.
SELECT
    role,
    COUNT(*) AS total_pings,
    COUNTIF(accuracy_m > 30) AS high_acc_outliers_count,
    ROUND(COUNTIF(accuracy_m > 30) * 100.0 / COUNT(*), 2) AS pct_outliers,
    ROUND(AVG(accuracy_m), 1) AS avg_accuracy_m,
    ROUND(MAX(accuracy_m), 1) AS max_accuracy_m,
    ROUND(MIN(accuracy_m), 1) AS min_accuracy_m
FROM `bqproj26.Final_Project_2026.geolocation`
GROUP BY role
ORDER BY pct_outliers DESC;


-- 2.7 Flagging and capping GPS outliers instead of deleting records:
-- Deleting outliers would erase 88.65% of security guard attendance data!
-- Instead, we create reliability flags (`is_gps_reliable`), cap extreme values (`capped_accuracy_m`),
-- and assign clear accuracy tiers.
SELECT
    device_id,
    timestamp,
    lat,
    lon,
    area,
    role,
    accuracy_m AS raw_accuracy_m,
    -- Reliability flag for location-sensitive analysis
    CASE
        WHEN accuracy_m <= 30 THEN TRUE
        ELSE FALSE
    END AS is_gps_reliable,
    LEAST(accuracy_m, 50.0) AS capped_accuracy_m,
    CASE
        WHEN accuracy_m <= 30 THEN 'Accurate (Up to 30m)'
        WHEN accuracy_m <= 50 THEN 'Moderate Deviation (31-50m)'
        ELSE 'Extreme Deviation (Security / Outlier)'
    END AS accuracy_tier
FROM `bqproj26.Final_Project_2026.geolocation`;


-- 2.8 App Performance Check: Testing actual GPS reception rate against the 40% design target.
WITH
    customer_visits AS (
        -- Step 1: Visit duration in minutes and actual GPS ping count per visit
        SELECT
            device_id,
            role,
            DATE(timestamp) AS visit_date,
            MIN(timestamp) AS visit_start,
            MAX(timestamp) AS visit_end,
            TIMESTAMP_DIFF(MAX(timestamp), MIN(timestamp), MINUTE) + 1 AS duration_minutes,
            COUNT(*) AS pings_count
        FROM `bqproj26.Final_Project_2026.geolocation`
        GROUP BY 1, 2, 3
        -- Exclude very short visits (< 5 min) to avoid division distortion
        HAVING duration_minutes >= 5
    )
-- Step 2: Average reception rate per role and overall weighted average
SELECT
    role AS customer_segment,
    ROUND(AVG(pings_count * 100.0 / duration_minutes), 2) AS avg_reception_rate_pct
FROM customer_visits
GROUP BY role
UNION ALL
SELECT
    'All Users (Overall Average)' AS customer_segment,
    ROUND(AVG(pings_count * 100.0 / duration_minutes), 2) AS avg_reception_rate_pct
FROM customer_visits;


-- 2.9 Bonus Query: Additional outliers in transaction amounts and dwell times.
WITH
    sales_statistics AS (
        SELECT
            ROUND(AVG(total), 2) AS mean_total,
            ROUND(STDDEV(total), 2) AS std_total,
            ROUND(AVG(dwell_minutes), 2) AS mean_dwell,
            ROUND(STDDEV(dwell_minutes), 2) AS std_dwell
        FROM `bqproj26.Final_Project_2026.log_sales`
        WHERE dwell_minutes IS NOT NULL
    )
SELECT
    -- 1. High-spend outliers above 3 standard deviations (> ~1,240 ILS)
    COUNTIF(s.total > (stat.mean_total + 3 * stat.std_total)) AS extreme_high_spend_outliers,
    ROUND(
        MIN(CASE WHEN s.total > (stat.mean_total + 3 * stat.std_total) THEN s.total END),
        2
    ) AS min_high_spend_outlier,
    ROUND(MAX(s.total), 2) AS max_spend_in_data,
    -- 2. Ultra-short visits of exactly 1 minute
    COUNTIF(s.dwell_minutes = 1.0) AS min_dwell_1min_count,
    -- 3. Extended stays over 2 hours (120+ minutes)
    COUNTIF(s.dwell_minutes >= 120.0) AS long_dwell_over_2hours_count,
    ROUND(MAX(s.dwell_minutes), 1) AS max_dwell_in_data
FROM `bqproj26.Final_Project_2026.log_sales` s
CROSS JOIN sales_statistics stat
WHERE s.dwell_minutes IS NOT NULL;


-- 2.10 Supply Chain Analysis: Identifying supplier devices (`delivery_guy`).
SELECT
    device_id,
    COUNT(*) AS total_pings,
    COUNT(DISTINCT DATE(timestamp)) AS active_days,
    MIN(TIME(timestamp)) AS first_ping_time,
    MAX(TIME(timestamp)) AS last_ping_time,
    ROUND(AVG(accuracy_m), 2) AS avg_accuracy_m,
    COUNT(DISTINCT area) AS unique_areas,
    STRING_AGG(DISTINCT area, ', ') AS areas_visited
FROM `bqproj26.Final_Project_2026.geolocation`
WHERE role = 'delivery_guy'
GROUP BY device_id
ORDER BY device_id;


-- 2.11 Bonus Query: Identifying supplier devices by area and early-morning schedule WITHOUT `role`.
WITH device_features AS (
    SELECT
        device_id,
        COUNT(*) AS total_pings,
        -- Share of pings inside the warehouse
        COUNTIF(area = 'WAREHOUSE') / COUNT(*) AS warehouse_ratio,
        -- Share of pings before 07:00 AM
        COUNTIF(EXTRACT(HOUR FROM timestamp) < 7) / COUNT(*) AS early_morning_ratio,
        -- Share of pings on Mondays (2) and Thursdays (5)
        COUNTIF(EXTRACT(DAYOFWEEK FROM timestamp) IN (2, 5)) / COUNT(*) AS mon_thu_ratio,
        MIN(TIME(timestamp)) AS min_time,
        MAX(TIME(timestamp)) AS max_time,
        COUNT(DISTINCT DATE(timestamp)) AS active_days
    FROM `bqproj26.Final_Project_2026.geolocation`
    GROUP BY device_id
)
SELECT
    device_id,
    CASE
        WHEN warehouse_ratio >= 0.90
         AND early_morning_ratio >= 0.90
         AND mon_thu_ratio = 1.0
        THEN 'delivery_guy'
        ELSE 'other'
    END AS predicted_role,
    total_pings,
    ROUND(warehouse_ratio * 100, 1) AS pct_warehouse,
    ROUND(early_morning_ratio * 100, 1) AS pct_early_morning,
    active_days,
    min_time,
    max_time
FROM device_features
WHERE warehouse_ratio >= 0.90 AND early_morning_ratio >= 0.90
ORDER BY device_id;


-- 2.12 Detecting missed supplier deliveries on scheduled Monday/Thursday mornings:
-- Out of 5 missed dates, 2 were official closed holidays (Shavuot & Yom Kippur),
-- while 3 were open Thursdays (26/06, 07/08, 27/11/2025) where no supplier arrived,
-- hurting fresh weekend inventory.
WITH planned_deliveries AS (
    SELECT
        date_key,
        day_of_week_num,
        day_name_he,
        event_name,
        expected_store_status,
        is_rest_day_il
    FROM `bqproj26.my_tables.calendar_il_bigquery`
    WHERE date_key BETWEEN '2025-06-01' AND '2025-11-30'
      AND day_of_week_num IN (2, 5) -- Mondays (2) and Thursdays (5)
),
actual_deliveries AS (
    SELECT
        DATE(timestamp) AS delivery_date,
        COUNT(DISTINCT device_id) AS delivery_devices,
        COUNT(*) AS delivery_pings
    FROM `bqproj26.Final_Project_2026.geolocation`
    WHERE role = 'delivery_guy'
    GROUP BY delivery_date
)
SELECT
    p.date_key AS scheduled_date,
    p.day_name_he AS day_of_week,
    p.expected_store_status,
    p.event_name,
    p.is_rest_day_il,
    COALESCE(a.delivery_pings, 0) AS actual_pings,
    COALESCE(a.delivery_devices, 0) AS actual_suppliers,
    CASE
        WHEN p.expected_store_status = 'Closed' THEN 'Store Closed (Official Holiday - Valid Absence)'
        ELSE 'Supply Failure (Store Open - Zero Suppliers Arrived)'
    END AS operational_diagnosis
FROM planned_deliveries p
LEFT JOIN actual_deliveries a ON p.date_key = a.delivery_date
WHERE a.delivery_date IS NULL
ORDER BY p.date_key;


-- 2.13 Top Loyal Customers:
-- a. Top 6 most frequent visitors (5th and 6th place are tied at 97 visits;
-- total spend is included as a tie-breaker).
SELECT
    customer_id,
    COUNT(sale_id) AS total_count_sale,
    ROUND(SUM(total), 2) AS total_spent
FROM `bqproj26.Final_Project_2026.log_sales`
GROUP BY customer_id
HAVING customer_id IS NOT NULL
ORDER BY total_count_sale DESC
LIMIT 6;

-- b. Top 5 highest-spending customers overall.
SELECT
    customer_id,
    ROUND(SUM(total), 2) AS total_purchase
FROM `bqproj26.Final_Project_2026.log_sales`
GROUP BY customer_id
HAVING customer_id IS NOT NULL
ORDER BY total_purchase DESC
LIMIT 5;


-- 2.14 Actual Store Activity Hours (3-Variable Heatmap Table):
-- Average unique app customers per hour across days of the week (Sunday to Friday).
WITH hours_grid AS (
    SELECT hour_of_day, FORMAT('%02d:00', hour_of_day) AS hour_label
    FROM UNNEST(GENERATE_ARRAY(7, 22)) AS hour_of_day
),
daily_hourly_customers AS (
    SELECT
        EXTRACT(DAYOFWEEK FROM timestamp) AS day_num,
        EXTRACT(HOUR FROM timestamp) AS hour_of_day,
        DATE(timestamp) AS visit_date,
        COUNT(DISTINCT device_id) AS unique_devices_in_hour
    FROM `bqproj26.Final_Project_2026.geolocation`
    WHERE role IN ('repeat_customer', 'one_time_customer')
    GROUP BY day_num, hour_of_day, visit_date
),
avg_by_day_hour AS (
    SELECT
        day_num,
        hour_of_day,
        ROUND(AVG(unique_devices_in_hour), 1) AS avg_customers
    FROM daily_hourly_customers
    GROUP BY day_num, hour_of_day
)
SELECT
    h.hour_label AS `Hour`,
    COALESCE(MAX(CASE WHEN a.day_num = 1 THEN a.avg_customers END), 0) AS `Sunday`,
    COALESCE(MAX(CASE WHEN a.day_num = 2 THEN a.avg_customers END), 0) AS `Monday`,
    COALESCE(MAX(CASE WHEN a.day_num = 3 THEN a.avg_customers END), 0) AS `Tuesday`,
    COALESCE(MAX(CASE WHEN a.day_num = 4 THEN a.avg_customers END), 0) AS `Wednesday`,
    COALESCE(MAX(CASE WHEN a.day_num = 5 THEN a.avg_customers END), 0) AS `Thursday`,
    COALESCE(MAX(CASE WHEN a.day_num = 6 THEN a.avg_customers END), 0) AS `Friday`
FROM hours_grid h
LEFT JOIN avg_by_day_hour a ON h.hour_of_day = a.hour_of_day
GROUP BY h.hour_of_day, h.hour_label
ORDER BY h.hour_of_day;


-- ============================================================================
-- PART 3: Business Recommendations for Chain & Branch Management (Option 3B)
-- ============================================================================

-- 3.1 National Expansion Strategy: Ranking Israeli cities by supermarkets per 10,000 residents
-- and dominant competitor chains.
WITH raw_chains AS (
    -- Standardize supermarket chain names per city
    SELECT
        TRIM(s.city) AS city,
        CASE
            WHEN REGEXP_CONTAINS(s.name, r'(?i)שופרסל|יש חסד|יש בשכונה|Shufersal') THEN 'Shufersal / Yesh'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)רמי לוי') THEN 'Rami Levy'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)אושר עד') THEN 'Osher Ad'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)יינות ביתן|מגה') THEN 'Yeinot Bitan / Mega'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)יוחננוף') THEN 'Yochananof'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)מחסני השוק') THEN 'Machsanei HaShuk'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)ויקטורי') THEN 'Victory'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)AM:PM') THEN 'AM:PM'
            WHEN s.name IS NULL OR TRIM(s.name) = '' THEN 'Unnamed (Local Grocery)'
            ELSE 'Private Supermarket / Other'
        END AS chain_name
    FROM `bqproj26.Final_Project_2026.supermarkets_il` s
),
chain_counts AS (
    SELECT
        city,
        chain_name,
        COUNT(*) AS branches_count
    FROM raw_chains
    GROUP BY city, chain_name
),
ranked_chains AS (
    SELECT
        city,
        chain_name,
        branches_count,
        -- Rank major national chains first to identify the dominant competitor in each city
        ROW_NUMBER() OVER(
            PARTITION BY city
            ORDER BY
                CASE WHEN chain_name NOT IN ('Unnamed (Local Grocery)', 'Private Supermarket / Other') THEN 1 ELSE 2 END,
                branches_count DESC
        ) AS rank_in_city,
        CONCAT(chain_name, ' (', CAST(branches_count AS STRING), ')') AS chain_summary_item
    FROM chain_counts
),
city_competition AS (
    SELECT
        city,
        MAX(CASE WHEN rank_in_city = 1 THEN chain_name END) AS dominant_chain,
        MAX(CASE WHEN rank_in_city = 1 THEN branches_count END) AS dominant_chain_branches,
        STRING_AGG(chain_summary_item, ', ' ORDER BY branches_count DESC) AS all_chains_in_city
    FROM ranked_chains
    GROUP BY city
)
SELECT
    l.city_name,
    l.total_population,
    COUNT(s.id) AS supermarkets_count,
    COALESCE(ROUND(l.total_population / NULLIF(COUNT(s.id), 0), 0), l.total_population) AS people_per_supermarket,
    ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) AS supermarkets_per_10k,
    COALESCE(c.dominant_chain, 'No Supermarkets in City') AS dominant_chain,
    COALESCE(c.dominant_chain_branches, 0) AS dominant_chain_branches,
    COALESCE(c.all_chains_in_city, 'No Mapped Competitors') AS competitors_breakdown,
    CASE
        WHEN COUNT(s.id) = 0
            THEN '1. Opportunity: 0 Supermarkets in City (Zero Chain Competition)'
        WHEN ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) < 1.0
         AND COALESCE(c.dominant_chain_branches, 0) <= 1
            THEN '2. Green Light to Open: Severe Shortage + No Blocking Chain'
        WHEN ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) < 1.0
         AND c.dominant_chain NOT IN ('Unnamed (Local Grocery)', 'Private Supermarket / Other')
         AND c.dominant_chain_branches >= 3
            THEN '3. Competition Trap (Do Not Open): Few Stores but Strong Dominant Chain'
        WHEN ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) >= 3.5
            THEN '5. Saturated Market (Do Not Open): High Store Density per Capita'
        ELSE '4. Balanced Market / Moderate Competition'
    END AS executive_recommendation
FROM `bqproj26.Final_Project_2026.Lamas_Israel_2026` l
LEFT JOIN `bqproj26.Final_Project_2026.supermarkets_il` s
    ON TRIM(l.city_name) = TRIM(s.city)
LEFT JOIN city_competition c
    ON TRIM(l.city_name) = c.city
WHERE l.total_population >= 10000
GROUP BY
    l.city_name,
    l.total_population,
    c.dominant_chain,
    c.dominant_chain_branches,
    c.all_chains_in_city
ORDER BY
    supermarkets_per_10k ASC,
    l.total_population DESC;


-- 3.2 Highly Saturated Cities (Cities >= 20,000 residents where opening a new branch is not recommended).
SELECT
    l.city_name,
    l.total_population,
    COUNT(s.id) AS supermarkets_count,
    ROUND(l.total_population / COUNT(s.id), 0) AS people_per_supermarket,
    ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) AS supermarkets_per_10k,
    'Highly Saturated Market - Do Not Open' AS recommendation
FROM `bqproj26.Final_Project_2026.Lamas_Israel_2026` l
JOIN `bqproj26.Final_Project_2026.supermarkets_il` s
    ON TRIM(l.city_name) = TRIM(s.city)
WHERE l.total_population >= 20000
GROUP BY l.city_name, l.total_population
ORDER BY supermarkets_per_10k DESC;


-- 3.3 Best Days for Store Promotions (Comparing daily average traffic, transactions, and revenue).
WITH open_days AS (
    SELECT date_key, day_of_week_num, day_name_he
    FROM `bqproj26.my_tables.calendar_il_bigquery`
    WHERE date_key BETWEEN '2025-06-01' AND '2025-11-30'
      AND expected_store_status != 'Closed'
),
daily_sales AS (
    SELECT
        DATE(timestamp) AS sale_date,
        COUNT(*) AS tx_count,
        SUM(total) AS daily_revenue,
        AVG(total) AS avg_basket
    FROM `bqproj26.Final_Project_2026.log_sales`
    GROUP BY sale_date
),
daily_customers AS (
    SELECT
        DATE(timestamp) AS visit_date,
        COUNT(DISTINCT CASE
            WHEN role IN ('repeat_customer', 'one_time_customer', 'not_paying') THEN device_id
        END) AS unique_app_customers
    FROM `bqproj26.Final_Project_2026.geolocation`
    GROUP BY visit_date
)
SELECT
    o.day_of_week_num,
    o.day_name_he,
    COUNT(o.date_key) AS total_open_days,
    ROUND(AVG(c.unique_app_customers), 1) AS avg_daily_app_customers,
    ROUND(AVG(s.tx_count), 1) AS avg_daily_transactions,
    ROUND(AVG(s.daily_revenue), 0) AS avg_daily_revenue_ils,
    ROUND(AVG(s.avg_basket), 1) AS avg_basket_ils
FROM open_days o
LEFT JOIN daily_sales s ON o.date_key = s.sale_date
LEFT JOIN daily_customers c ON o.date_key = c.visit_date
GROUP BY o.day_of_week_num, o.day_name_he
ORDER BY o.day_of_week_num;


-- 3.4 HR Shift Scheduling - Step 1: Calculating Cashier Service Capacity per Hour
-- (adjusting for 40% GPS ping probability, basket size ratio for `no_phone` customers, and a 20% safety buffer).
WITH customer_checkout AS (
    SELECT
        s.sale_id,
        s.customer_id,
        s.total,
        COUNT(g.timestamp) AS reg_pings,
        COALESCE(TIMESTAMP_DIFF(s.timestamp, MIN(g.timestamp), SECOND) / 60.0, 0) AS mins_to_pay
    FROM `bqproj26.Final_Project_2026.log_sales` s
    LEFT JOIN `bqproj26.Final_Project_2026.geolocation` g
        ON s.customer_id = g.device_id
       AND DATE(s.timestamp) = DATE(g.timestamp)
       AND g.area = 'CASH_REGISTERS'
    GROUP BY s.sale_id, s.customer_id, s.total, s.timestamp
),
base_metrics AS (
    SELECT
        AVG(CASE WHEN customer_id IS NOT NULL THEN (reg_pings / 0.40) + mins_to_pay END) AS net_mins_app,
        AVG(CASE WHEN customer_id IS NOT NULL THEN total END) AS avg_basket_app,
        AVG(CASE WHEN customer_id IS NULL THEN total END) AS avg_basket_no_phone
    FROM customer_checkout
)
SELECT
    ROUND(avg_basket_app, 2) AS avg_basket_app_ils,
    ROUND(avg_basket_no_phone, 2) AS avg_basket_no_phone_ils,
    ROUND(net_mins_app, 2) AS net_service_mins_app,
    ROUND(net_mins_app * (avg_basket_no_phone / avg_basket_app), 2) AS net_service_mins_no_phone,
    ROUND(net_mins_app * 1.20, 2) AS gross_mins_app_with_safety,
    ROUND(net_mins_app * (avg_basket_no_phone / avg_basket_app) * 1.20, 2) AS gross_mins_no_phone_with_safety,
    ROUND(60.0 / (net_mins_app * 1.20), 1) AS max_app_customers_per_cashier_hour,
    ROUND(60.0 / (net_mins_app * (avg_basket_no_phone / avg_basket_app) * 1.20), 1) AS max_no_phone_customers_per_cashier_hour
FROM base_metrics;


-- 3.5 HR Shift Scheduling - Step 2: Actual Active Cashiers vs. Required Cashiers by Hour and Day Group.
WITH store_hourly_staff AS (
    SELECT
        DATE(timestamp) AS work_date,
        EXTRACT(DAYOFWEEK FROM timestamp) AS day_of_week_num,
        EXTRACT(HOUR FROM timestamp) AS hr,
        COUNT(DISTINCT CASE WHEN role = 'cashier' THEN device_id END) AS active_cashiers
    FROM `bqproj26.Final_Project_2026.geolocation`
    WHERE (EXTRACT(DAYOFWEEK FROM timestamp) IN (1, 2, 3) AND TIME(timestamp) BETWEEN '07:30:00' AND '21:00:00')
       OR (EXTRACT(DAYOFWEEK FROM timestamp) IN (4, 5)    AND TIME(timestamp) BETWEEN '07:30:00' AND '22:00:00')
       OR (EXTRACT(DAYOFWEEK FROM timestamp) = 6          AND TIME(timestamp) BETWEEN '07:00:00' AND '15:00:00')
    GROUP BY 1, 2, 3
),
hourly_sales AS (
    SELECT
        DATE(timestamp) AS work_date,
        EXTRACT(HOUR FROM timestamp) AS hr,
        COUNTIF(customer_id IS NOT NULL) AS app_customers,
        COUNTIF(customer_id IS NULL) AS no_phone_customers,
        COUNT(sale_id) AS total_customers
    FROM `bqproj26.Final_Project_2026.log_sales`
    GROUP BY 1, 2
)
SELECT
    CASE
        WHEN g.day_of_week_num IN (1, 2, 3) THEN '1. Sun-Tue (07:30-21:00)'
        WHEN g.day_of_week_num IN (4, 5)    THEN '2. Wed-Thu (07:30-22:00)'
        WHEN g.day_of_week_num = 6          THEN '3. Friday (07:00-15:00)'
    END AS day_group,
    g.hr AS hour_num,
    FORMAT('%02d:00', g.hr) AS hour_slot,
    ROUND(AVG(COALESCE(s.app_customers, 0)), 1) AS avg_app_customers,
    ROUND(AVG(COALESCE(s.no_phone_customers, 0)), 1) AS avg_no_phone_customers,
    ROUND(AVG(COALESCE(s.total_customers, 0)), 1) AS avg_total_customers,
    -- Required work minutes (3.66 min per app basket, 2.04 min per non-app basket)
    ROUND(AVG(COALESCE(s.app_customers, 0)) * 3.66 + AVG(COALESCE(s.no_phone_customers, 0)) * 2.04, 1) AS required_work_minutes,
    CAST(CEIL((AVG(COALESCE(s.app_customers, 0)) * 3.66 + AVG(COALESCE(s.no_phone_customers, 0)) * 2.04) / 60.0) AS INT64) AS required_cashiers,
    ROUND(AVG(g.active_cashiers), 1) AS actual_cashiers,
    -- Cashier gap (Negative = Shortage / Bottleneck, Positive = Extra Staff)
    CAST(
        ROUND(AVG(g.active_cashiers), 0) -
        CEIL((AVG(COALESCE(s.app_customers, 0)) * 3.66 + AVG(COALESCE(s.no_phone_customers, 0)) * 2.04) / 60.0)
        AS INT64
    ) AS cashier_gap,
    CASE
        WHEN ROUND(AVG(g.active_cashiers), 0) -
             CEIL((AVG(COALESCE(s.app_customers, 0)) * 3.66 + AVG(COALESCE(s.no_phone_customers, 0)) * 2.04) / 60.0) < 0
            THEN 'Cashier Shortage (Bottleneck)'
        WHEN ROUND(AVG(g.active_cashiers), 0) -
             CEIL((AVG(COALESCE(s.app_customers, 0)) * 3.66 + AVG(COALESCE(s.no_phone_customers, 0)) * 2.04) / 60.0) >= 2
            THEN 'Overstaffed (Idle Capacity)'
        ELSE 'Balanced Staffing'
    END AS staffing_status
FROM store_hourly_staff g
LEFT JOIN hourly_sales s
    ON g.work_date = s.work_date AND g.hr = s.hr
GROUP BY 1, 2, 3
ORDER BY 1, 2;


-- 3.6 Daily Revenue Combined with Calendar Events and Weather Conditions.
SELECT
    DATE(s.timestamp) AS sale_date,
    ROUND(SUM(s.total), 2) AS daily_total_sales,
    c.event_name,
    c.weather_status_he,
    c.day_name_he,
    c.day_of_week_num
FROM `bqproj26.Final_Project_2026.log_sales` s
LEFT JOIN `bqproj26.my_tables.calendar_il_bigquery` c
    ON DATE(s.timestamp) = c.date_key
GROUP BY
    sale_date,
    c.event_name,
    c.weather_status_he,
    c.day_name_he,
    c.day_of_week_num
ORDER BY sale_date ASC;


-- 3.7 Payroll Audit Queries:
-- a. Closed days (zero activity) and mid-week holiday eves (`Open_Short`) that operated until late night.
WITH daily_sales AS (
    SELECT
        DATE(timestamp) AS work_date,
        COUNT(sale_id) AS total_tx,
        ROUND(SUM(total), 0) AS total_revenue,
        MIN(FORMAT_TIMESTAMP('%H:%M', timestamp)) AS first_sale_time,
        MAX(FORMAT_TIMESTAMP('%H:%M', timestamp)) AS last_sale_time
    FROM `bqproj26.Final_Project_2026.log_sales`
    GROUP BY work_date
),
daily_geo AS (
    SELECT
        DATE(timestamp) AS work_date,
        COUNT(*) AS total_pings,
        COUNT(DISTINCT CASE
            WHEN role NOT IN ('repeat_customer', 'one_time_customer', 'not_paying', 'delivery_guy') THEN device_id
        END) AS active_staff_count,
        MIN(FORMAT_TIMESTAMP('%H:%M', timestamp)) AS first_staff_ping,
        MAX(FORMAT_TIMESTAMP('%H:%M', timestamp)) AS last_staff_ping
    FROM `bqproj26.Final_Project_2026.geolocation`
    GROUP BY work_date
)
SELECT
    c.date_key AS date,
    c.hebrew_date,
    c.day_name_he,
    c.event_name,
    c.event_type,
    c.expected_store_status,
    COALESCE(s.total_tx, 0) AS total_tx,
    COALESCE(g.total_pings, 0) AS total_pings,
    COALESCE(g.active_staff_count, 0) AS staff_count,
    COALESCE(s.first_sale_time, 'No Sales') AS first_sale,
    COALESCE(s.last_sale_time, 'No Sales') AS last_sale,
    COALESCE(g.first_staff_ping, 'No Staff Pings') AS first_ping,
    COALESCE(g.last_staff_ping, 'No Staff Pings') AS last_ping,
    CASE
        WHEN COALESCE(s.total_tx, 0) = 0 AND c.day_of_week_num = 7
            THEN '1. Closed - Weekly Shabbat Rest (0 Activity)'
        WHEN COALESCE(s.total_tx, 0) = 0 AND c.day_of_week_num != 7
            THEN '2. Closed - Mid-Week Official Holiday (Holiday Pay Only)'
        WHEN c.expected_store_status = 'Open_Short' AND c.day_of_week_num BETWEEN 1 AND 5
            THEN '3. Payroll Alert! Holiday Eve Operated Full Evening Hours Instead of Short Shift'
    END AS payroll_audit_status
FROM `bqproj26.my_tables.calendar_il_bigquery` c
LEFT JOIN daily_sales s ON c.date_key = s.work_date
LEFT JOIN daily_geo g ON c.date_key = g.work_date
WHERE (COALESCE(s.total_tx, 0) = 0 AND c.day_of_week_num != 7)
   OR (c.expected_store_status = 'Open_Short' AND c.day_of_week_num BETWEEN 1 AND 5)
ORDER BY payroll_audit_status, c.date_key;


-- b. Peak Anomaly Days: Dates with unusually high revenue compared to the same day of week average.
WITH daily_metrics AS (
    SELECT
        DATE(s.timestamp) AS work_date,
        COUNT(s.sale_id) AS tx_count,
        ROUND(SUM(s.total), 0) AS daily_revenue
    FROM `bqproj26.Final_Project_2026.log_sales` s
    GROUP BY work_date
),
daily_staff AS (
    SELECT
        DATE(timestamp) AS work_date,
        COUNT(*) AS total_pings,
        COUNT(DISTINCT CASE
            WHEN role NOT IN ('repeat_customer', 'one_time_customer', 'not_paying', 'delivery_guy') THEN device_id
        END) AS staff_count
    FROM `bqproj26.Final_Project_2026.geolocation`
    GROUP BY work_date
),
compared_to_dow AS (
    SELECT
        c.date_key AS date,
        c.hebrew_date,
        c.day_of_week_num,
        c.day_name_he,
        c.event_name,
        c.event_type,
        m.tx_count,
        ROUND(AVG(m.tx_count) OVER(PARTITION BY c.day_of_week_num), 1) AS dow_avg_tx,
        m.daily_revenue,
        ROUND(AVG(m.daily_revenue) OVER(PARTITION BY c.day_of_week_num), 0) AS dow_avg_rev,
        ROUND(((m.daily_revenue - AVG(m.daily_revenue) OVER(PARTITION BY c.day_of_week_num))
               / AVG(m.daily_revenue) OVER(PARTITION BY c.day_of_week_num)) * 100, 1) AS rev_excess_pct,
        ROUND(((m.tx_count - AVG(m.tx_count) OVER(PARTITION BY c.day_of_week_num))
               / AVG(m.tx_count) OVER(PARTITION BY c.day_of_week_num)) * 100, 1) AS tx_excess_pct,
        st.staff_count,
        st.total_pings
    FROM `bqproj26.my_tables.calendar_il_bigquery` c
    JOIN daily_metrics m ON c.date_key = m.work_date
    LEFT JOIN daily_staff st ON c.date_key = st.work_date
)
SELECT
    date,
    hebrew_date,
    day_name_he,
    event_name,
    event_type,
    tx_count,
    dow_avg_tx,
    CONCAT('+', CAST(tx_excess_pct AS STRING), '%') AS tx_jump,
    daily_revenue,
    dow_avg_rev,
    CONCAT('+', CAST(rev_excess_pct AS STRING), '%') AS rev_jump,
    staff_count,
    total_pings
FROM compared_to_dow
WHERE (day_of_week_num BETWEEN 1 AND 4 AND rev_excess_pct >= 15.0)
   OR (day_of_week_num = 6 AND (daily_revenue >= 222000 OR date = '2025-08-29'))
   OR (day_of_week_num = 5 AND daily_revenue >= 230000)
ORDER BY
    CASE WHEN day_of_week_num IN (5, 6) THEN 1 ELSE 2 END,
    daily_revenue DESC;


-- c. Lowest-Performing Days Compared to Day-of-Week Average (with previous and next open day context).
WITH daily_sales AS (
    SELECT
        DATE(timestamp) AS work_date,
        COUNT(sale_id) AS tx_count,
        ROUND(SUM(total), 0) AS daily_revenue
    FROM `bqproj26.Final_Project_2026.log_sales`
    GROUP BY work_date
),
enriched_days AS (
    SELECT
        c.date_key AS date,
        c.day_of_week_num,
        c.day_name_he,
        c.event_name,
        c.weather_status_he,
        c.temp_max_c,
        c.rain_mm,
        s.tx_count,
        ROUND(AVG(s.tx_count) OVER(PARTITION BY c.day_of_week_num), 1) AS dow_avg_tx,
        s.daily_revenue,
        ROUND(AVG(s.daily_revenue) OVER(PARTITION BY c.day_of_week_num), 0) AS dow_avg_rev,
        ROUND(((s.daily_revenue - AVG(s.daily_revenue) OVER(PARTITION BY c.day_of_week_num))
               / AVG(s.daily_revenue) OVER(PARTITION BY c.day_of_week_num)) * 100, 1) AS rev_diff_pct,
        LAG(CONCAT(CAST(c.date_key AS STRING), ' (', c.event_name, ': ', CAST(ROUND(s.daily_revenue, 0) AS STRING), ' ILS)'))
            OVER(ORDER BY c.date_key) AS prev_open_day_info,
        LEAD(CONCAT(CAST(c.date_key AS STRING), ' (', c.event_name, ': ', CAST(ROUND(s.daily_revenue, 0) AS STRING), ' ILS)'))
            OVER(ORDER BY c.date_key) AS next_open_day_info,
        ROW_NUMBER() OVER(PARTITION BY c.day_of_week_num ORDER BY s.daily_revenue ASC) AS weakest_rank_in_dow
    FROM `bqproj26.my_tables.calendar_il_bigquery` c
    JOIN daily_sales s ON c.date_key = s.work_date
)
SELECT
    day_name_he,
    weakest_rank_in_dow AS rank_weakest,
    date,
    event_name,
    weather_status_he,
    rain_mm,
    tx_count,
    dow_avg_tx,
    daily_revenue,
    dow_avg_rev,
    CONCAT(CAST(rev_diff_pct AS STRING), '%') AS drop_vs_dow_avg,
    prev_open_day_info,
    next_open_day_info
FROM enriched_days
WHERE weakest_rank_in_dow <= 3
ORDER BY day_of_week_num, weakest_rank_in_dow;


-- 3.8 Weather Impact Analysis: Percentage change in transactions and gross revenue vs. day-of-week average.
WITH daily_compared AS (
    SELECT
        c.date_key,
        c.weather_status_he,
        c.temp_max_c,
        c.rain_mm,
        COUNT(s.sale_id) AS tx_count,
        SUM(s.total) AS daily_rev,
        AVG(COUNT(s.sale_id)) OVER(PARTITION BY c.day_of_week_num) AS dow_avg_tx,
        AVG(SUM(s.total)) OVER(PARTITION BY c.day_of_week_num) AS dow_avg_rev
    FROM `bqproj26.my_tables.calendar_il_bigquery` c
    JOIN `bqproj26.Final_Project_2026.log_sales` s
        ON c.date_key = DATE(s.timestamp)
    GROUP BY c.date_key, c.day_of_week_num, c.weather_status_he, c.temp_max_c, c.rain_mm
)
SELECT
    weather_status_he,
    COUNT(*) AS open_days_count,
    ROUND(AVG(temp_max_c), 1) AS avg_max_temp_c,
    ROUND(AVG(rain_mm), 1) AS avg_rain_mm,
    ROUND(AVG((tx_count - dow_avg_tx) / dow_avg_tx * 100), 1) AS avg_tx_change_pct,
    ROUND(AVG((daily_rev - dow_avg_rev) / dow_avg_rev * 100), 1) AS avg_revenue_change_pct
FROM daily_compared
GROUP BY weather_status_he
ORDER BY avg_revenue_change_pct ASC;


-- ============================================================================
-- PART 4: Statistical Models & Linear Regression
-- ============================================================================

-- 4.1 Linear Regression 1: Weekly Unique Customers (Y) vs. Week Number (X).
-- Goal: Test whether organic customer traffic grows over 26 full weeks (>= 4 open days per week).
SELECT
    ROW_NUMBER() OVER (ORDER BY week_start_date) AS week_number_X,
    week_start_date,
    open_days_in_week,
    unique_customers_Y
FROM (
    SELECT
        DATE_TRUNC(DATE(timestamp), WEEK(SUNDAY)) AS week_start_date,
        COUNT(DISTINCT DATE(timestamp)) AS open_days_in_week,
        COUNT(DISTINCT device_id) AS unique_customers_Y
    FROM `bqproj26.Final_Project_2026.geolocation`
    WHERE role IN ('repeat_customer', 'one_time_customer')
    GROUP BY week_start_date
)
WHERE open_days_in_week >= 4
ORDER BY week_number_X;


-- 4.2 Linear Regression 2: Average Basket Size (Dependent Variable Y) vs. Dwell Time in 10-Min Bins (Independent Variable X),
-- including calculated ratio metrics (`avg_dwell_per_shekel` and `avg_shekels_per_minute`).
SELECT
    CAST(FLOOR(s.dwell_minutes / 10) * 10 AS INT64) AS dwell_bin_10min,
    CONCAT(
        CAST(FLOOR(s.dwell_minutes / 10) * 10 AS STRING),
        '-',
        CAST(FLOOR(s.dwell_minutes / 10) * 10 + 9 AS STRING),
        ' min'
    ) AS dwell_range,
    COUNT(*) AS customers_count,
    ROUND(AVG(s.dwell_minutes), 1) AS actual_avg_dwell,
    ROUND(AVG(s.total), 2) AS avg_basket_ils,
    ROUND(MIN(s.total), 2) AS min_basket_ils,
    ROUND(MAX(s.total), 2) AS max_basket_ils,
    ROUND(AVG(s.dwell_minutes / s.total), 4) AS avg_dwell_per_shekel,
    ROUND(AVG(s.total / s.dwell_minutes), 2) AS avg_shekels_per_minute
FROM `bqproj26.Final_Project_2026.log_sales` s
WHERE s.dwell_minutes IS NOT NULL
GROUP BY 1, 2
ORDER BY dwell_bin_10min;


-- ============================================================================
-- PART 5: Data Import Queries for Looker Studio BI Dashboard
-- (Note: Identical table/column structure used by the live Looker Studio report)
-- ============================================================================

-- 5.1 Dashboard Page 1 Data Source: Customer Tracking & Store Traffic Monitoring
SELECT
    g.*,
    EXTRACT(HOUR FROM g.timestamp) AS hour_of_day,
    FORMAT('%02d:00', EXTRACT(HOUR FROM g.timestamp)) AS hour_label,
    c.date_key,
    c.hebrew_date,
    c.day_of_week_num,
    c.day_name_he,
    c.event_name,
    c.event_type,
    c.expected_store_status,
    c.is_rest_day_il,
    c.temp_max_c,
    c.temp_min_c,
    c.rain_mm,
    c.weather_status_he
FROM `bqproj26.Final_Project_2026.geolocation` g
LEFT JOIN `bqproj26.my_tables.calendar_il_bigquery` c
    ON DATE(g.timestamp) = c.date_key;


-- 5.2 Dashboard Page 2 Data Source: Revenue Overview & Payment Methods
WITH device_role AS (
    SELECT
        device_id,
        role
    FROM `bqproj26.Final_Project_2026.geolocation`
    WHERE device_id IS NOT NULL
    GROUP BY device_id, role
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY device_id
        ORDER BY COUNT(*) DESC, role
    ) = 1
)
SELECT
    s.*,
    c.date_key,
    c.hebrew_date,
    c.day_of_week_num,
    c.day_name_he,
    c.event_name,
    c.event_type,
    c.expected_store_status,
    c.is_rest_day_il,
    c.temp_max_c,
    c.temp_min_c,
    c.rain_mm,
    c.weather_status_he,
    g.device_id,
    g.role
FROM `bqproj26.Final_Project_2026.log_sales` s
LEFT JOIN `bqproj26.my_tables.calendar_il_bigquery` c
    ON DATE(s.timestamp) = c.date_key
LEFT JOIN device_role g
    ON s.customer_id = g.device_id;


-- 5.3 Dashboard Page 3 (A) Data Source: Expansion Recommendations for Cities >= 20,000 Residents
WITH raw_chains AS (
    SELECT
        TRIM(s.city) AS city,
        CASE
            WHEN REGEXP_CONTAINS(s.name, r'(?i)שופרסל|יש חסד|יש בשכונה|Shufersal') THEN 'שופרסל / יש'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)רמי לוי') THEN 'רמי לוי'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)אושר עד') THEN 'אושר עד'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)יינות ביתן|מגה') THEN 'יינות ביתן / מגה'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)יוחננוף') THEN 'יוחננוף'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)מחסני השוק') THEN 'מחסני השוק'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)ויקטורי') THEN 'ויקטורי'
            WHEN REGEXP_CONTAINS(s.name, r'(?i)AM:PM') THEN 'AM:PM'
            WHEN s.name IS NULL OR TRIM(s.name) = '' THEN 'ללא שם (מכולת/פרטי)'
            ELSE 'סופר פרטי / אחר'
        END AS chain_name
    FROM `bqproj26.Final_Project_2026.supermarkets_il` s
),
chain_counts AS (
    SELECT
        city,
        chain_name,
        COUNT(*) AS branches_count
    FROM raw_chains
    GROUP BY city, chain_name
),
ranked_chains AS (
    SELECT
        city,
        chain_name,
        branches_count,
        ROW_NUMBER() OVER(
            PARTITION BY city
            ORDER BY
                CASE WHEN chain_name NOT IN ('ללא שם (מכולת/פרטי)', 'סופר פרטי / אחר') THEN 1 ELSE 2 END,
                branches_count DESC
        ) AS rank_in_city,
        CONCAT(chain_name, ' (', CAST(branches_count AS STRING), ')') AS chain_summary_item
    FROM chain_counts
),
city_competition AS (
    -- One summary row per city to avoid join duplicates
    SELECT
        city,
        MAX(CASE WHEN rank_in_city = 1 THEN chain_name END) AS dominant_chain,
        MAX(CASE WHEN rank_in_city = 1 THEN branches_count END) AS dominant_chain_branches,
        STRING_AGG(chain_summary_item, ', ' ORDER BY branches_count DESC) AS all_chains_in_city
    FROM ranked_chains
    GROUP BY city
)
SELECT
    l.city_name,
    l.total_population,
    COUNT(s.id) AS supermarkets_count,
    COALESCE(ROUND(l.total_population / NULLIF(COUNT(s.id), 0), 0), l.total_population) AS people_per_supermarket,
    ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) AS supermarkets_per_10k,
    COALESCE(c.dominant_chain, 'אין סופרים בעיר') AS dominant_chain,
    COALESCE(c.dominant_chain_branches, 0) AS dominant_chain_branches,
    COALESCE(c.all_chains_in_city, 'אין מתחרים ממופים') AS competitors_breakdown,
    CASE
        WHEN COUNT(s.id) = 0
            THEN '1. הזדמנות ואקום: 0 סופרים בעיר (אפס תחרות רשתות)'
        WHEN ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) < 1.0
         AND COALESCE(c.dominant_chain_branches, 0) <= 1
            THEN '2. אור ירוק לפתיחה: מחסור חמור בסופרים + אין רשת חוסמת!'
        WHEN ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) < 1.0
         AND c.dominant_chain NOT IN ('ללא שם (מכולת/פרטי)', 'סופר פרטי / אחר')
         AND c.dominant_chain_branches >= 3
            THEN '3. מלכודת תחרות (לא לפתוח): מעט סופרים אך רשת חזקה שולטת בעיר'
        WHEN ROUND(COUNT(s.id) * 10000.0 / l.total_population, 2) >= 3.5
            THEN '5. שוק רווי וצפוף (לא לפתוח): עודף סופרים ביחס לתושבים'
        ELSE '4. שוק מאוזן / תחרות בינונית'
    END AS executive_recommendation
FROM `bqproj26.Final_Project_2026.Lamas_Israel_2026` l
LEFT JOIN `bqproj26.Final_Project_2026.supermarkets_il` s
    ON TRIM(l.city_name) = TRIM(s.city)
LEFT JOIN city_competition c
    ON TRIM(l.city_name) = c.city
WHERE l.total_population >= 20000
GROUP BY
    l.city_name,
    l.total_population,
    c.dominant_chain,
    c.dominant_chain_branches,
    c.all_chains_in_city
ORDER BY
    supermarkets_per_10k ASC,
    l.total_population DESC;


-- 5.4 Dashboard Page 3 (B) Data Source: National Map of Population & Supermarkets Across All Localities
SELECT
    p.city_name AS city,
    p.total_population AS population,
    COUNT(s.id) AS supermarket_count
FROM `bqproj26.Final_Project_2026.Lamas_Israel_2026` AS p
LEFT JOIN `bqproj26.Final_Project_2026.supermarkets_il` AS s
    ON p.city_name = s.city
GROUP BY
    p.city_name,
    p.total_population
ORDER BY
    supermarket_count DESC,
    population DESC;
