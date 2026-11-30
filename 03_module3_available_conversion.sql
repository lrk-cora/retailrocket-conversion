USE retailrocket;

-- 同名对象可能是视图，也可能是上次失败留下的表。按实际类型删除。
SET @drop_sql = (
    SELECT CASE TABLE_TYPE
        WHEN 'VIEW' THEN 'DROP VIEW v_event_with_available'
        WHEN 'BASE TABLE' THEN 'DROP TABLE v_event_with_available'
    END
    FROM information_schema.tables
    WHERE table_schema = 'retailrocket'
      AND table_name = 'v_event_with_available'
);
SET @drop_sql = IFNULL(@drop_sql, 'SELECT 1');
PREPARE drop_stmt FROM @drop_sql;
EXECUTE drop_stmt;
DEALLOCATE PREPARE drop_stmt;

DROP TABLE IF EXISTS item_available_zip;
DROP TABLE IF EXISTS item_available_log;

-- 同一商品、同一时刻只保留一个在售状态。不使用 WITH，避免客户端把语句拆开。
CREATE TABLE item_available_log (
    itemid      INT NOT NULL,
    available   TINYINT NOT NULL,
    start_time  BIGINT NOT NULL,
    PRIMARY KEY (itemid, start_time)
);

INSERT INTO item_available_log (itemid, available, start_time)
SELECT itemid, MAX(CAST(value AS UNSIGNED)), timestamp
FROM item_properties
WHERE property = 'available'
GROUP BY itemid, timestamp;

CREATE TABLE item_available_zip (
    itemid      INT NOT NULL,
    available   TINYINT NOT NULL,
    start_time  BIGINT NOT NULL,
    end_time    BIGINT NULL,
    PRIMARY KEY (itemid, start_time)
);

INSERT INTO item_available_zip (itemid, available, start_time, end_time)
SELECT
    itemid,
    available,
    start_time,
    LEAD(start_time) OVER (PARTITION BY itemid ORDER BY start_time) AS end_time
FROM item_available_log;

DROP TABLE item_available_log;

-- 行为发生时已经生效的 available。start_time <= 行为时间 < 下一次变更。
CREATE VIEW v_event_with_available AS
SELECT
    e.timestamp,
    e.visitorid,
    e.event,
    e.itemid,
    e.transactionid,
    z.available
FROM events e
INNER JOIN item_available_zip z
    ON z.itemid = e.itemid
    AND e.timestamp >= z.start_time
    AND (z.end_time IS NULL OR e.timestamp < z.end_time);


-- ======================================================================================
-- 问题 1：下架商品是否仍被浏览，以及占全部浏览的比例。
-- offline_among_all_views 的分母是 events 里的全部浏览。
-- offline_among_matched 的分母只是能对上快照的浏览，不能写成占全部浏览。
SELECT
    SUM(available = 0) AS offline_view_cnt,
    (SELECT COUNT(*) FROM events WHERE event = 'view') AS all_view_cnt,
    ROUND(
        SUM(available = 0) / NULLIF((SELECT COUNT(*) FROM events WHERE event = 'view'), 0),
        4
    ) AS offline_among_all_views,
    COUNT(*) AS matched_view_cnt,
    SUM(available = 1) AS onsale_view_cnt,
    ROUND(SUM(available = 0) / NULLIF(COUNT(*), 0), 4) AS offline_among_matched
FROM v_event_with_available
WHERE event = 'view';


-- =======================================================================================
-- 问题 2：在售和下架的加购、下单转化率。
-- 同一人、同一件商品、同一种状态，并且加购或下单不早于该状态下的第一次浏览。
WITH viewed AS (
    SELECT
        available,
        visitorid,
        itemid,
        MIN(timestamp) AS first_view_ts
    FROM v_event_with_available
    WHERE event = 'view'
    GROUP BY available, visitorid, itemid
),
carted AS (
    SELECT
        available,
        visitorid,
        itemid,
        MIN(timestamp) AS first_cart_ts
    FROM v_event_with_available
    WHERE event = 'addtocart'
    GROUP BY available, visitorid, itemid
),
ordered AS (
    SELECT
        available,
        visitorid,
        itemid,
        MIN(timestamp) AS first_order_ts
    FROM v_event_with_available
    WHERE event = 'transaction'
      AND transactionid IS NOT NULL
    GROUP BY available, visitorid, itemid
)
SELECT
    v.available,
    COUNT(*) AS view_pairs,
    COUNT(c.visitorid) AS cart_after_view,
    COUNT(o.visitorid) AS order_after_view,
    ROUND(COUNT(c.visitorid) / NULLIF(COUNT(*), 0), 4) AS view_to_addcart_rate,
    ROUND(COUNT(o.visitorid) / NULLIF(COUNT(*), 0), 4) AS view_to_order_rate
FROM viewed v
LEFT JOIN carted c
    ON c.available = v.available
    AND c.visitorid = v.visitorid
    AND c.itemid = v.itemid
    AND c.first_cart_ts >= v.first_view_ts
LEFT JOIN ordered o
    ON o.available = v.available
    AND o.visitorid = v.visitorid
    AND o.itemid = v.itemid
    AND o.first_order_ts >= v.first_view_ts
GROUP BY v.available
ORDER BY v.available;


-- ================================================================================================
-- 问题 3：下架时产生的加购、下单，是不是全部没有有效成交。
-- 加购按（用户 + 商品）。下单要求 transactionid 非空。
WITH cart_offline AS (
    SELECT
        visitorid,
        itemid,
        MIN(timestamp) AS cart_time
    FROM v_event_with_available
    WHERE event = 'addtocart'
      AND available = 0
    GROUP BY visitorid, itemid
),
order_after_cart AS (
    SELECT
        c.visitorid,
        c.itemid,
        MAX(o.available = 1) AS ordered_when_onsale
    FROM cart_offline c
    INNER JOIN v_event_with_available o
        ON o.visitorid = c.visitorid
        AND o.itemid = c.itemid
        AND o.event = 'transaction'
        AND o.transactionid IS NOT NULL
        AND o.timestamp > c.cart_time
    GROUP BY c.visitorid, c.itemid
),
offline_orders AS (
    SELECT visitorid, itemid, transactionid
    FROM v_event_with_available
    WHERE event = 'transaction'
      AND available = 0
      AND transactionid IS NOT NULL
)
SELECT
    (SELECT COUNT(*) FROM cart_offline) AS offline_cart_pairs,
    (SELECT COUNT(*) FROM order_after_cart) AS offline_cart_then_order_pairs,
    (SELECT SUM(ordered_when_onsale) FROM order_after_cart) AS offline_cart_then_onsale_order_pairs,
    (SELECT COUNT(*) FROM (
        SELECT DISTINCT visitorid, itemid FROM offline_orders
    ) offline_order_pairs) AS offline_order_pairs,
    (SELECT COUNT(DISTINCT transactionid) FROM offline_orders) AS offline_order_cnt;
