USE retailrocket;


-- ===========================================================================
-- 构建视图（这几个查询都需要用到）
 DROP VIEW IF EXISTS v_event_with_cat;
 CREATE VIEW v_event_with_cat AS
 
-- 递归构建类目层级树
WITH RECURSIVE 
category_hierarchy AS (
	SELECT 
		categoryid, 
        parentid,
        categoryid AS root_catid
	FROM category_tree
    WHERE parentid IS NULL
    
    UNION ALL
    
    SELECT
		t.categoryid,
        t.parentid,
        ch.root_catid
	FROM category_tree t
    INNER JOIN category_hierarchy ch ON t.parentid = ch.categoryid
),

-- 构建拉链表（知道不一样商品在不同时间段所属的类目）
item_cat_log AS (
	SELECT 
		itemid,
		CAST(value AS UNSIGNED) AS categoryid,
		timestamp AS start_time
    FROM item_properties
    WHERE property = 'categoryid'
),
item_cat_zip AS (
	SELECT 
		itemid,
        categoryid,
        start_time,
        LEAD(start_time) OVER (
			PARTITION BY itemid
            ORDER BY start_time
		) AS end_time
	FROM item_cat_log
)

-- 用户行为匹配类目编号（时序快照）
SELECT e.*, iz.categoryid, ch.root_catid
FROM events e 
INNER JOIN item_cat_zip iz
	ON e.itemid = iz.itemid
	AND e.timestamp >= iz.start_time
	AND (e.timestamp < iz.end_time OR iz.end_time IS NULL)
INNER JOIN category_hierarchy ch 
	ON iz.categoryid = ch.categoryid;


-- ===============================================================================================
-- 问题 1：各一级类目的浏览量、加购量、成交订单量。按浏览量降序，靠前的是流量主力。
-- 视图里已经有 root_catid，不再连接 category_hierarchy。
SELECT
    root_catid AS 一级类目ID,
    COUNT(IF(event = 'view', 1, NULL)) AS PV_浏览量,
    COUNT(IF(event = 'addtocart', 1, NULL)) AS add_cart_cnt_加购量,
    COUNT(DISTINCT IF(event = 'transaction', transactionid, NULL)) AS order_cnt_成交订单量
FROM v_event_with_cat
GROUP BY root_catid
ORDER BY PV_浏览量 DESC;


-- ==============================================================================================
-- 问题 2：各类目浏览→下单、加购→下单是否有高低差异，并标出高浏览低转化类目。
-- 大盘按人只计一次。高浏览 = 浏览人数不低于全部一级类目浏览人数的中位数。
WITH user_cat_action AS (
    SELECT
        root_catid,
        visitorid,
        MAX(IF(event = 'view', 1, 0)) AS has_view,
        MAX(IF(event = 'addtocart', 1, 0)) AS has_addcart,
        MAX(IF(event = 'transaction', 1, 0)) AS has_order
    FROM v_event_with_cat
    GROUP BY root_catid, visitorid
),
visitor_once AS (
    SELECT
        visitorid,
        MAX(has_view) AS has_view,
        MAX(has_addcart) AS has_addcart,
        MAX(has_order) AS has_order
    FROM user_cat_action
    GROUP BY visitorid
),
avg_rate AS (
    SELECT
        ROUND(SUM(has_order) / NULLIF(SUM(has_view), 0), 4) AS global_view_order_rate,
        ROUND(SUM(has_order) / NULLIF(SUM(has_addcart), 0), 4) AS global_addcart_order_rate
    FROM visitor_once
),
cat_summary AS (
    SELECT
        root_catid,
        SUM(has_view) AS view_uv,
        SUM(has_addcart) AS addcart_uv,
        SUM(has_order) AS order_uv,
        ROUND(SUM(has_order) / NULLIF(SUM(has_view), 0), 4) AS view_to_order_rate,
        ROUND(SUM(has_order) / NULLIF(SUM(has_addcart), 0), 4) AS addcart_to_order_rate
    FROM user_cat_action
    GROUP BY root_catid
),
median_uv AS (
    SELECT AVG(view_uv) AS med
    FROM (
        SELECT
            view_uv,
            ROW_NUMBER() OVER (ORDER BY view_uv) AS rn,
            COUNT(*) OVER () AS cnt
        FROM cat_summary
    ) ranked
    WHERE rn IN (FLOOR((cnt + 1) / 2), CEIL((cnt + 1) / 2))
)
SELECT
    root_catid AS 一级类目ID,
    view_uv,
    addcart_uv,
    order_uv,
    view_to_order_rate,
    addcart_to_order_rate,
    (SELECT global_view_order_rate FROM avg_rate) AS global_view_order_rate,
    (SELECT global_addcart_order_rate FROM avg_rate) AS global_addcart_order_rate,
    CASE
        WHEN view_uv >= (SELECT med FROM median_uv)
         AND view_to_order_rate < (SELECT global_view_order_rate FROM avg_rate)
        THEN '是'
        ELSE '否'
    END AS is_high_view_low_convert
