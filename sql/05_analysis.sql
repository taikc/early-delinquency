/*
05 - Analysis

Purpose
Conduct descriptive investigations and follow-up analyses
of modification status, delinquency status, and REO acquisition

Dependencies
freddiemac.stg_origination
freddiemac.stg_performance
freddiemac.analytics_early_delinquency

Output
Modification cohort distribution, delinquency status
distribution, and full-history REO investigations

Execution
Run after 04_profiling.sql

Sections / Scope
1. Modification status within the 24-month window
2. Delinquency status distribution
3. REO acquisition investigations
*/


-- Section 1. Modification status within the 24-month window

-- Distribution of modification status within the 24-month window
-- Cohorts: 
-- A. No modification observed (no Y and no P in the window) 
-- B. Previously modified (at least one P, but no Y in the window) 
-- C. Modified within window (at least one Y in the window) 
WITH origination AS (
    SELECT
        loan_identifier,
        first_payment_month
    FROM freddiemac.stg_origination
),

performance_window AS (
    SELECT
        o.loan_identifier,
        p.period_month,
        p.modification_flag
    FROM origination o
    JOIN freddiemac.stg_performance p
        ON p.loan_identifier = o.loan_identifier
    WHERE
        p.period_month >= o.first_payment_month
        AND
        p.period_month < o.first_payment_month + INTERVAL '24 months'
),

loan_modifications AS (
    SELECT
        loan_identifier,

        COUNT(*) FILTER (
            WHERE modification_flag = 'Y'
        ) AS modifications_in_window,

        COUNT(*) FILTER (
            WHERE modification_flag = 'P'
        ) AS post_modification_periods,

        MIN(period_month) FILTER (
            WHERE modification_flag = 'Y'
        ) AS first_modification_month,

        BOOL_OR(modification_flag = 'P')
            AS has_prior_modification_marker

    FROM performance_window
    GROUP BY loan_identifier
),

classified AS (
    SELECT
        loan_identifier,
        modifications_in_window,
        post_modification_periods,
        first_modification_month,
        CASE
            WHEN modifications_in_window > 0
                THEN 'C - Modified within window'
            WHEN has_prior_modification_marker
                THEN 'B - Previously modified'
            ELSE 'A - No modification observed'
        END AS modification_cohort
    FROM loan_modifications
)

-- Denominator includes loans with at least one performance record
-- within the 24-month window; loans without in-window records are excluded
SELECT
    modification_cohort,
    COUNT(*) AS loan_count,
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage,
    SUM(modifications_in_window) AS total_modification_events
FROM classified
GROUP BY modification_cohort
ORDER BY modification_cohort;


-- Section 2. Delinquency status distribution

-- Profile delinquency status values 
WITH origination AS (
    SELECT
        loan_identifier,
        first_payment_month
    FROM freddiemac.stg_origination
),

performance_window AS (
    SELECT
        p.loan_identifier,
        p.delinquency_status_raw, 
        p.delinquency_status_quality
    FROM origination o
    JOIN freddiemac.stg_performance p
        ON p.loan_identifier = o.loan_identifier
    WHERE
        p.period_month >= o.first_payment_month
        AND
        p.period_month < o.first_payment_month + INTERVAL '24 months'
)

SELECT
    COALESCE(delinquency_status_raw, '[NULL/BLANK]')
        AS delinquency_status,
    delinquency_status_quality,
    COUNT(*) AS performance_records,
    COUNT(DISTINCT loan_identifier) AS distinct_loans
FROM performance_window
GROUP BY delinquency_status_raw, delinquency_status_quality
ORDER BY
    CASE
        WHEN delinquency_status_raw ~ '^[0-9]+$'
            THEN delinquency_status_raw::INTEGER
        ELSE 999
    END,
    delinquency_status;


-- Section 3. REO acquisition investigations

-- Investigation: full performance history of loans 
-- with at least one RA status in the sample  
WITH reo_loans AS (
    SELECT DISTINCT loan_identifier
    FROM freddiemac.stg_performance
    WHERE TRIM(delinquency_status_raw) = 'RA'
)

SELECT
    p.loan_identifier,
    p.period_month,
    p.delinquency_status_raw,
    p.loan_age,
    p.zero_balance_code,
    p.zero_balance_effective_month,
    TRIM(p.actual_loss_raw) AS actual_loss
FROM freddiemac.stg_performance p
JOIN reo_loans r
    ON p.loan_identifier = r.loan_identifier
ORDER BY
    p.loan_identifier,
    p.period_month;