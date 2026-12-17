# Source Data

This directory documents the external data required to reproduce the project. **The Freddie Mac source data is not included in this repository.**

## Dataset

**Provider:** Freddie Mac  
**Dataset:** Single-Family Loan-Level Dataset (SFLLD)  
**Dataset selection:** Standard Sample, 2021 vintage

The project uses the following files from the 2021 sample archive:

| File | Description | Records used |
|---|---|---:|
| `sample_orig_2021.txt` | Loan origination attributes | 50,000 |
| `sample_perf_2021.txt` | Monthly loan performance history | 2,657,066 |

The files are distributed in `sample_2021.zip`.

## Header reference files

The source files do not contain a header row. The field positions were interpreted using Freddie Mac's file-header reference materials:

- `file_headers_july_2026.zip`
  - `origination_data_file_header.txt`
  - `performance_data_file_header.txt`

These header files are reference materials used to map source columns during staging. They are not required as database tables.

## Obtaining the source files

Obtain the dataset and its documentation directly from Freddie Mac:

- [Freddie Mac SFLLD dataset page](https://www.freddiemac.com/research/datasets/sf-loanlevel-dataset)
- [Freddie Mac data download portal](https://claritydownload.fmapps.freddiemac.com/CRT/)

Access may require registration and sign-in. Consult Freddie Mac's current documentation and applicable terms before downloading or using the data.

## Local preparation

For the workflow documented in this repository:

1. Download the 2021 Standard Sample archive and extract the two source text files.
2. Obtain the corresponding file-header reference materials.
3. Import the origination and performance files into PostgreSQL as pipe-delimited, headerless raw tables, initially preserving all fields as text.
4. Use the table names expected by the SQL scripts:
   - `freddiemac.sample_orig2021`
   - `freddiemac.sample_perf2021`
5. Run the SQL scripts in the order described in the root `README.md`.

The SQL workflow assumes the source files and field layouts used in this project. If Freddie Mac changes the files, field definitions, or release documentation, review the staging logic before reusing the scripts.

## Data handling and publication

Do not commit the source archives, extracted source files, database dumps, or loan-level exports to this repository.

The repository documents the analytical workflow; it does not grant permission to redistribute Freddie Mac data or derived materials. Before publishing reports, tables, charts, or other outputs, review the terms applicable to the dataset and confirm that the proposed materials comply with Freddie Mac's publication and data-use requirements.

For the project's analytical scope, see the root `README.md`.