FROM cat_summary
ORDER BY view_uv DESC;


-- ==============================================================================================
-- 问题 3：同一类目的加购意愿和下单意愿是否同步。标出加购转化率高于大盘、下单转化率低于大盘的类目。
-- 大盘同样按人只计一次。
WITH user_cat_action AS (
    SELECT
        root_catid,
        visitorid,
        MAX(IF(event = 'view', 1, 0)) AS has_view,
        MAX(IF(event = 'addtocart', 1, 0)) AS has_addcart,
        MAX(IF(event = 'transaction', 1, 0)) AS has_order
    FROM v_event_with_cat
    GROUP BY root_catid, visitorid
),
visitor_once AS (
    SELECT
        visitorid,
        MAX(has_view) AS has_view,
        MAX(has_addcart) AS has_addcart,
        MAX(has_order) AS has_order
    FROM user_cat_action
    GROUP BY visitorid
),
global_baseline AS (
    SELECT
        ROUND(SUM(has_addcart) / NULLIF(SUM(has_view), 0), 4) AS global_view_addcart_rate,
        ROUND(SUM(has_order) / NULLIF(SUM(has_view), 0), 4) AS global_view_order_rate,
        ROUND(SUM(has_order) / NULLIF(SUM(has_addcart), 0), 4) AS global_addcart_order_rate
    FROM visitor_once
),
cat_summary AS (
    SELECT
        root_catid,
        SUM(has_view) AS view_uv,
        SUM(has_addcart) AS addcart_uv,
        SUM(has_order) AS order_uv,
        ROUND(SUM(has_addcart) / NULLIF(SUM(has_view), 0), 4) AS view_to_addcart_rate,
        ROUND(SUM(has_order) / NULLIF(SUM(has_view), 0), 4) AS view_to_order_rate,
        ROUND(SUM(has_order) / NULLIF(SUM(has_addcart), 0), 4) AS addcart_to_order_rate
    FROM user_cat_action
    GROUP BY root_catid
)
SELECT
    cs.root_catid AS 一级类目ID,
    cs.view_uv,
    cs.addcart_uv,
    cs.order_uv,
    cs.view_to_addcart_rate,
    cs.view_to_order_rate,
    cs.addcart_to_order_rate,
    gb.global_view_addcart_rate,
    gb.global_view_order_rate,
    gb.global_addcart_order_rate,
    CASE
        WHEN cs.view_to_addcart_rate > gb.global_view_addcart_rate
         AND cs.view_to_order_rate < gb.global_view_order_rate
        THEN '是'
        ELSE '否'
    END AS is_abnormal
FROM cat_summary cs
CROSS JOIN global_baseline gb
ORDER BY cs.view_to_addcart_rate DESC;
