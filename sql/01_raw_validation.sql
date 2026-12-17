/*
01 - Raw validation

Purpose
Validate the structure, completeness, temporal consistency,
and internal coherence of the raw Freddie Mac sample tables
before staging and analytical transformations

Scope
Includes initial data-quality checks and targeted follow-up
investigations of anomalies identified during validation

Dependencies
freddiemac.sample_orig2021
freddiemac.sample_perf2021

Execution
Run after importing the two raw sample files and before
creating the staging views

Sections / Scope 
1. Import and structural validation 
Row counts, column counts, identifiers, duplicate checks, expected file structure

2. Coverage and completeness
Loan coverage, missing fields, reporting-period coverage, status completeness

3. Temporal validation 
Date formatting, date parsing, first-payment alignment, observed reporting periods

4. Longitudinal continuity 
Gaps, duplicate loan-periods, consecutive monthly observations

5. Termination and zero-balance validation 
Zero-balance code completeness, effective-date formats, code/date consistency 

6. Anomaly investigations
The effective-date discrepancies, entry-date differences, 
code 96 settlement-date checks, and other follow-ups
*/


-- Section 1. Import and structural validation

-- Verify ordinal column position, column name and data type
-- Expected for origination: 31 matching columns, text type 
-- Expected for performance: 35 matching columns, text type
SELECT 
	table_name, 
	ordinal_position, 
	column_name, 
	data_type 
 FROM information_schema.columns 
 WHERE table_schema = 'freddiemac'
  AND table_name IN (
  	'sample_orig2021', 
  	'sample_perf2021'
  ) 
  
ORDER BY 
	table_name, 
	ordinal_position;

-- Row count for origination and performance tables 
SELECT 'sample_orig2021' AS table_name, COUNT(*) AS row_count
FROM freddiemac.sample_orig2021

UNION ALL

SELECT 'sample_perf2021', COUNT(*)
FROM freddiemac.sample_perf2021; 

-- Count distinct loans in each table 
SELECT
    'origination' AS source_table,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT "Column20") AS distinct_loans,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column20"), '') IS NULL
    ) AS missing_loan_ids
FROM freddiemac.sample_orig2021

UNION ALL

SELECT
    'performance',
    COUNT(*),
    COUNT(DISTINCT "Column1"),
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column1"), '') IS NULL
    )
FROM freddiemac.sample_perf2021;

-- Check for duplicates in performance
WITH duplicate_groups AS (
    SELECT
        "Column1",
        "Column2",
        COUNT(*) - 1 AS duplicate_excess
    FROM freddiemac.sample_perf2021
    WHERE NULLIF(TRIM("Column1"), '') IS NOT NULL
      AND NULLIF(TRIM("Column2"), '') IS NOT NULL
    GROUP BY "Column1", "Column2"
    HAVING COUNT(*) > 1
)

SELECT
    (
        SELECT COUNT(*)
        FROM freddiemac.sample_perf2021
    ) AS total_rows,

    (
        SELECT COUNT(*)
        FROM freddiemac.sample_perf2021
        WHERE NULLIF(TRIM("Column1"), '') IS NULL
           OR NULLIF(TRIM("Column2"), '') IS NULL
    ) AS rows_with_missing_key_fields,

    COALESCE(SUM(duplicate_excess), 0)
        AS potential_duplicate_rows

FROM duplicate_groups;


-- Section 2. Coverage and completeness

-- Match origination and performance records by key: loan_identifier 
-- Test if loan_identifier qualifies as primary key  
SELECT
    COUNT(DISTINCT p."Column1") AS performance_loans,
    COUNT(DISTINCT p."Column1") FILTER (
        WHERE o."Column20" IS NOT NULL
    ) AS matched_loans,
    COUNT(DISTINCT p."Column1") FILTER (
        WHERE o."Column20" IS NULL
    ) AS unmatched_loans
FROM freddiemac.sample_perf2021 p
LEFT JOIN freddiemac.sample_orig2021 o
    ON p."Column1" = o."Column20";

-- Check for completeness: loan_identifier and period
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT ("Column1", "Column2")) AS distinct_loan_periods,
    COUNT(*) - COUNT(DISTINCT ("Column1", "Column2"))
        AS duplicate_excess_rows
