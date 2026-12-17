/*
02 - Staging

Purpose
Create and validate staging views for origination and 
performance data, standardizing field names and formats,  
and assigning appropriate data types. 

Dependencies
freddiemac.sample_orig2021 
freddiemac.sample_perf2021

Reference materials
file_headers_july_2026.zip 
 - origination_data_file_header.txt 
 - performance_data_file_header.txt 

Output
freddiemac.stg_origination
freddiemac.stg_performance

Execution
Run after 01_raw_validation.sql and before 
03_analytics_table.sql

Sections / Scope
1. Data transformation 
	Standardize field names, data types, and formats

2. Data validation 
	Diagnostic check for inconsistencies and missing values
*/


-- Section 1. Data transformation

-- Create origination staging view 
CREATE OR REPLACE VIEW freddiemac.stg_origination AS
SELECT
    NULLIF(BTRIM("Column1"), '')  AS classic_fico_raw,
    NULLIF(BTRIM("Column2"), '')  AS first_payment_date_raw,
    NULLIF(BTRIM("Column3"), '')  AS first_time_homebuyer_indicator,
    NULLIF(BTRIM("Column4"), '')  AS maturity_date_raw,
    NULLIF(BTRIM("Column5"), '')  AS msa_or_metropolitan_division,
    NULLIF(BTRIM("Column6"), '')  AS mortgage_insurance_percentage_raw,
    NULLIF(BTRIM("Column7"), '')  AS number_of_units_raw,
    NULLIF(BTRIM("Column8"), '')  AS occupancy_status,
    NULLIF(BTRIM("Column9"), '')  AS original_cltv_raw,
    NULLIF(BTRIM("Column10"), '') AS original_dti_raw,
    NULLIF(BTRIM("Column11"), '') AS original_upb_raw,
    NULLIF(BTRIM("Column12"), '') AS original_ltv_raw,
    NULLIF(BTRIM("Column13"), '') AS original_interest_rate_raw,
    NULLIF(BTRIM("Column14"), '') AS channel,
    NULLIF(BTRIM("Column15"), '') AS prepayment_penalty_indicator,
    NULLIF(BTRIM("Column16"), '') AS amortization_type,
    NULLIF(BTRIM("Column17"), '') AS property_state,
    NULLIF(BTRIM("Column18"), '') AS property_type,
    NULLIF(BTRIM("Column19"), '') AS postal_code,
    NULLIF(BTRIM("Column20"), '') AS loan_identifier,
    NULLIF(BTRIM("Column21"), '') AS loan_purpose,
    NULLIF(BTRIM("Column22"), '') AS original_loan_term_raw,
    NULLIF(BTRIM("Column23"), '') AS number_of_borrowers_raw,
    NULLIF(BTRIM("Column24"), '') AS seller_name,
    NULLIF(BTRIM("Column25"), '') AS super_conforming_flag,
    NULLIF(BTRIM("Column26"), '') AS pre_harp_loan_sequence_number,
    NULLIF(BTRIM("Column27"), '') AS special_eligibility_program,
    NULLIF(BTRIM("Column28"), '') AS harp_indicator,
    NULLIF(BTRIM("Column29"), '') AS property_valuation_method,
    NULLIF(BTRIM("Column30"), '') AS interest_only_indicator,
    NULLIF(BTRIM("Column31"), '') AS vantagescore_4_raw,

    -- Parsed fields: only convert values matching expected formats
    CASE
        WHEN BTRIM("Column1") ~ '^[0-9]+$'
        THEN BTRIM("Column1")::INTEGER
    END AS classic_fico,

    CASE
        WHEN BTRIM("Column2") ~ '^[0-9]{6}$'
         AND SUBSTRING(BTRIM("Column2"), 5, 2)::INTEGER BETWEEN 1 AND 12
        THEN MAKE_DATE(
            SUBSTRING(BTRIM("Column2"), 1, 4)::INTEGER,
            SUBSTRING(BTRIM("Column2"), 5, 2)::INTEGER,
            1
        )
    END AS first_payment_month,

    CASE
        WHEN BTRIM("Column4") ~ '^[0-9]{6}$'
         AND SUBSTRING(BTRIM("Column4"), 5, 2)::INTEGER BETWEEN 1 AND 12
        THEN MAKE_DATE(
            SUBSTRING(BTRIM("Column4"), 1, 4)::INTEGER,
            SUBSTRING(BTRIM("Column4"), 5, 2)::INTEGER,
            1
        )
    END AS maturity_month,

    CASE WHEN BTRIM("Column6") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column6")::NUMERIC END AS mortgage_insurance_percentage,

    CASE WHEN BTRIM("Column7") ~ '^[0-9]+$'
         THEN BTRIM("Column7")::INTEGER END AS number_of_units,

    CASE WHEN BTRIM("Column9") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column9")::NUMERIC END AS original_cltv,

    CASE WHEN BTRIM("Column10") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column10")::NUMERIC END AS original_dti,

    CASE WHEN BTRIM("Column11") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column11")::NUMERIC END AS original_upb,

    CASE WHEN BTRIM("Column12") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column12")::NUMERIC END AS original_ltv,

    CASE WHEN BTRIM("Column13") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column13")::NUMERIC END AS original_interest_rate,

    CASE WHEN BTRIM("Column22") ~ '^[0-9]+$'
         THEN BTRIM("Column22")::INTEGER END AS original_loan_term,

    CASE WHEN BTRIM("Column23") ~ '^[0-9]+$'
         THEN BTRIM("Column23")::INTEGER END AS number_of_borrowers,

    CASE WHEN BTRIM("Column31") ~ '^[0-9]+$'
         THEN BTRIM("Column31")::INTEGER END AS vantagescore_4

