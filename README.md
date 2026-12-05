# Live YouTube India Trending Tracker

An automated pipeline that tracks India's top-50 trending YouTube videos and shows how fast they're growing on a live dashboard.

**Dashboard:** [https://datastudio.google.com/reporting/d7497043-765d-4c31-b393-15036a8e5e34]

## What it does
- Collects India's trending YouTube videos on a schedule and stores every snapshot, so changes over time can be measured
- Calculates each video's views per hour, engagement rate, and category and channel trends
- Shows the results on a dashboard that updates as new data arrives

## How it works
1. **Fetch:** a Python script calls the YouTube Data API for India's most-popular videos
2. **Schedule:** GitHub Actions runs the script automatically on a cron schedule
3. **Store:** each run is appended to a BigQuery table as a timestamped snapshot
4. **Transform:** SQL views (CTEs, window functions such as `LAG` and `RANK`) turn the snapshots into growth, engagement, category and channel metrics
5. **Display:** Looker Studio reads the views and shows the dashboard

**Tools:** Python, YouTube Data API, GitHub Actions, BigQuery SQL, Looker Studio

## Repo contents
- `ingest.py`: fetches the videos and loads them into BigQuery
- `.github/workflows/ingest.yml`: the schedule
- `sql/`: table setup and the SQL views

<img width="997" height="747" alt="image" src="https://github.com/user-attachments/assets/3be3bf4c-fbc7-40bd-a9bd-28360b755d26" />

<img width="997" height="745" alt="image" src="https://github.com/user-attachments/assets/9ca6332f-1524-44ce-93fb-9c537236da96" />
