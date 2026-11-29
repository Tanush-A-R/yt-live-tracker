-- 01_setup.sql | run ONCE in the BigQuery console, before the first ingest
-- Creates the dataset, the snapshot table and a small category lookup table.

CREATE SCHEMA IF NOT EXISTS `analog-ace-512914-s0.yt_live`
OPTIONS (location = 'US');

-- Append-only snapshot table: every run adds ~50 rows stamped with snapshot_ts.
-- Partitioned by day so queries that filter on date scan less data.
CREATE TABLE IF NOT EXISTS `analog-ace-512914-s0.yt_live.video_snapshots` (
  snapshot_ts   TIMESTAMP,
  trend_rank    INT64,
  video_id      STRING,
  title         STRING,
  channel_id    STRING,
  channel_title STRING,
  category_id   STRING,
  published_at  TIMESTAMP,
  view_count    INT64,
  like_count    INT64,
  comment_count INT64
)
PARTITION BY DATE(snapshot_ts);

-- YouTube returns category as a number; this maps it to a readable name.
CREATE OR REPLACE TABLE `analog-ace-512914-s0.yt_live.category_lookup` AS
SELECT * FROM UNNEST([
  STRUCT('1'  AS category_id, 'Film & Animation'      AS category_name),
  STRUCT('2',  'Autos & Vehicles'),
  STRUCT('10', 'Music'),
  STRUCT('15', 'Pets & Animals'),
  STRUCT('17', 'Sports'),
  STRUCT('19', 'Travel & Events'),
  STRUCT('20', 'Gaming'),
  STRUCT('22', 'People & Blogs'),
  STRUCT('23', 'Comedy'),
  STRUCT('24', 'Entertainment'),
  STRUCT('25', 'News & Politics'),
  STRUCT('26', 'Howto & Style'),
  STRUCT('27', 'Education'),
  STRUCT('28', 'Science & Technology'),
  STRUCT('29', 'Nonprofits & Activism')
]);