FROM freddiemac.sample_orig2021;

-- Create performance staging view 
CREATE OR REPLACE VIEW freddiemac.stg_performance AS
SELECT
    NULLIF(BTRIM("Column1"), '')  AS loan_identifier,
    NULLIF(BTRIM("Column2"), '')  AS period_raw,
    NULLIF(BTRIM("Column3"), '')  AS current_actual_upb_raw,
    NULLIF(BTRIM("Column4"), '')  AS delinquency_status_raw,
    NULLIF(BTRIM("Column5"), '')  AS loan_age_raw,
    NULLIF(BTRIM("Column6"), '')  AS remaining_months_to_legal_maturity_raw,
    NULLIF(BTRIM("Column7"), '')  AS defect_settlement_date_raw,
    NULLIF(BTRIM("Column8"), '')  AS modification_flag,
    NULLIF(BTRIM("Column9"), '')  AS zero_balance_code,
    NULLIF(BTRIM("Column10"), '') AS zero_balance_effective_date_raw,
    NULLIF(BTRIM("Column11"), '') AS current_interest_rate_raw,
    NULLIF(BTRIM("Column12"), '') AS current_non_interest_bearing_upb_raw,
    NULLIF(BTRIM("Column13"), '') AS due_date_last_paid_installment_raw,
    NULLIF(BTRIM("Column14"), '') AS mi_recoveries_raw,
    NULLIF(BTRIM("Column15"), '') AS net_sales_proceeds_raw,
    NULLIF(BTRIM("Column16"), '') AS non_mi_recoveries_raw,
    NULLIF(BTRIM("Column17"), '') AS total_expenses_raw,
    NULLIF(BTRIM("Column18"), '') AS legal_costs_raw,
    NULLIF(BTRIM("Column19"), '') AS maintenance_preservation_costs_raw,
    NULLIF(BTRIM("Column20"), '') AS taxes_insurance_raw,
    NULLIF(BTRIM("Column21"), '') AS miscellaneous_expenses_raw,
    NULLIF(BTRIM("Column22"), '') AS actual_loss_raw,
    NULLIF(BTRIM("Column23"), '') AS cumulative_modification_costs_raw,
    NULLIF(BTRIM("Column24"), '') AS interest_rate_step_indicator,
    NULLIF(BTRIM("Column25"), '') AS payment_deferral_flag,
    NULLIF(BTRIM("Column26"), '') AS estimated_ltv_raw,
    NULLIF(BTRIM("Column27"), '') AS zero_balance_removal_upb_raw,
    NULLIF(BTRIM("Column28"), '') AS delinquent_accrued_interest_raw,
    NULLIF(BTRIM("Column29"), '') AS delinquency_due_to_disaster,
    NULLIF(BTRIM("Column30"), '') AS borrower_assistance_plan,
    NULLIF(BTRIM("Column31"), '') AS current_period_modification_costs_raw,
    NULLIF(BTRIM("Column32"), '') AS current_interest_bearing_upb_raw,
    NULLIF(BTRIM("Column33"), '') AS mortgage_insurance_cancellation_indicator,
    NULLIF(BTRIM("Column34"), '') AS servicer_name,
    NULLIF(BTRIM("Column35"), '') AS bankruptcy_cramdown_costs_raw,

    -- Reporting period, represented as the first day of its month
    CASE
        WHEN BTRIM("Column2") ~ '^[0-9]{6}$'
         AND SUBSTRING(BTRIM("Column2"), 5, 2)::INTEGER BETWEEN 1 AND 12
        THEN MAKE_DATE(
            SUBSTRING(BTRIM("Column2"), 1, 4)::INTEGER,
            SUBSTRING(BTRIM("Column2"), 5, 2)::INTEGER,
            1
        )
    END AS period_month,

    CASE WHEN BTRIM("Column3") ~ '^[0-9]+(\.[0-9]+)?$'
         THEN BTRIM("Column3")::NUMERIC END AS current_actual_upb,

    CASE WHEN BTRIM("Column4") ~ '^[0-9]+$'
         THEN BTRIM("Column4")::INTEGER END AS delinquency_status_numeric,

    CASE
        WHEN NULLIF(BTRIM("Column4"), '') IS NULL THEN NULL
        WHEN BTRIM("Column4") ~ '^[0-9]+$' THEN NULL
        ELSE BTRIM("Column4")
    END AS delinquency_status_special,

    CASE
        WHEN NULLIF(BTRIM("Column4"), '') IS NULL THEN 'blank'
        WHEN BTRIM("Column4") ~ '^[0-9]+$' THEN 'numeric'
        WHEN BTRIM("Column4") = 'RA' THEN 'known_special'
        ELSE 'unrecognized_special'
    END AS delinquency_status_quality,

    CASE WHEN BTRIM("Column5") ~ '^-?[0-9]+$'
         THEN BTRIM("Column5")::INTEGER END AS loan_age,

    CASE WHEN BTRIM("Column6") ~ '^-?[0-9]+$'
         THEN BTRIM("Column6")::INTEGER END AS remaining_months_to_legal_maturity,

    CASE
        WHEN BTRIM("Column10") ~ '^[0-9]{6}$'
         AND SUBSTRING(BTRIM("Column10"), 5, 2)::INTEGER BETWEEN 1 AND 12
        THEN MAKE_DATE(
            SUBSTRING(BTRIM("Column10"), 1, 4)::INTEGER,
            SUBSTRING(BTRIM("Column10"), 5, 2)::INTEGER,
            1
        )
    END AS zero_balance_effective_month

