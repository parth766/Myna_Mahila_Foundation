# Myna Mahila Foundation — Data Analyst Intern Technical Assignment

**Case Study:** Myna Bolo & Myna mHealth Digital Platform  
**Analysis Window:** August 1, 2026 – January 20, 2027  

## Files Included

| File | Description |
| :--- | :--- |
| `myna_bolo_cleaned_data.xlsx` | Cleaned workbook (`users_cleaned`, `events_cleaned`, `chatbot_interactions_cleaned`), full `Cleaning_Log`, `Data_Quality_Rules`, `Quarantined_and_Removed` audit tab, and `Dashboard_Summary` with Excel charts. |
| `myna_bolo_sql_assessment.sql` | Commented **SQLite 3** queries covering pre-join checks and Tasks C1–C7 (joins, aggregations, CTEs, subqueries, and window functions). |
| `myna_bolo_dashboard.pdf` | 2-page product analytics dashboard (growth/MAU, state & channel reach, event mix, chatbot topic resolution, user funnel, cohort activity matrix, and KPI definitions). |
| `myna_bolo_insight_note.pdf` | 1-page insight note (Task E): 3 key findings, 2 practical recommendations, and dataset limitations / follow-up data request. |
| `myna_bolo_task_responses.pdf` | Written responses covering Task A (database concepts, keys, duplicate prevention, pre-join checks), Task B (cleaning rationale & quality rules), and Task F (learning agility). |
| `README.md` | Overview of tools used, reproduction steps, and assumptions made. |

---

## Tools Used

- **Python 3.14** (`pandas`, `openpyxl`, `sqlite3`, `matplotlib`) for data profiling, reproducible cleaning, running SQLite queries, and generating charts/workbook tables.
- **SQLite 3** (via Python's built-in `sqlite3` module) as the SQL database engine for Task C.
- **Microsoft Excel / `openpyxl`** for structured cleaned tables, conditional highlighting of flagged records, and summary charts.
- **HTML/CSS + Headless Chrome** for clean, portable PDF exports of the dashboard, 1-page insight note, and written responses.

---

## How to Reproduce the Analysis

1. **Inspect raw data & cleaning rules:** Open `myna_bolo_cleaned_data.xlsx` and review `Cleaning_Log` and `Quarantined_and_Removed` to see every row removed, standardized, nullified, or flagged.
2. **Load cleaned tables into SQLite:** Import the three cleaned sheets (`users_cleaned`, `events_cleaned`, `chatbot_interactions_cleaned`) into any SQLite 3 client (e.g., DB Browser for SQLite, `sqlite3` CLI, or Python `sqlite3`).
3. **Run the SQL assessment:** Execute `myna_bolo_sql_assessment.sql` top to bottom. It starts with primary-key and foreign-key sanity checks followed by Queries 1 through 7.
4. **Review visual & written outputs:** Open `myna_bolo_dashboard.pdf`, `myna_bolo_insight_note.pdf`, and `myna_bolo_task_responses.pdf`.

---

## Key Assumptions Made

1. **Duplicate handling:** Exact duplicates across all columns (`U0015`, `E00006`, `C00041`) are ingestion/export errors; keeping the first occurrence and removing the duplicate row restores unique primary keys without losing distinct behaviour.
2. **Orphan user ID (`U9999` on `E00011`):** Treated as a test record or unsynced account and quarantined out of `events_cleaned` (archived in `Quarantined_and_Removed`) so foreign-key integrity to `users_cleaned` holds cleanly.
3. **Missing categorical values (`U0008` state, `U0020` channel, `C00013` topic):** Retained and labeled `'Unknown'` rather than dropped, so valid user activity is preserved and missingness stays visible in aggregations.
4. **Invalid values (`E00021` `unknown_event`, `C00026` `message_count = -1`, `E00031` missing timestamp):**
   - `E00021` is kept in `events_cleaned` with `is_valid_for_analysis = 0` and excluded from product event counts and funnels.
   - `E00031` (`app_open` on Web) is kept with a `NULL` timestamp so it counts toward overall platform event totals while being safely excluded from monthly/time-series metrics.
   - `C00026`'s `-1` message count is set to `NULL` so average message counts are not distorted by a negative sentinel value.
5. **Chatbot start definition (Task C3):** Computed primarily from the `chatbot_start` event in `events_cleaned` (90 / 120 = 75.00%), while documenting the discrepancy against `chatbot_interactions_cleaned` (119 / 120 = 99.17%).
6. **Retention definition (Task C7):** Defined as recording at least one valid, timestamped platform event in both the signup calendar month (Month 0) and the following calendar month (Month 1). Users with zero Month-0 events (39 users who first became active in Month 1 or Month 2) are excluded from the Month-0-active churn cohort and noted as a limitation.

---

## Note on AI Tool Usage (Section 6)

In line with Section 6 of the assignment brief, **Gemini** was used as a working aid to help draft the Python data-cleaning/charting scripts, structure and check the SQLite queries, and format the PDF reports cleanly. All cleaning decisions, SQL outputs, and dashboard metrics were executed directly against the cleaned tables and verified so the full analysis can be reproduced and walked through step by step.

