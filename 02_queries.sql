-- ============================================================
-- DVD Rental — Analytical Queries
-- ============================================================


-- ── 1. Revenue and rentals by category ──────────────────────
SELECT
    c.name                                AS category,
    COUNT(r.rental_id)                    AS total_rentals,
    ROUND(SUM(p.amount), 2)               AS total_revenue,
    ROUND(AVG(p.amount), 2)               AS avg_payment,
    ROUND(SUM(p.amount) * 100.0 /
          SUM(SUM(p.amount)) OVER (), 2)  AS revenue_share_pct
FROM category c
JOIN film_category fc ON fc.category_id = c.category_id
JOIN film          f  ON f.film_id      = fc.film_id
JOIN inventory     inv ON inv.film_id    = f.film_id
JOIN rental        r  ON r.inventory_id = inv.inventory_id
JOIN payment       p  ON p.rental_id    = r.rental_id
GROUP BY c.name
ORDER BY total_revenue DESC;


-- ── 2. Top-15 customers by total spend ──────────────────────
SELECT
    customer_id,
    full_name,
    city,
    country,
    total_rentals,
    total_spent,
    late_returns,
    RANK() OVER (ORDER BY total_spent DESC) AS spend_rank
FROM v_customer_summary
ORDER BY total_spent DESC
LIMIT 15;


-- ── 3. Top-10 most rented films ─────────────────────────────
SELECT
    title,
    category,
    rating,
    rental_rate,
    times_rented,
    total_revenue,
    avg_rental_days
FROM v_film_stats
ORDER BY times_rented DESC
LIMIT 10;


-- ── 4. Monthly revenue trend ────────────────────────────────
SELECT
    TO_CHAR(DATE_TRUNC('month', payment_date), 'YYYY-MM') AS month,
    COUNT(payment_id)                                      AS payments,
    ROUND(SUM(amount), 2)                                  AS revenue,
    ROUND(AVG(amount), 2)                                  AS avg_payment,
    ROUND(SUM(amount) - LAG(SUM(amount))
          OVER (ORDER BY DATE_TRUNC('month', payment_date)), 2) AS mom_diff
FROM payment
GROUP BY DATE_TRUNC('month', payment_date)
ORDER BY month;


-- ── 5. Late returns analysis ─────────────────────────────────
-- Films returned after the allowed rental period
SELECT
    f.title,
    c.name                            AS category,
    f.rental_duration                 AS allowed_days,
    ROUND(AVG(EXTRACT(DAY FROM (r.return_date - r.rental_date))), 1) AS avg_actual_days,
    COUNT(*) FILTER (
        WHERE r.return_date > r.rental_date + f.rental_duration * INTERVAL '1 day'
    )                                 AS late_returns,
    COUNT(r.rental_id)                AS total_rentals,
    ROUND(
        COUNT(*) FILTER (
            WHERE r.return_date > r.rental_date + f.rental_duration * INTERVAL '1 day'
        ) * 100.0 / COUNT(r.rental_id), 1
    )                                 AS late_return_pct
FROM film f
JOIN film_category fc ON fc.film_id     = f.film_id
JOIN category      c  ON c.category_id  = fc.category_id
JOIN inventory    inv ON inv.film_id     = f.film_id
JOIN rental        r  ON r.inventory_id = inv.inventory_id
WHERE r.return_date IS NOT NULL
GROUP BY f.film_id, f.title, c.name, f.rental_duration
HAVING COUNT(r.rental_id) >= 5
ORDER BY late_return_pct DESC
LIMIT 20;


-- ── 6. Actor productivity & revenue ─────────────────────────
SELECT
    a.actor_id,
    a.first_name || ' ' || a.last_name  AS actor,
    COUNT(DISTINCT fa.film_id)          AS films_count,
    COUNT(r.rental_id)                  AS total_rentals,
    ROUND(SUM(p.amount), 2)             AS total_revenue,
    RANK() OVER (ORDER BY SUM(p.amount) DESC) AS revenue_rank
FROM actor a
JOIN film_actor   fa  ON fa.actor_id    = a.actor_id
JOIN inventory    inv ON inv.film_id    = fa.film_id
JOIN rental        r  ON r.inventory_id = inv.inventory_id
JOIN payment       p  ON p.rental_id    = r.rental_id
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY total_revenue DESC
LIMIT 15;


-- ── 7. Inventory utilisation per store ──────────────────────
-- How many copies of each film each store has vs how often rented
SELECT
    s.store_id,
    ci.city                          AS store_city,
    f.title,
    COUNT(DISTINCT inv.inventory_id) AS copies_in_store,
    COUNT(r.rental_id)               AS times_rented,
    ROUND(COUNT(r.rental_id) * 1.0 /
          NULLIF(COUNT(DISTINCT inv.inventory_id), 0), 1) AS rentals_per_copy
FROM store s
JOIN address   a   ON a.address_id   = s.address_id
JOIN city      ci  ON ci.city_id     = a.city_id
JOIN inventory inv ON inv.store_id   = s.store_id
JOIN film      f   ON f.film_id      = inv.film_id
LEFT JOIN rental r ON r.inventory_id = inv.inventory_id
GROUP BY s.store_id, ci.city, f.film_id, f.title
ORDER BY rentals_per_copy DESC
LIMIT 20;


-- ── 8. Films never rented (dead stock) ───────────────────────
SELECT
    f.film_id,
    f.title,
    f.rental_rate,
    f.replacement_cost,
    c.name AS category
