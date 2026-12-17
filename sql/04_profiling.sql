/*
04 - Profiling

Purpose
Profile origination characteristics and prepare descriptive
segments for the early-delinquency analysis.

Dependencies
freddiemac.analytics_early_delinquency

Output
Descriptive statistics, categorical distributions,
sentinel counts, and segmented delinquency rates
with Wilson 95% confidence intervals.

Execution
Run after 03_analytics_table.sql and before
05_analysis.sql

Sections / Scope
1. Numerical profiling
2. Categorical profiling
3. Sentinel-value assessment
4. Characteristic segmentation and confidence intervals
*/


-- Profiling: categorical characteristics 
SELECT
    'occupancy_status' AS variable,
    occupancy_status AS category,
    COUNT(*) AS loan_count
FROM freddiemac.analytics_early_delinquency
GROUP BY occupancy_status

UNION ALL

SELECT
    'loan_purpose',
    loan_purpose,
    COUNT(*)
FROM freddiemac.analytics_early_delinquency
GROUP BY loan_purpose

UNION ALL

SELECT
    'property_type',
    property_type,
    COUNT(*)
FROM freddiemac.analytics_early_delinquency
GROUP BY property_type

ORDER BY variable, loan_count DESC;

-- Profiling: revised numerical profiling query 
-- Add 90th and 99th percentile to avoid sentinels
WITH valid_values AS (

    SELECT
        'FICO' AS variable,
        classic_fico::NUMERIC AS value
    FROM freddiemac.analytics_early_delinquency
    WHERE classic_fico BETWEEN 300 AND 850

    UNION ALL

    SELECT
        'DTI',
        original_dti
    FROM freddiemac.analytics_early_delinquency
    WHERE original_dti BETWEEN 0 AND 65

    UNION ALL

    SELECT
        'LTV',
        original_ltv
    FROM freddiemac.analytics_early_delinquency
    WHERE original_ltv <> 999

    UNION ALL

    SELECT
        'CLTV',
        original_cltv
    FROM freddiemac.analytics_early_delinquency

    UNION ALL

    SELECT
        'UPB',
        original_upb
    FROM freddiemac.analytics_early_delinquency

    UNION ALL

    SELECT
        'Interest Rate',
        original_interest_rate
    FROM freddiemac.analytics_early_delinquency
)

SELECT
    variable,
    COUNT(*) AS valid_records,
    MIN(value) AS minimum,

    PERCENTILE_CONT(0.25)
        WITHIN GROUP (ORDER BY value) AS p25,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY value) AS median,

    PERCENTILE_CONT(0.75)
        WITHIN GROUP (ORDER BY value) AS p75,

    PERCENTILE_CONT(0.90)
        WITHIN GROUP (ORDER BY value) AS p90,

    PERCENTILE_CONT(0.99)
        WITHIN GROUP (ORDER BY value) AS p99,

    MAX(value) AS maximum

FROM valid_values
GROUP BY variable
ORDER BY variable;

-- Quantify sentinel values (999, 9999)
SELECT
    COUNT(*) FILTER (
        WHERE classic_fico = 9999
    ) AS fico_unavailable,

    COUNT(*) FILTER (
        WHERE original_dti = 999
    ) AS dti_unavailable,

    COUNT(*) FILTER (
        WHERE original_ltv = 999
    ) AS ltv_unavailable

FROM freddiemac.analytics_early_delinquency;


-- Characteristics segmentation 
-- Calculate Wilson confidence interval for 
-- small samples and sparse observations 
WITH base AS (
    SELECT
        *,
        any_30plus_delinquency AS loans_30plus,
        any_60plus_delinquency AS loans_60plus,
        any_90plus_delinquency AS loans_90plus
    FROM freddiemac.analytics_early_delinquency
),

