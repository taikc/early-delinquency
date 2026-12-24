# Early Delinquency Analysis — Freddie Mac SFLLD Standard Sample 2021

## Project Overview

This project investigates early mortgage delinquency using the Freddie Mac Single-Family Loan-Level Dataset (SFLLD), Standard Sample 2021.

The analysis examines how selected loan origination characteristics are associated with numeric delinquency during the first 24 months after a loan's first scheduled payment month. It also explores maximum delinquency severity and the persistence of observed delinquency spells.

The project uses PostgreSQL and SQL to build a reproducible analytical workflow, from raw-data validation and staging to analytical table construction, profiling, and descriptive analysis.

**This is a descriptive investigation, not a predictive credit-risk model or a causal study.**

## Research Questions

The investigation is organized around three questions:

1. **Origination characteristics:** How are selected borrower, loan, and property characteristics associated with the occurrence of numeric delinquency during the first 24 months?
2. **Delinquency severity:** How does maximum observed delinquency severity vary across selected origination-characteristic groups?
3. **Delinquency persistence:** How long do delinquency spells last, and how frequently is a subsequent return to current status observed?

The analysis considers numeric delinquency thresholds of 30+, 60+, and 90+ days.

## Dataset

**Source:** Freddie Mac Single-Family Loan-Level Dataset (SFLLD), Standard Sample 2021.

The project uses the 2021 sample archive:

- `sample_2021.zip`
  - `sample_orig_2021.txt` — origination records
  - `sample_perf_2021.txt` — monthly performance records

The corresponding file-header reference archive used during data preparation was `file_headers_july_2026.zip`.

The sample contains:

- 50,000 distinct loans in the origination file.
- 2,657,066 monthly performance records.
- 66 observed performance periods, from January 2021 through June 2026.

The dataset is not included in this repository. Users must obtain it directly from Freddie Mac.

### Obtaining the data

