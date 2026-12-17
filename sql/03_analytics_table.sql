/*
03 - Analytics table

Purpose
Create the loan-level analytical table used for profiling
and analysis of early delinquency.

Dependencies
freddiemac.stg_origination
freddiemac.stg_performance

Output
freddiemac.analytics_early_delinquency

Execution
Run after 02_staging.sql and before 04_profiling.sql
and 05_analysis.sql.

Note
This script drops and rebuilds the analytical table.
*/

BEGIN;

DROP TABLE IF EXISTS freddiemac.analytics_early_delinquency;

-- Create the loan-level analytical table 
CREATE TABLE freddiemac.analytics_early_delinquency AS

WITH performance_window AS (
    SELECT
        p.*,
        o.first_payment_month
    FROM freddiemac.stg_performance p
    INNER JOIN freddiemac.stg_origination o
        ON p.loan_identifier = o.loan_identifier
    WHERE
        p.period_month >= o.first_payment_month
        AND p.period_month <
            (o.first_payment_month + INTERVAL '24 months')::DATE
),

loan_outcomes AS (
    SELECT
        loan_identifier,

        -- Observation coverage
        COUNT(*) AS performance_records_in_window,

        COUNT(delinquency_status_numeric)
            AS numeric_status_observations,

        COUNT(*) FILTER (
            WHERE delinquency_status_special = 'RA'
        ) AS reo_acquisition_records,

        MIN(period_month) AS first_observed_month_in_window,
        MAX(period_month) AS last_observed_month_in_window,

        -- Numeric delinquency outcomes
        MAX(delinquency_status_numeric)
            AS max_numeric_delinquency,

        CASE
            WHEN COUNT(delinquency_status_numeric) > 0
            THEN BOOL_OR(delinquency_status_numeric >= 1)
        END AS any_30plus_delinquency,

        CASE
            WHEN COUNT(delinquency_status_numeric) > 0
            THEN BOOL_OR(delinquency_status_numeric >= 2)
        END AS any_60plus_delinquency,

        CASE
            WHEN COUNT(delinquency_status_numeric) > 0
            THEN BOOL_OR(delinquency_status_numeric >= 3)
        END AS any_90plus_delinquency,

        -- REO acquisition
        -- Separate from numeric delinquency
        BOOL_OR(delinquency_status_special = 'RA')
            AS ever_reo_acquired_in_window,

        MIN(period_month) FILTER (
            WHERE delinquency_status_special = 'RA'
        ) AS first_reo_acquisition_month,

        -- Modification events
		COUNT(*) FILTER (
            WHERE modification_flag = 'Y'
        ) AS modification_events_in_window,

        BOOL_OR(modification_flag = 'Y')
            AS modified_in_window,

        MIN(period_month) FILTER (
            WHERE modification_flag = 'Y'
        ) AS first_modification_month,
        
        -- Termination events
        COUNT(*) FILTER (
            WHERE zero_balance_code IS NOT NULL
        ) AS termination_records_in_window,

        STRING_AGG(
            DISTINCT zero_balance_code,
            ','
        ) FILTER (
            WHERE zero_balance_code IS NOT NULL
        ) AS termination_codes_in_window,

        MIN(period_month) FILTER (
            WHERE zero_balance_code IS NOT NULL
        ) AS termination_reporting_month,

        MIN(zero_balance_effective_month) FILTER (
            WHERE zero_balance_code IS NOT NULL
        ) AS termination_effective_month 

    FROM performance_window
    GROUP BY loan_identifier
)