segmented AS (

    SELECT
        'FICO' AS characteristic,
        CASE
            WHEN classic_fico < 620 THEN '<620'
            WHEN classic_fico < 680 THEN '620–679'
            WHEN classic_fico < 720 THEN '680–719'
            ELSE '720+'
        END AS segment,
        loans_30plus,
        loans_60plus,
        loans_90plus
    FROM base
    WHERE classic_fico BETWEEN 300 AND 850

    UNION ALL

    SELECT
        'DTI',
        CASE
            WHEN original_dti <= 36 THEN '≤36%'
            WHEN original_dti <= 45 THEN '>36%–45%'
            ELSE '>45%'
        END,
        loans_30plus,
        loans_60plus,
        loans_90plus
    FROM base
    WHERE original_dti BETWEEN 0 AND 65

    UNION ALL

    SELECT
        'Loan purpose',
        loan_purpose,
        loans_30plus,
        loans_60plus,
        loans_90plus
    FROM base
    WHERE loan_purpose IS NOT NULL

    UNION ALL

    SELECT
        'Occupancy',
        occupancy_status,
        loans_30plus,
        loans_60plus,
        loans_90plus
    FROM base
    WHERE occupancy_status IS NOT NULL

    UNION ALL

    SELECT
        'Property type',
        property_type,
        loans_30plus,
        loans_60plus,
        loans_90plus
    FROM base
    WHERE property_type IS NOT NULL
),

grouped AS (
    SELECT
        characteristic,
        segment,
        COUNT(*) AS group_n,

        COUNT(loans_30plus) AS n_30plus,
        COUNT(*) FILTER (
            WHERE loans_30plus IS TRUE
        ) AS events_30plus,

        COUNT(loans_60plus) AS n_60plus,
        COUNT(*) FILTER (
            WHERE loans_60plus IS TRUE
        ) AS events_60plus,

        COUNT(loans_90plus) AS n_90plus,
        COUNT(*) FILTER (
            WHERE loans_90plus IS TRUE
        ) AS events_90plus

    FROM segmented
    GROUP BY characteristic, segment
),

outcomes AS (
    SELECT
        characteristic,
        segment,
        group_n,
        outcome,
        observed_n,
        events
    FROM grouped
    CROSS JOIN LATERAL (
        VALUES
            ('30+', n_30plus, events_30plus),
            ('60+', n_60plus, events_60plus),
            ('90+', n_90plus, events_90plus)
    ) AS v(outcome, observed_n, events)
),

proportions AS (
    SELECT
        *,
        NULLIF(observed_n, 0) AS n,
        events::numeric / NULLIF(observed_n, 0) AS p,
        1.96::numeric AS z
    FROM outcomes
),

-- NULLIF(observed_n, 0) as denominators 
-- to avoid division by zero
wilson AS (
    SELECT
        *,
        (
            p + POWER(z, 2) / (2 * n)
        ) /
        (
            1 + POWER(z, 2) / n
        ) AS center,

        (
            z / (1 + POWER(z, 2) / n)
        ) *
        SQRT(
            (
                p * (1 - p) / n
            ) +
            (
                POWER(z, 2) /
                (4 * POWER(n, 2))
            )
        ) AS margin
	FROM proportions
)

SELECT
    characteristic,
    segment,
    outcome,
    group_n,
    observed_n,
    events,

    ROUND(100 * p, 2) AS observed_rate_pct,

    ROUND((100 * (center - margin))::numeric, 2)
        AS wilson_lower_95_pct,

    ROUND((100 * (center + margin))::numeric, 2)
        AS wilson_upper_95_pct

FROM wilson
ORDER BY
    CASE characteristic
        WHEN 'FICO' THEN 1
        WHEN 'DTI' THEN 2
        WHEN 'Loan purpose' THEN 3
        WHEN 'Occupancy' THEN 4
        WHEN 'Property type' THEN 5
    END,
    segment,
    CASE outcome
        WHEN '30+' THEN 1
        WHEN '60+' THEN 2
        WHEN '90+' THEN 3
    END;