FROM freddiemac.sample_perf2021;

-- Coverage check: period
SELECT
    MIN("Column2") AS first_reporting_period,
    MAX("Column2") AS last_reporting_period,
    COUNT(DISTINCT "Column2") AS distinct_reporting_periods,
    COUNT(DISTINCT "Column1") AS distinct_loans
FROM freddiemac.sample_perf2021;

-- Broad descriptive assessment of performance records
SELECT
    COUNT(*) AS total_loans,
    MIN(observation_count) AS min_observations,
    PERCENTILE_CONT(0.25) WITHIN GROUP (
        ORDER BY observation_count
    ) AS p25_observations,
    PERCENTILE_CONT(0.50) WITHIN GROUP (
        ORDER BY observation_count
    ) AS median_observations,
    PERCENTILE_CONT(0.75) WITHIN GROUP (
        ORDER BY observation_count
    ) AS p75_observations,
    MAX(observation_count) AS max_observations,
    AVG(observation_count) AS avg_observations
FROM (
    SELECT
        "Column1",
        COUNT(*) AS observation_count
    FROM freddiemac.sample_perf2021
    GROUP BY "Column1"
) loan_history;


-- Section 3. Temporal validation 

-- Validate YYYYMM values: Origination
SELECT
    COUNT(*) AS total_rows,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column2"), '') IS NULL
    ) AS missing_values,

    COUNT(*) FILTER (
        WHERE TRIM("Column2") ~ '^[0-9]{6}$'
          AND SUBSTRING(TRIM("Column2"), 5, 2)::INTEGER
              BETWEEN 1 AND 12
    ) AS valid_yyyymm,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column2"), '') IS NOT NULL
          AND (
              TRIM("Column2") !~ '^[0-9]{6}$'
              OR (
                  TRIM("Column2") ~ '^[0-9]{6}$'
                  AND SUBSTRING(TRIM("Column2"), 5, 2)::INTEGER
                      NOT BETWEEN 1 AND 12
              )
          )
    ) AS invalid_values

FROM freddiemac.sample_orig2021;

-- Validate YYYYMM values: Performance
SELECT
    COUNT(*) AS total_rows,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column2"), '') IS NULL
    ) AS missing_values,

    COUNT(*) FILTER (
        WHERE TRIM("Column2") ~ '^[0-9]{6}$'
          AND SUBSTRING(TRIM("Column2"), 5, 2)::INTEGER
              BETWEEN 1 AND 12
    ) AS valid_yyyymm,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column2"), '') IS NOT NULL
          AND (
              TRIM("Column2") !~ '^[0-9]{6}$'
              OR (
                  TRIM("Column2") ~ '^[0-9]{6}$'
                  AND SUBSTRING(TRIM("Column2"), 5, 2)::INTEGER
                      NOT BETWEEN 1 AND 12
              )
          )
    ) AS invalid_values

FROM freddiemac.sample_perf2021;

-- Retrieve invalid values 
SELECT
    "Column1" AS loan_identifier,
    "Column2" AS reporting_period
FROM freddiemac.sample_perf2021
WHERE CASE
    WHEN TRIM("Column2") ~ '^[0-9]{6}$'
        THEN SUBSTRING(TRIM("Column2"), 5, 2)::INTEGER
             NOT BETWEEN 1 AND 12
    ELSE TRUE
END;
 
-- Coverage check: periods 
SELECT
    MIN(first_period) AS earliest_loan_start,
    MAX(first_period) AS latest_loan_start,
    MIN(last_period) AS earliest_loan_end,
    MAX(last_period) AS latest_loan_end,
    COUNT(*) FILTER (
        WHERE first_period = '202101'
    ) AS loans_starting_in_first_period,
    COUNT(*) FILTER (
        WHERE last_period = '202606'
    ) AS loans_reaching_last_period
FROM (
    SELECT
        "Column1",
        MIN("Column2") AS first_period,
        MAX("Column2") AS last_period
    FROM freddiemac.sample_perf2021
    GROUP BY "Column1"
) loan_history;