SELECT
    -- Loan identification
    o.loan_identifier,

    -- Origination characteristics
    o.first_payment_month,
    o.classic_fico,
    o.original_dti,
    o.original_ltv,
    o.original_cltv,
    o.original_upb,
    o.original_interest_rate,
    o.occupancy_status,
    o.loan_purpose,
    o.original_loan_term,
    o.number_of_borrowers,
    o.property_type,

    -- Performance observation coverage
    COALESCE(
        a.performance_records_in_window, 0
    ) AS performance_records_in_window,

    COALESCE(
        a.numeric_status_observations, 0
    ) AS numeric_status_observations,

    COALESCE(
        a.reo_acquisition_records, 0
    ) AS reo_acquisition_records,

    a.first_observed_month_in_window,
    a.last_observed_month_in_window,

    CASE
        WHEN a.loan_identifier IS NULL
            THEN 'no_in_window_performance_records'
        WHEN a.numeric_status_observations = 0
            THEN 'no_numeric_status_observations'
        ELSE 'numeric_status_observed'
    END AS delinquency_observation_status,

    -- Delinquency outcomes
    a.max_numeric_delinquency,
    a.any_30plus_delinquency,
    a.any_60plus_delinquency,
    a.any_90plus_delinquency,

    -- REO outcome
    CASE
	    WHEN a.loan_identifier IS NULL THEN NULL
    	ELSE COALESCE(a.ever_reo_acquired_in_window, FALSE)
	END AS ever_reo_acquired_in_window,

    a.first_reo_acquisition_month,

    -- Modification outcomes
    CASE
    	WHEN a.loan_identifier IS NULL THEN NULL
    	ELSE COALESCE(a.modification_events_in_window, 0)
	END AS modification_events_in_window,

    CASE
	    WHEN a.loan_identifier IS NULL THEN NULL
    	ELSE COALESCE(a.modified_in_window, FALSE)
	END AS modified_in_window,

    a.first_modification_month,

    -- Termination information
    COALESCE(
        a.termination_records_in_window, 0
    ) AS termination_records_in_window,

    a.termination_codes_in_window,
    a.termination_reporting_month,
    a.termination_effective_month

FROM freddiemac.stg_origination o

LEFT JOIN loan_outcomes a
    ON o.loan_identifier = a.loan_identifier; 


-- Add primary key: enforce one row per loan 
ALTER TABLE freddiemac.analytics_early_delinquency
ADD PRIMARY KEY (loan_identifier);

-- Validate the analytical table 
-- Population and uniqueness 
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT loan_identifier) AS distinct_loans,
    COUNT(*) FILTER (
        WHERE loan_identifier IS NULL
    ) AS missing_loan_ids
FROM freddiemac.analytics_early_delinquency;

-- Delinquency observation coverage 
SELECT
    delinquency_observation_status,
    COUNT(*) AS loan_count,
    ROUND(
        COUNT(*) * 100.0 /
        SUM(COUNT(*)) OVER (),
        2
    ) AS percentage
FROM freddiemac.analytics_early_delinquency
GROUP BY delinquency_observation_status
ORDER BY loan_count DESC;

-- Outcome distribution 
SELECT
    COUNT(*) AS total_loans,

    COUNT(*) FILTER (
        WHERE any_30plus_delinquency IS TRUE
    ) AS loans_30plus,

    COUNT(*) FILTER (
        WHERE any_60plus_delinquency IS TRUE
    ) AS loans_60plus,

    COUNT(*) FILTER (
        WHERE any_90plus_delinquency IS TRUE
    ) AS loans_90plus,

    COUNT(*) FILTER (
        WHERE ever_reo_acquired_in_window IS TRUE
    ) AS loans_reo,

    COUNT(*) FILTER (
        WHERE modified_in_window IS TRUE
    ) AS loans_modified

FROM freddiemac.analytics_early_delinquency;

-- Check hierarchy of delinquency outcomes 
SELECT
    COUNT(*) FILTER (
        WHERE any_60plus_delinquency IS TRUE
          AND any_30plus_delinquency IS NOT TRUE
    ) AS inconsistent_60_without_30,

    COUNT(*) FILTER (
        WHERE any_90plus_delinquency IS TRUE
          AND any_60plus_delinquency IS NOT TRUE
    ) AS inconsistent_90_without_60

FROM freddiemac.analytics_early_delinquency;

-- Check termination-code multiplicity 
SELECT
    termination_codes_in_window,
    COUNT(*) AS loan_count
