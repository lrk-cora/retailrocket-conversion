USE retailrocket;

-- 小时和星期按 UTC。FROM_UNIXTIME 会跟随会话时区，先固定，避免同一批数据换一台机器高峰就变了。
SET time_zone = '+00:00';
-- 默认 1024 字符会把长路径截断，截断后的不同路径会被收成同一条。
SET SESSION group_concat_max_len = 1048576;

-- =================================================================
-- 探究用户行为在时间上的分布规律，是否存在活跃高峰
-- 这里的 pv 是全部行为次数，不是模块 1 里只统计 view 的浏览量。
-- 24 个小时相加应等于 events_rows。null_hour_rows 大于 0 说明有时间戳没被分进 0–23 点。

SELECT
    COUNT(*) AS events_rows,
    SUM(FROM_UNIXTIME(timestamp / 1000) IS NULL) AS null_hour_rows
FROM events;

-- 按小时统计行为次数、UV，找日内活跃高峰
SELECT
    HOUR(FROM_UNIXTIME(timestamp / 1000)) AS hour_of_day,
    COUNT(*) AS pv,
    COUNT(DISTINCT visitorid) AS uv
FROM events
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- 按星期统计行为PV、UV，看周维度规律
SELECT
	DAYOFWEEK(FROM_UNIXTIME(timestamp / 1000)) AS week_day_num,
    DAYNAME(FROM_UNIXTIME(timestamp / 1000)) AS week_day_name,
    COUNT(*) AS pv,
    COUNT(DISTINCT visitorid) AS uv
FROM events
GROUP BY week_day_num, week_day_name
ORDER BY week_day_num;


-- ==================================================================
-- 每一笔订单一行。transactionid 相同的多件商品收成一次下单，时间取该单最早的一条。
-- 下单前次数是这个用户在该单之前的全部浏览和加购，不限商品。

WITH pay_orders AS (
    SELECT
        visitorid,
        transactionid,
        MIN(timestamp) AS pay_ts
    FROM events
    WHERE event = 'transaction'
      AND transactionid IS NOT NULL
    GROUP BY visitorid, transactionid
),
user_all_behavior AS (
    SELECT
        visitorid,
        timestamp AS beh_ts,
        event
    FROM events
    WHERE event IN ('view', 'addtocart')
)
SELECT
    p.visitorid,
    p.transactionid,
    p.pay_ts,
    COUNT(CASE WHEN b.event = 'view' THEN 1 END) AS view_cnt_before_pay,
    COUNT(CASE WHEN b.event = 'addtocart' THEN 1 END) AS cart_cnt_before_pay
FROM pay_orders p
LEFT JOIN user_all_behavior b
    ON p.visitorid = b.visitorid
    AND b.beh_ts < p.pay_ts
GROUP BY p.visitorid, p.transactionid, p.pay_ts;

-- 后续建议汇总：浏览、加购数量的均值和中位数（python）

-- 提取下单前的行为序列，统计高频路径
WITH pay_orders AS (
    SELECT
        visitorid,
        transactionid,
        MIN(timestamp) AS pay_ts
    FROM events
    WHERE event = 'transaction'
      AND transactionid IS NOT NULL
    GROUP BY visitorid, transactionid
),
beh_before_pay AS (
    SELECT
        p.visitorid,
        p.transactionid,
        p.pay_ts,
        b.event,
        b.timestamp AS beh_ts
    FROM pay_orders p
    INNER JOIN events b
        ON p.visitorid = b.visitorid
        AND b.timestamp < p.pay_ts
        AND b.event IN ('view', 'addtocart')
),
path_concat AS (
    SELECT
        visitorid,
        transactionid,
        COUNT(*) AS step_cnt,
        GROUP_CONCAT(event ORDER BY beh_ts SEPARATOR '→') AS behavior_path
    FROM beh_before_pay
    GROUP BY visitorid, transactionid
),
path_complete AS (
    -- 被 group_concat_max_len 截断时，箭头数加一会对不上真实步数，这些路径不进入频次统计。
    SELECT behavior_path
    FROM path_concat
    WHERE step_cnt = 1 + (
        CHAR_LENGTH(behavior_path) - CHAR_LENGTH(REPLACE(behavior_path, '→', ''))
    ) / CHAR_LENGTH('→')
)
SELECT
    behavior_path,
    COUNT(*) AS path_cnt
FROM path_complete
GROUP BY behavior_path
ORDER BY path_cnt DESC;


-- ===========================================================================
-- 用户两次连续行为的时间间隔分布
WITH user_behavior_sorted AS (
    SELECT
        visitorid,
        event,
        timestamp AS curr_ts,
        LAG(timestamp) OVER (PARTITION BY visitorid ORDER BY timestamp) AS prev_ts
    FROM events
),
interval_calc AS (
    SELECT
        visitorid,
        event,
        curr_ts,
        prev_ts,
        (curr_ts - prev_ts) / 1000 / 60 AS interval_min
    FROM user_behavior_sorted
    WHERE prev_ts IS NOT NULL
)
SELECT * FROM interval_calc;