FROM film f
JOIN film_category fc ON fc.film_id    = f.film_id
JOIN category      c  ON c.category_id = fc.category_id
WHERE NOT EXISTS (
    SELECT 1
    FROM inventory inv
    JOIN rental r ON r.inventory_id = inv.inventory_id
    WHERE inv.film_id = f.film_id
)
ORDER BY f.replacement_cost DESC;


-- ── 9. Customer segmentation by rental frequency ─────────────
WITH rental_counts AS (
    SELECT
        customer_id,
        COUNT(*) AS rental_count
    FROM rental
    GROUP BY customer_id
)
SELECT
    CASE
        WHEN rental_count >= 35 THEN 'Superfan (35+)'
        WHEN rental_count >= 25 THEN 'Active (25-34)'
        WHEN rental_count >= 15 THEN 'Regular (15-24)'
        WHEN rental_count >= 5  THEN 'Casual (5-14)'
        ELSE 'One-time (1-4)'
    END                      AS segment,
    COUNT(*)                 AS customer_count,
    ROUND(AVG(rental_count), 1) AS avg_rentals
FROM rental_counts
GROUP BY 1
ORDER BY MIN(rental_count) DESC;


-- ── 10. Revenue per country (top 15) ────────────────────────
SELECT
    co.country,
    COUNT(DISTINCT cu.customer_id)  AS customers,
    COUNT(p.payment_id)             AS payments,
    ROUND(SUM(p.amount), 2)         AS total_revenue,
    ROUND(AVG(p.amount), 2)         AS avg_payment,
    RANK() OVER (ORDER BY SUM(p.amount) DESC) AS revenue_rank
FROM country co
JOIN city     ci ON ci.country_id  = co.country_id
JOIN address  a  ON a.city_id      = ci.city_id
JOIN customer cu ON cu.address_id  = a.address_id
JOIN payment  p  ON p.customer_id  = cu.customer_id
GROUP BY co.country
ORDER BY total_revenue DESC
LIMIT 15;


-- ── 11. Staff comparison: head-to-head ──────────────────────
SELECT
    staff_name,
    SUM(transactions)        AS total_transactions,
    ROUND(SUM(revenue), 2)   AS total_revenue,
    ROUND(AVG(avg_payment), 2) AS overall_avg_payment,
    ROUND(SUM(revenue) * 100.0 / SUM(SUM(revenue)) OVER (), 1) AS revenue_share_pct
FROM v_staff_monthly
GROUP BY staff_id, staff_name
ORDER BY total_revenue DESC;


-- ── 12. Window: running revenue by staff member ─────────────
SELECT
    staff_name,
    TO_CHAR(month, 'YYYY-MM')  AS month,
    revenue,
    SUM(revenue) OVER (
        PARTITION BY staff_id
        ORDER BY month
    )                          AS running_revenue
FROM v_staff_monthly
ORDER BY staff_name, month;


-- ── 13. Film rating popularity: rentals and revenue ─────────
SELECT
    f.rating,
    COUNT(DISTINCT f.film_id)   AS film_count,
    COUNT(r.rental_id)          AS total_rentals,
    ROUND(SUM(p.amount), 2)     AS total_revenue,
    ROUND(AVG(p.amount), 2)     AS avg_payment,
    ROUND(AVG(f.length), 0)     AS avg_film_length_min
FROM film f
JOIN inventory inv ON inv.film_id     = f.film_id
JOIN rental     r  ON r.inventory_id  = inv.inventory_id
JOIN payment    p  ON p.rental_id     = r.rental_id
GROUP BY f.rating
ORDER BY total_rentals DESC;


-- ── 14. Customers active in first month vs retained ──────────
-- Cohort-style: did customers who rented in May 2005
-- come back in June 2005?
WITH may_customers AS (
    SELECT DISTINCT customer_id
    FROM rental
    WHERE rental_date >= '2005-05-01' AND rental_date < '2005-06-01'
),
june_customers AS (
    SELECT DISTINCT customer_id
    FROM rental
    WHERE rental_date >= '2005-06-01' AND rental_date < '2005-07-01'
)
SELECT
    COUNT(m.customer_id)                                  AS may_customers,
    COUNT(j.customer_id)                                  AS returned_in_june,
    ROUND(COUNT(j.customer_id) * 100.0 /
          COUNT(m.customer_id), 1)                        AS retention_pct
FROM may_customers m
LEFT JOIN june_customers j ON j.customer_id = m.customer_id;


-- ── 15. Executive dashboard ─────────────────────────────────
SELECT
    (SELECT COUNT(*)              FROM customer WHERE active = 1) AS active_customers,
    (SELECT COUNT(*)              FROM film)                       AS total_films,
    (SELECT COUNT(*)              FROM rental)                     AS total_rentals,
    (SELECT ROUND(SUM(amount), 2) FROM payment)                    AS total_revenue,
    (SELECT ROUND(AVG(amount), 2) FROM payment)                    AS avg_payment,
    (SELECT COUNT(*) FROM rental WHERE return_date IS NULL)        AS currently_rented_out,
    (SELECT COUNT(*)
     FROM rental r
     JOIN inventory inv ON inv.inventory_id = r.inventory_id
     JOIN film       f  ON f.film_id        = inv.film_id
     WHERE r.return_date IS NULL
       AND NOW() > r.rental_date + f.rental_duration * INTERVAL '1 day'
    )                                                              AS currently_overdue;