-- Coverage check: continuity 
WITH loan_history AS (
    SELECT
        "Column1" AS loan_identifier,
        MIN("Column2") AS first_period,
        MAX("Column2") AS last_period,
        COUNT(*) AS observation_count
    FROM freddiemac.sample_perf2021
    GROUP BY "Column1"
),
period_distribution AS (
    SELECT
        'First reporting period' AS period_type,
        first_period AS reporting_period,
        COUNT(*) AS loan_count
    FROM loan_history
    GROUP BY first_period

    UNION ALL

    SELECT
        'Last reporting period',
        last_period,
        COUNT(*)
    FROM loan_history
    GROUP BY last_period
)
SELECT
    period_type,
    reporting_period,
    loan_count
FROM period_distribution
ORDER BY
    period_type,
    reporting_period;


-- Section 4. Longitudinal continuity

-- Coverage check: gaps between performance records 
WITH monthly_history AS (
    SELECT
        "Column1" AS loan_identifier,
        TO_DATE("Column2", 'YYYYMM') AS reporting_month
    FROM freddiemac.sample_perf2021
),
ordered_history AS (
    SELECT
        loan_identifier,
        reporting_month,
        LAG(reporting_month) OVER (
            PARTITION BY loan_identifier
            ORDER BY reporting_month
        ) AS previous_month
    FROM monthly_history
)
SELECT
    COUNT(*) FILTER (
        WHERE previous_month IS NOT NULL
    ) AS consecutive_record_pairs,
    COUNT(*) FILTER (
        WHERE previous_month IS NOT NULL
          AND reporting_month =
              previous_month + INTERVAL '1 month'
    ) AS consecutive_month_pairs,
    COUNT(*) FILTER (
        WHERE previous_month IS NOT NULL
          AND reporting_month <>
              previous_month + INTERVAL '1 month'
    ) AS gaps_between_records
FROM ordered_history;

-- Data profiling: consistency 
-- Check formatting and completeness before matching dates
SELECT
    COUNT(*) AS total_loans,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column2"), '') IS NULL
    ) AS missing_first_payment_dates,
    COUNT(DISTINCT TRIM("Column2")) AS distinct_values,
    MIN(TRIM("Column2")) AS minimum_value,
    MAX(TRIM("Column2")) AS maximum_value,
    COUNT(*) FILTER (
        WHERE TRIM("Column2") ~ '^[0-9]{6}$'
    ) AS six_digit_values,
    COUNT(*) FILTER (
        WHERE TRIM("Column2") !~ '^[0-9]{6}$'
          AND NULLIF(TRIM("Column2"), '') IS NOT NULL
    ) AS other_formats
FROM freddiemac.sample_orig2021;

-- Data profiling: consistency 
-- Check if entry points' observed period match first payment date 
WITH first_performance AS (
    SELECT
        "Column1" AS loan_identifier,
        MIN("Column2") AS first_observed_period
    FROM freddiemac.sample_perf2021
    GROUP BY "Column1"
),
entry_comparison AS (
    SELECT
        o."Column20" AS loan_identifier,
        TRIM(o."Column2") AS first_payment_date,
        p.first_observed_period,
        CASE
            WHEN NULLIF(TRIM(o."Column2"), '') IS NULL
                THEN 'Missing first payment date'
            WHEN p.first_observed_period IS NULL
                THEN 'Missing performance history'
            WHEN TRIM(o."Column2") = p.first_observed_period
                THEN 'Exact match'
            WHEN TRIM(o."Column2") < p.first_observed_period
                THEN 'Performance starts after first payment'
            ELSE 'Performance starts before first payment'
        END AS entry_status
    FROM freddiemac.sample_orig2021 o
    LEFT JOIN first_performance p
        ON o."Column20" = p.loan_identifier
)
SELECT
    entry_status,
    COUNT(*) AS loan_count,
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage
FROM entry_comparison
GROUP BY entry_status
ORDER BY loan_count DESC;


-- Section 5. Termination and zero-balance validation

