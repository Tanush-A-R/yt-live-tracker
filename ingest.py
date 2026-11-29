"""
ingest.py
Fetch India's currently most-popular YouTube videos and append one snapshot
(up to 50 rows) to a BigQuery table. Scheduled every 30 minutes by GitHub Actions.
"""
import os
import sys
from datetime import datetime, timezone

import pandas as pd
import requests
from google.cloud import bigquery

PROJECT_ID = os.environ.get("GCP_PROJECT_ID", "analog-ace-512914-s0")
TABLE_ID = f"{PROJECT_ID}.yt_live.video_snapshots"
API_URL = "https://www.googleapis.com/youtube/v3/videos"
REGION = "IN"

# Must match the table created in sql/01_setup.sql
SCHEMA = [
    bigquery.SchemaField("snapshot_ts", "TIMESTAMP"),
    bigquery.SchemaField("trend_rank", "INT64"),
    bigquery.SchemaField("video_id", "STRING"),
    bigquery.SchemaField("title", "STRING"),
    bigquery.SchemaField("channel_id", "STRING"),
    bigquery.SchemaField("channel_title", "STRING"),
    bigquery.SchemaField("category_id", "STRING"),
    bigquery.SchemaField("published_at", "TIMESTAMP"),
    bigquery.SchemaField("view_count", "INT64"),
    bigquery.SchemaField("like_count", "INT64"),
    bigquery.SchemaField("comment_count", "INT64"),
]


def fetch_trending(api_key):
    """Call the YouTube Data API and return the list of video items."""
    params = {
        "part": "snippet,statistics",
        "chart": "mostPopular",
        "regionCode": REGION,
        "maxResults": 50,
        "key": api_key,
    }
    resp = requests.get(API_URL, params=params, timeout=30)
    if resp.status_code != 200:
        # Print only status and body, never the URL, so the API key is not logged
        raise RuntimeError(f"YouTube API error {resp.status_code}: {resp.text[:300]}")
    items = resp.json().get("items", [])
    if not items:
        raise RuntimeError("YouTube API returned no videos")
    return items


def build_dataframe(items, snapshot_ts):
    """Flatten the API JSON into one row per video."""
    rows = []
    for position, item in enumerate(items, start=1):
        snippet = item.get("snippet", {})
        stats = item.get("statistics", {})
        rows.append(
            {
                "snapshot_ts": snapshot_ts,
                "trend_rank": position,
                "video_id": item["id"],
                "title": snippet.get("title"),
                "channel_id": snippet.get("channelId"),
                "channel_title": snippet.get("channelTitle"),
                "category_id": snippet.get("categoryId"),
                "published_at": snippet.get("publishedAt"),
                "view_count": stats.get("viewCount"),
                # Likes or comments can be hidden or disabled, so these may be missing
                "like_count": stats.get("likeCount"),
                "comment_count": stats.get("commentCount"),
            }
        )

    df = pd.DataFrame(rows)
    df["snapshot_ts"] = pd.to_datetime(df["snapshot_ts"], utc=True)
    df["published_at"] = pd.to_datetime(df["published_at"], utc=True)
    for col in ["trend_rank", "view_count", "like_count", "comment_count"]:
        # "Int64" (capital I) is pandas' nullable integer type, so missing values stay NULL
        df[col] = pd.to_numeric(df[col]).astype("Int64")
    return df


def load_to_bigquery(df):
    """Append the DataFrame to the BigQuery table using a batch load job."""
    client = bigquery.Client(project=PROJECT_ID)
    job_config = bigquery.LoadJobConfig(
        schema=SCHEMA,
        write_disposition=bigquery.WriteDisposition.WRITE_APPEND,
    )
    job = client.load_table_from_dataframe(df, TABLE_ID, job_config=job_config)
    job.result()  # wait for the load to finish; raises an error if it failed
    print(f"Loaded {len(df)} rows into {TABLE_ID}")


def main():
    api_key = os.environ.get("YOUTUBE_API_KEY")
    if not api_key:
        sys.exit("YOUTUBE_API_KEY is not set")

    snapshot_ts = datetime.now(timezone.utc)  # one timestamp shared by all rows of this run
    items = fetch_trending(api_key)
    print(f"Fetched {len(items)} videos at {snapshot_ts.isoformat()}")
    df = build_dataframe(items, snapshot_ts)
    load_to_bigquery(df)


if __name__ == "__main__":
    main()
