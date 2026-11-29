-- 02_views.sql | run after the first ingest has loaded some rows.
-- Re-running is safe (CREATE OR REPLACE). Run each view one at a time.
-- Looker Studio reads these views, not the raw table.

-- =========================================================
-- v_latest: the current trending board (latest snapshot only)
-- =========================================================
CREATE OR REPLACE VIEW `analog-ace-512914-s0.yt_live.v_latest` AS
WITH latest AS (
  SELECT MAX(snapshot_ts) AS ts
  FROM `analog-ace-512914-s0.yt_live.video_snapshots`
)
SELECT
  s.snapshot_ts,
  s.trend_rank,
  s.video_id,
  s.title,
  s.channel_title,
  COALESCE(c.category_name, 'Other')                          AS category_name,
  s.published_at,
  TIMESTAMP_DIFF(s.snapshot_ts, s.published_at, HOUR)         AS hours_since_publish,
  s.view_count,
  s.like_count,
  s.comment_count,
  SAFE_DIVIDE(s.like_count + s.comment_count, s.view_count)   AS engagement_rate
FROM `analog-ace-512914-s0.yt_live.video_snapshots` s
JOIN latest l
  ON s.snapshot_ts = l.ts
LEFT JOIN `analog-ace-512914-s0.yt_live.category_lookup` c
  ON s.category_id = c.category_id;

-- =========================================================
-- v_growth: views gained between consecutive snapshots of the same video
-- =========================================================
CREATE OR REPLACE VIEW `analog-ace-512914-s0.yt_live.v_growth` AS
WITH with_prev AS (
  SELECT
    snapshot_ts,
    video_id,
    title,
    channel_title,
    view_count,
    LAG(view_count)  OVER (PARTITION BY video_id ORDER BY snapshot_ts) AS prev_views,
    LAG(snapshot_ts) OVER (PARTITION BY video_id ORDER BY snapshot_ts) AS prev_ts
  FROM `analog-ace-512914-s0.yt_live.video_snapshots`
)
SELECT
  snapshot_ts,
  video_id,
  title,
  channel_title,
  view_count,
  view_count - prev_views                                    AS views_added,
  TIMESTAMP_DIFF(snapshot_ts, prev_ts, MINUTE)               AS minutes_between,
  SAFE_DIVIDE(
    view_count - prev_views,
    TIMESTAMP_DIFF(snapshot_ts, prev_ts, MINUTE) / 60.0
  )                                                          AS views_per_hour
FROM with_prev
WHERE prev_views IS NOT NULL;

-- =========================================================
-- v_top_movers_6h: videos that gained the most views in the last 6 hours
-- =========================================================
CREATE OR REPLACE VIEW `analog-ace-512914-s0.yt_live.v_top_movers_6h` AS
WITH recent AS (
  SELECT *
  FROM `analog-ace-512914-s0.yt_live.video_snapshots`
  WHERE snapshot_ts >= TIMESTAMP_SUB(
    (SELECT MAX(snapshot_ts) FROM `analog-ace-512914-s0.yt_live.video_snapshots`),
    INTERVAL 6 HOUR
  )
)
SELECT
  video_id,
  ANY_VALUE(title)             AS title,
  ANY_VALUE(channel_title)     AS channel_title,
  MAX(view_count) - MIN(view_count) AS views_gained_6h,
  COUNT(*)                     AS snapshots_seen
FROM recent
GROUP BY video_id
HAVING COUNT(*) >= 2;

-- =========================================================
-- v_category_summary: what is trending, by category (latest snapshot)
-- =========================================================
CREATE OR REPLACE VIEW `analog-ace-512914-s0.yt_live.v_category_summary` AS
SELECT
  category_name,
  COUNT(*)                          AS videos,
  SUM(view_count)                   AS total_views,
  ROUND(AVG(engagement_rate), 4)    AS avg_engagement_rate,
  ROUND(AVG(hours_since_publish), 1) AS avg_age_hours
FROM `analog-ace-512914-s0.yt_live.v_latest`
GROUP BY category_name;

-- =========================================================
-- v_channel_leaderboard: channels that show up most in trending, all history
-- =========================================================
CREATE OR REPLACE VIEW `analog-ace-512914-s0.yt_live.v_channel_leaderboard` AS
SELECT
  channel_title,
  COUNT(DISTINCT video_id)                       AS distinct_videos,
  COUNT(*)                                       AS appearances,
  ROUND(AVG(trend_rank), 1)                      AS avg_rank,
  RANK() OVER (ORDER BY COUNT(*) DESC)           AS appearance_rank
FROM `analog-ace-512914-s0.yt_live.video_snapshots`
GROUP BY channel_title;