-- Data profiling: exit investigation 
SELECT
    COUNT(*) AS total_performance_rows,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column9"), '') IS NOT NULL
    ) AS rows_with_zero_balance_code,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column10"), '') IS NOT NULL
    ) AS rows_with_zero_balance_effective_date,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column9"), '') IS NOT NULL
          AND NULLIF(TRIM("Column10"), '') IS NOT NULL
    ) AS rows_with_both_fields,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column9"), '') IS NOT NULL
          AND NULLIF(TRIM("Column10"), '') IS NULL
    ) AS code_without_date,

    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column9"), '') IS NULL
          AND NULLIF(TRIM("Column10"), '') IS NOT NULL
    ) AS date_without_code
FROM freddiemac.sample_perf2021;

-- Data profiling: zero-balance codes
SELECT
    COALESCE(
        NULLIF(TRIM("Column9"), ''),
        '[NULL / EMPTY]'
    ) AS zero_balance_code,
    COUNT(*) AS row_count,
    COUNT(DISTINCT "Column1") AS distinct_loans
FROM freddiemac.sample_perf2021
GROUP BY
    COALESCE(
        NULLIF(TRIM("Column9"), ''),
        '[NULL / EMPTY]'
    )
ORDER BY row_count DESC;

-- Data profiling: effective-date format 
SELECT
    COUNT(*) AS total_values,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column10"), '') IS NULL
    ) AS missing_values,
    COUNT(*) FILTER (
        WHERE TRIM("Column10") ~ '^[0-9]{6}$'
    ) AS six_digit_values,
    COUNT(*) FILTER (
        WHERE TRIM("Column10") ~ '^[0-9]{8}$'
    ) AS eight_digit_values,
    COUNT(*) FILTER (
        WHERE NULLIF(TRIM("Column10"), '') IS NOT NULL
          AND TRIM("Column10") !~ '^[0-9]{6}$'
          AND TRIM("Column10") !~ '^[0-9]{8}$'
    ) AS other_formats,
    MIN(NULLIF(TRIM("Column10"), '')) AS minimum_value,
    MAX(NULLIF(TRIM("Column10"), '')) AS maximum_value
FROM freddiemac.sample_perf2021;

-- Data profiling: compare zero-balance date with the last observed period
WITH ordered_performance AS (
    SELECT
        "Column1" AS loan_identifier,
        TRIM("Column2") AS reporting_period,
        NULLIF(TRIM("Column9"), '') AS zero_balance_code,
        NULLIF(TRIM("Column10"), '') AS zero_balance_effective_date,
        ROW_NUMBER() OVER (
            PARTITION BY "Column1"
            ORDER BY "Column2" DESC
        ) AS row_num
    FROM freddiemac.sample_perf2021
),
last_performance AS (
    SELECT
        loan_identifier,
        reporting_period AS last_observed_period,
        zero_balance_code,
        zero_balance_effective_date,
        CASE
            WHEN zero_balance_effective_date ~ '^[0-9]{6}$'
                THEN LEFT(zero_balance_effective_date, 6)
            WHEN zero_balance_effective_date ~ '^[0-9]{8}$'
                THEN LEFT(zero_balance_effective_date, 6)
            ELSE NULL
        END AS zero_balance_month
    FROM ordered_performance
    WHERE row_num = 1
),
exit_comparison AS (
    SELECT
        *,
        CASE
            WHEN zero_balance_code IS NULL
                 AND zero_balance_effective_date IS NULL
                THEN 'No zero-balance information'
            WHEN zero_balance_code IS NULL
                THEN 'Date present, code missing'
            WHEN zero_balance_effective_date IS NULL
                THEN 'Code present, date missing'
            WHEN zero_balance_month = last_observed_period
                THEN 'Effective month matches last period'
            WHEN zero_balance_month < last_observed_period
                THEN 'Effective month before last period'
            WHEN zero_balance_month > last_observed_period
                THEN 'Effective month after last period'
            ELSE 'Unrecognized date format'
        END AS exit_status
    FROM last_performance
)
SELECT
    exit_status,
    COUNT(*) AS loan_count,
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage
FROM exit_comparison
GROUP BY exit_status
ORDER BY loan_count DESC;


-- Section 6. Anomaly investigations