FROM freddiemac.analytics_early_delinquency
WHERE termination_codes_in_window IS NOT NULL
GROUP BY termination_codes_in_window
ORDER BY loan_count DESC;

-- Investigation: loans without in-window performance records 
SELECT
    a.loan_identifier,
    a.first_payment_month,
    MIN(p.period_month) AS first_performance_month,
    MAX(p.period_month) AS last_performance_month,
    COUNT(p.period_month) AS total_performance_records

FROM freddiemac.analytics_early_delinquency a

LEFT JOIN freddiemac.stg_performance p
    ON a.loan_identifier = p.loan_identifier

WHERE a.delinquency_observation_status = 'no_in_window_performance_records'

GROUP BY
    a.loan_identifier,
    a.first_payment_month

ORDER BY
    a.first_payment_month,
    a.loan_identifier;

-- Check termination-record multiplicity 
SELECT
    COUNT(*) FILTER (
        WHERE termination_records_in_window > 1
    ) AS loans_with_multiple_termination_records,

    MAX(termination_records_in_window)
        AS maximum_termination_records_per_loan

FROM freddiemac.analytics_early_delinquency;

-- Inspect termination information 
-- Check zero balance code and effective date for loans with timing issues
SELECT
    o.loan_identifier,
    o.first_payment_month,

    p.period_month,
    p.loan_age,
    p.current_actual_upb,

    p.delinquency_status_raw,
    p.modification_flag,

    p.zero_balance_code,
    p.zero_balance_effective_month,
    p.zero_balance_removal_upb_raw,

    p.defect_settlement_date_raw,
    p.due_date_last_paid_installment_raw

FROM freddiemac.stg_origination o

INNER JOIN freddiemac.stg_performance p
    ON o.loan_identifier = p.loan_identifier

WHERE o.loan_identifier IN (
    SELECT loan_identifier
    FROM freddiemac.analytics_early_delinquency
    WHERE delinquency_observation_status = 'no_in_window_performance_records'
)

ORDER BY
    o.first_payment_month,
    o.loan_identifier;


-- Validation: loans without in-window performance records
-- Investigate loans classified as having no in-window
-- performance observations and verify their available
-- full-history records and zero-balance information
WITH target_loans AS (
    SELECT
        o.loan_identifier,
        o.first_payment_month

    FROM freddiemac.stg_origination o

    WHERE NOT EXISTS (
        SELECT 1
        FROM freddiemac.stg_performance p
        WHERE p.loan_identifier = o.loan_identifier
          AND p.period_month >= o.first_payment_month
          AND p.period_month < o.first_payment_month
              + INTERVAL '24 months'
    )
),

performance_summary AS (
    SELECT
        t.loan_identifier,
        t.first_payment_month,

        COUNT(p.loan_identifier) AS performance_records,

        MIN(p.period_month) AS first_observed_period,
        MAX(p.period_month) AS last_observed_period,

        STRING_AGG(
            DISTINCT p.zero_balance_code,
            ', ' ORDER BY p.zero_balance_code
        ) AS zero_balance_codes,

        MIN(p.zero_balance_effective_month)
            AS zero_balance_effective_month

    FROM target_loans t

    LEFT JOIN freddiemac.stg_performance p
        ON p.loan_identifier = t.loan_identifier

    GROUP BY
        t.loan_identifier,
        t.first_payment_month
)

SELECT
    loan_identifier,
    first_payment_month,
    performance_records,
    first_observed_period,
    last_observed_period,
    zero_balance_codes,
    zero_balance_effective_month,

    CASE
        WHEN zero_balance_effective_month IS NULL
            THEN 'No effective date'
        WHEN zero_balance_effective_month < first_payment_month
            THEN 'Before first payment month'
        WHEN zero_balance_effective_month = first_payment_month
            THEN 'Same as first payment month'
        ELSE 'After first payment month'
    END AS effective_date_relationship

FROM performance_summary
ORDER BY loan_identifier;

COMMIT;