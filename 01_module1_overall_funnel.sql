USE retailrocket;


-- ==========================================================================================
-- 平台整体的浏览量 PV、独立访客 UV、加购事件量、成交订单量
SELECT
COUNT(IF(event = 'view', 1, NULL)) AS PV,
COUNT(DISTINCT visitorid) AS UV,
COUNT(IF(event = 'addtocart', 1, NULL)) AS add_cart_cnt,
(SELECT COUNT(DISTINCT transactionid) FROM events WHERE event = 'transaction' AND transactionid IS NOT NULL) AS order_cnt
FROM events;


-- ============================================================================================
-- 全链路转化漏斗。三个转化率都是同一批人的条件比例：
-- 浏览→加购 = 浏览过且加购过的人 / 浏览过的人
-- 浏览→下单 = 浏览过且下单过的人 / 浏览过的人
-- 加购→下单 = 加购过且下单过的人 / 加购过的人
-- 不能用「全部下单人数 / 加购人数」：没加购就下单的人会进分子，加购到下单会被抬高。
WITH user_flag AS (
    SELECT
        visitorid,
        MAX(event = 'view') AS has_view,
        MAX(event = 'addtocart') AS has_cart,
        MAX(event = 'transaction' AND transactionid IS NOT NULL) AS has_pay
    FROM events
    GROUP BY visitorid
)
SELECT
    SUM(has_view) AS view_uv,
    SUM(has_cart) AS cart_uv,
    SUM(has_pay) AS pay_uv,
    ROUND(SUM(has_view AND has_cart) / NULLIF(SUM(has_view), 0), 4) AS view2cart_rate,
    ROUND(SUM(has_view AND has_pay) / NULLIF(SUM(has_view), 0), 4) AS view2pay_rate,
    ROUND(SUM(has_cart AND has_pay) / NULLIF(SUM(has_cart), 0), 4) AS cart2pay_rate
FROM user_flag;


-- =========================================================================================
-- 用户分层分布：纯浏览用户、有加购但未下单用户、成功下单用户
WITH 
user_act_tag AS (
	SELECT
		visitorid,
        MAX(IF(event = 'addtocart', 1, 0)) AS has_cart,
        MAX(IF(event = 'transaction' AND transactionid IS NOT NULL, 1, 0)) AS has_pay
	FROM events
    GROUP BY visitorid
),
user_group AS (
	SELECT
		CASE
			WHEN has_pay = 1 THEN '成功下单用户'
            WHEN has_cart = 1 THEN '有加购但未下单用户'
            ELSE '纯浏览用户'
		END AS user_type
	FROM user_act_tag
)
SELECT
	user_type,
    COUNT(*) AS user_count,
    ROUND(COUNT(*) / (SELECT COUNT(*) FROM user_group), 4) AS user_ratio
FROM user_group
GROUP BY user_type;