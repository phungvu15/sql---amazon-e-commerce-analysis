-- Order status mix
SELECT
	order_status,
	COUNT (*) AS order_lines,
	ROUND(SUM(revenue),0) AS revenue_gbp,
	ROUND(100.0* COUNT(*) / SUM(COUNT(*)) OVER (),1) AS pct_of_lines
FROM orders_clean
GROUP BY order_status 
ORDER BY order_lines DESC

-- Monthly revenue and month-over-month growth
WITH monthly AS (
SELECT 
	DATEFROMPARTS(YEAR(order_date), MONTH(order_date),1) AS month,
	COUNT (DISTINCT order_id) AS orders,
	SUM(revenue) AS revenue
FROM orders_clean
WHERE order_status = 'Delivered'
GROUP BY DATEFROMPARTS(YEAR(order_date), MONTH (order_date), 1)
)
SELECT 
	month,
	orders,
	ROUND (revenue,0) AS revenue_gbp,
	ROUND (100.0 * (revenue / LAG(revenue) OVER (ORDER BY month) - 1),1) AS mon_growth_pct
FROM monthly
ORDER BY month

-- Do bigger discounts still make money?
WITH banded AS (
	SELECT
		CASE WHEN discount_pct = 0 THEN '0%'
			WHEN discount_pct <= 10 THEN '5-10%'
			WHEN discount_pct <= 20 THEN '15-20%'
			ELSE '25-30%' END AS discount_band,
		discount_pct,
		revenue,
		profit
	FROM orders_clean
	WHERE order_status = 'Delivered'
	)
SELECT
	discount_band,
	COUNT(*) AS order_lines,
	ROUND(SUM(profit),0) AS profit_gbp,
	ROUND(100.0 * SUM(profit) / SUM(revenue),1) AS margin_pct
FROM banded
GROUP BY discount_band
ORDER BY MIN(discount_pct)


--customers_clean
SELECT DISTINCT 
	customer_id,
	customer_name,
	region,
	is_prime_member
INTO customers_clean
FROM customers
	
--prime vs. non-prime
WITH per_customer AS (
SELECT 
	c.customer_id,
	c.is_prime_member,
	COUNT(DISTINCT o.order_id) AS orders,
	SUM(o.revenue) AS revenue,
	SUM (o.profit) AS profit
FROM customers_clean c
JOIN orders_clean o ON o.customer_id = c.customer_id 
WHERE o.order_status = 'Delivered'
GROUP BY c.customer_id, c.is_prime_member 
)
SELECT 
	is_prime_member,
	COUNT(*) AS customers,
	ROUND(AVG(1.0 * orders),2) AS orders_per_customer,
	ROUND(SUM(revenue)/ SUM(orders),2) AS avg_order_value_gbp,
	ROUND(AVG(profit),2) AS profit_per_customer_gbp
FROM per_customer 
GROUP BY is_prime_member

--RETURN RATE AND LOST REVENUE BY CATEGORY
SELECT 
	p.category,
	COUNT(*) AS order_lines,
	SUM(CASE WHEN o.order_status = 'Returned' THEN 1 ELSE 0 END) AS returned_lines,
	ROUND(100.0 * SUM(CASE WHEN o.order_status = 'Returned' THEN 1 ELSE 0 END) / COUNT(*) ,1) AS return_rate_pct
FROM orders_clean o
JOIN products p ON p.product_id = o.product_id
WHERE o.order_status <> 'Canceled'
GROUP BY p.category
ORDER BY return_rate_pct DESC