-- Investigation: exit comparison detailed by zero-balance code 
WITH last_performance AS (
    SELECT DISTINCT ON ("Column1")
        "Column1" AS loan_identifier,
        TRIM("Column2") AS last_observed_period,
        NULLIF(TRIM("Column9"), '') AS zero_balance_code,
        NULLIF(TRIM("Column10"), '') AS zero_balance_effective_date
    FROM freddiemac.sample_perf2021
    ORDER BY "Column1", "Column2" DESC
),
classified AS (
    SELECT
        COALESCE(zero_balance_code, '[NULL]') AS zero_balance_code,
        CASE
            WHEN zero_balance_effective_date IS NULL
                THEN 'No effective date'
            WHEN LEFT(zero_balance_effective_date, 6)
                 = last_observed_period
                THEN 'Matches last observed period'
            WHEN LEFT(zero_balance_effective_date, 6)
                 > last_observed_period
                THEN 'After last observed period'
            WHEN LEFT(zero_balance_effective_date, 6)
                 < last_observed_period
                THEN 'Before last observed period'
        END AS exit_status
    FROM last_performance
)
SELECT
    zero_balance_code,
    exit_status,
    COUNT(*) AS loan_count
FROM classified
GROUP BY zero_balance_code, exit_status
ORDER BY zero_balance_code, exit_status; 

-- Investigation: inspect the future-effective-date records
WITH last_performance AS (
    SELECT DISTINCT ON ("Column1")
        "Column1" AS loan_identifier,
        TRIM("Column2") AS last_observed_period,
        NULLIF(TRIM("Column9"), '') AS zero_balance_code,
        NULLIF(TRIM("Column10"), '') AS zero_balance_effective_date
    FROM freddiemac.sample_perf2021
    ORDER BY "Column1", "Column2" DESC
)
SELECT
    loan_identifier,
    last_observed_period,
    zero_balance_code,
    zero_balance_effective_date
FROM last_performance
WHERE LEFT(zero_balance_effective_date, 6)
      > last_observed_period
ORDER BY
    zero_balance_code,
    zero_balance_effective_date,
    loan_identifier;

-- Investigation: quantify the entry-date difference 
WITH first_performance AS (
    SELECT
        "Column1" AS loan_identifier,
        MIN("Column2") AS first_observed_period
    FROM freddiemac.sample_perf2021
    GROUP BY "Column1"
),
entry_difference AS (
    SELECT
        o."Column20" AS loan_identifier,
        TRIM(o."Column2") AS first_payment_date,
        p.first_observed_period,
        (
            (
                LEFT(TRIM(o."Column2"), 4)::INTEGER
                - LEFT(p.first_observed_period, 4)::INTEGER
            ) * 12
            +
            (
                RIGHT(TRIM(o."Column2"), 2)::INTEGER
                - RIGHT(p.first_observed_period, 2)::INTEGER
            )
        ) AS months_until_first_payment
    FROM freddiemac.sample_orig2021 o
    JOIN first_performance p
        ON o."Column20" = p.loan_identifier
)
SELECT
    months_until_first_payment,
    COUNT(*) AS loan_count,
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage
FROM entry_difference
GROUP BY months_until_first_payment
ORDER BY months_until_first_payment;

-- Investigation: defect settlement date for code 96 loans 
WITH last_performance AS (
    SELECT DISTINCT ON ("Column1")
        "Column1" AS loan_identifier,
        TRIM("Column2") AS last_observed_period,
        NULLIF(TRIM("Column7"), '') AS defect_settlement_date,
        NULLIF(TRIM("Column9"), '') AS zero_balance_code,
        NULLIF(TRIM("Column10"), '') AS zero_balance_effective_date
    FROM freddiemac.sample_perf2021
    ORDER BY "Column1", "Column2" DESC
)
SELECT
    loan_identifier,
    last_observed_period,
    zero_balance_code,
    zero_balance_effective_date,
    defect_settlement_date,
    CASE
        WHEN defect_settlement_date IS NULL
            THEN 'No defect settlement date'
        WHEN defect_settlement_date = zero_balance_effective_date
            THEN 'Dates match'
        ELSE 'Dates differ'
    END AS date_comparison
FROM last_performance
WHERE zero_balance_code = '96'
ORDER BY
    zero_balance_effective_date,
    loan_identifier;