FROM freddiemac.sample_perf2021;


-- Section 2. Data validation 

-- Validate staging views 
-- Row counts and loan coverage 
SELECT
    'origination' AS source,
    COUNT(*) AS row_count,
    COUNT(DISTINCT loan_identifier) AS distinct_loans,
    COUNT(*) FILTER (
        WHERE loan_identifier IS NULL
    ) AS missing_loan_ids
FROM freddiemac.stg_origination

UNION ALL

SELECT
    'performance',
    COUNT(*),
    COUNT(DISTINCT loan_identifier),
    COUNT(*) FILTER (
        WHERE loan_identifier IS NULL
    )
FROM freddiemac.stg_performance; 

-- Check delinquency status values 
SELECT
    delinquency_status_quality,
    delinquency_status_raw,
    delinquency_status_numeric,
    COUNT(*) AS record_count,
    COUNT(DISTINCT loan_identifier) AS distinct_loans
FROM freddiemac.stg_performance
GROUP BY
    delinquency_status_quality,
    delinquency_status_raw,
    delinquency_status_numeric
ORDER BY
    delinquency_status_quality,
    delinquency_status_raw;

-- Check period parsing 
SELECT
    COUNT(*) AS total_records,
    COUNT(period_month) AS successfully_parsed,
    COUNT(*) FILTER (
        WHERE period_month IS NULL
    ) AS unparsed_periods,
    MIN(period_month) AS earliest_period,
    MAX(period_month) AS latest_period
FROM freddiemac.stg_performance;

-- Check origination parsing 
SELECT
    COUNT(*) AS total_loans,
    COUNT(first_payment_month) AS parsed_first_payment_dates,
    COUNT(*) FILTER (
        WHERE first_payment_month IS NULL
    ) AS unparsed_first_payment_dates,
    MIN(first_payment_month) AS earliest_first_payment,
    MAX(first_payment_month) AS latest_first_payment
FROM freddiemac.stg_origination;

-- Check modification flag completeness 
SELECT
    modification_flag,
    COUNT(*) AS record_count
FROM freddiemac.stg_performance
GROUP BY modification_flag
ORDER BY modification_flag NULLS FIRST;