1. Visit the [Freddie Mac Single-Family Loan-Level Dataset page](https://www.freddiemac.com/research/datasets/sf-loanlevel-dataset).
2. Register and sign in to Clarity Data Intelligence.
3. Navigate to the SFLLD Data Download page.
4. Download the Standard Sample for vintage year 2021.

Access requirements, available files, and applicable terms are controlled by Freddie Mac and may change.

**Data-use notice:** The source data is not redistributed through this repository. Users are responsible for reviewing and complying with Freddie Mac's applicable terms and conditions. Publicly shared research results and derived materials must also comply with the restrictions governing the dataset.

## Analytical Scope

### Observation window

The analysis uses a loan-specific 24-month window beginning with the first scheduled payment month:

- **Start:** first payment month, inclusive.
- **End:** first payment month plus 24 months, exclusive.

This approach aligns the observation window to each loan's scheduled payment timeline rather than applying a single calendar-period window to all loans.

### Delinquency outcomes

The primary outcomes identify whether a loan reached the following numeric delinquency thresholds at least once during the observation window:

- 30 or more days delinquent.
- 60 or more days delinquent.
- 90 or more days delinquent.

REO Acquisition (RA) is treated separately from numeric delinquency. Other special or unavailable status values are not interpreted as numeric delinquency.

### Missing observations and unknown outcomes

A distinction is maintained between loans with observed numeric delinquency status and loans without sufficient in-window observations.

The analytical table contains 50,000 loans. Of these, 49,976 have numeric delinquency observations within their analysis window. The remaining 24 have no performance records in that window.

These 24 loans are not classified as non-delinquent. Their delinquency outcomes remain unknown and are excluded from outcome-rate denominators.

## Methodology and Workflow

The SQL workflow is organized into five sequential scripts.

| Script | Purpose |
|---|---|
| `01_raw_validation.sql` | Validate raw records, keys, date formats, and source-data consistency; investigate identified anomalies. |
| `02_staging.sql` | Create staging views, standardize field names, parse dates, assign data types, and validate transformations. |
| `03_analytics_table.sql` | Construct the loan-level analytical table and derive observation-window outcomes. |
| `04_profiling.sql` | Profile numerical and categorical variables, inspect sentinel values, and prepare descriptive groupings and confidence intervals. |
| `05_analysis.sql` | Conduct descriptive analyses and targeted investigations of delinquency, modifications, and REO status. |

The intended execution order is the numbered sequence above.

### Data architecture

The workflow follows four main layers:

1. **Raw:** source records imported without modifying their original field values.
2. **Staging:** standardized views with descriptive field names and typed values.
3. **Analytics:** a loan-level table containing origination characteristics and derived performance outcomes.
4. **Profiling and analysis:** descriptive examination of distributions, outcome rates, severity, and persistence.

This separation supports traceability between source fields, transformations, and analytical results.

### Statistical approach

The analysis uses descriptive summaries, group-level event rates, and Wilson confidence intervals for proportions.

Continuous variables are examined as primary analytical characteristics. Additional groupings are used as secondary descriptive views, with attention to sample size and uncertainty.

These intervals describe sampling uncertainty around observed proportions. They do not account for confounding, selection effects, or other sources of analytical bias.

## Selected Findings

The analytical table identifies the following numbers of loans reaching each delinquency threshold during the 24-month window:

| Outcome | Loans |
|---|---:|
| Any 30+ day delinquency | 3,249 |
| Any 60+ day delinquency | 749 |
| Any 90+ day delinquency | 464 |

### Origination characteristics

| Segment |	30+	| 60+ | 90+ | N |
|---|---|---|---|---:|
| FICO <620 (n=25) | 16.00% | 12.00% | 8.00% | 25 |
| FICO 620–679 | 15.99% | 5.23% | 3.55% | 4,052 |
| FICO 680–719 | 10.02%	| 2.50% | 1.46% | 8,572 |
| FICO 720+	| 4.66%	| 0.86% | 0.52% | 37,336 |
| DTI ≤36% | 5.59% | 1.10% | 0.55% | 27,665 |
| DTI >36–45% |	8.07% | 2.20% |	1.53% | 16,906 |
| DTI >45% | 6.23% | 1.35% | 0.96% | 5,414 |

Observed 30+, 60+, and 90+ delinquency rates generally decrease across higher FICO score groups.

DTI patterns are not monotonic. The middle DTI grouping frequently exhibits higher observed delinquency rates than the lower or higher groupings.

Purpose, occupancy, and property-type comparisons also show differences in observed rates, although some categories have relatively small sample sizes.

The FICO gradient remains visible across populated FICO–DTI combinations. These patterns are descriptive and should not be interpreted as independent effects or causal relationships.

### Delinquency severity

The severity analysis classifies loans according to their maximum observed numeric delinquency status within the 24-month window.

Higher FICO groups generally show a greater proportion of loans without observed 30+ delinquency. DTI patterns remain less consistent.

### Delinquency persistence

Among loans reaching each threshold, a subsequent return to numeric current status (`00`) is observed for:

| Threshold | Loans with subsequent observed current status |
|---|---:|
| 30+ | 2,990 (92.03%) |
| 60+ | 565 (75.43%) |
| 90+ | 321 (69.18%) |

A subsequent `00` observation indicates that current status was observed at least once after delinquency. It does not establish sustained or permanent recovery.

Likewise, the absence of an observed subsequent current status does not establish permanent default. The observation window and available performance history constrain what can be concluded.

## Tools and Environment

- **Database:** PostgreSQL 18
- **SQL client:** DBeaver
- **Query language:** SQL
- **Data source:** Freddie Mac SFLLD Standard Sample 2021

The source files are pipe-delimited and do not contain a header row. For the initial raw import, fields are retained as text so that source values can be validated before transformation.

## Reproducing the Analysis

To reproduce the workflow:

1. Install PostgreSQL and configure a database connection.
2. Obtain the 2021 Standard Sample directly from Freddie Mac.
3. Import the origination and performance text files into PostgreSQL as raw tables, preserving their original values.
4. Create the `freddiemac` schema if it does not already exist.
5. Use the raw table names expected by the scripts:
   - `freddiemac.sample_orig2021`
   - `freddiemac.sample_perf2021`
6. Execute the SQL scripts in numerical order from the `sql/` directory.
7. Inspect the validation outputs and analytical results.

The scripts are designed around the source files and schema described above. Differences in source releases, file layouts, or imported table structures may require adjustments.

## Limitations

The results should be interpreted within the boundaries of the dataset and analytical design.

- **Sample scope:** The analysis uses the 2021 Standard Sample, not the complete Freddie Mac mortgage population.
- **Observation period:** Outcomes are restricted to the first 24 months after the first scheduled payment month.
- **Descriptive design:** Observed associations do not establish causation or independent predictive effects.
- **Group sizes:** Some origination-characteristic categories contain relatively few loans, limiting the precision of their observed rates.
- **Observation constraints:** Performance records and the available observation window limit conclusions about delinquency recovery and persistence.
- **Data definitions:** Special status codes, modification indicators, unavailable values, and zero-balance events require interpretation according to Freddie Mac's documentation.
- **Source data:** Freddie Mac states that its historical dataset is subject to change and does not guarantee that it is complete or error-free.

The analysis does not attempt to estimate future default probability, construct a credit score, or recommend lending decisions.

## Repository Contents

```text
.
├── README.md
├── .gitignore
├── sql/
│   ├── 01_raw_validation.sql
│   ├── 02_staging.sql
│   ├── 03_analytics_table.sql
│   ├── 04_profiling.sql
│   └── 05_analysis.sql
├── documentation/
│   ├── Freddie Mac SFLLD Early Delinquency Project Report.pdf
│   ├── Workbook - data_profiling.csv
│   ├── Workbook - dictionary_origination.csv
│   ├── Workbook - dictionary_performance.csv
│   ├── Workbook - governance.csv
│   ├── Workbook - workflow.csv
└── data/
    └── README.md
```

## References

- [Freddie Mac — Single-Family Loan-Level Dataset](https://www.freddiemac.com/research/datasets/sf-loanlevel-dataset)
- [Freddie Mac — SFLLD Data Download](https://claritydownload.fmapps.freddiemac.com/CRT/#/sflld)
- [Freddie Mac, *Single-Family Loan-Level Dataset User Guide*, Release 48, October 2026](https://www.freddiemac.com/fmac-resources/research/pdf/user_guide.pdf)
- [Freddie Mac, *File Headers*, July 2026](https://www.freddiemac.com/fmac-resources/research/docs/file_headers_july_2026.zip)

---

This repository documents an independent analytical project. It is not affiliated with, endorsed by, or sponsored by Freddie Mac.