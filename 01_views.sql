-- ============================================================
-- DVD Rental — Analytical Views
-- Works on top of the standard dvdrental sample database.
-- ============================================================

-- Full rental history with film, customer, staff and revenue
CREATE OR REPLACE VIEW v_rental_detail AS
SELECT
    r.rental_id,
    r.rental_date,
    r.return_date,
    EXTRACT(DAY FROM (r.return_date - r.rental_date)) AS rental_days,
    f.film_id,
    f.title,
    f.rental_duration          AS allowed_days,
    EXTRACT(DAY FROM (r.return_date - r.rental_date))
        - f.rental_duration    AS overdue_days,
    c.category_id,
    c.name                     AS category,
    cu.customer_id,
    cu.first_name || ' ' || cu.last_name AS customer_name,
    ci.city                    AS customer_city,
    co.country                 AS customer_country,
    s.staff_id,
    s.first_name || ' ' || s.last_name AS staff_name,
    p.amount                   AS payment_amount
FROM rental r
JOIN inventory   inv ON inv.inventory_id = r.inventory_id
JOIN film          f ON f.film_id        = inv.film_id
JOIN film_category fc ON fc.film_id      = f.film_id
JOIN category      c ON c.category_id   = fc.category_id
JOIN customer     cu ON cu.customer_id  = r.customer_id
JOIN address       a ON a.address_id    = cu.address_id
JOIN city         ci ON ci.city_id      = a.city_id
JOIN country      co ON co.country_id   = ci.country_id
JOIN staff         s ON s.staff_id      = r.staff_id
LEFT JOIN payment  p ON p.rental_id     = r.rental_id;


-- Customer lifetime stats
CREATE OR REPLACE VIEW v_customer_summary AS
SELECT
    cu.customer_id,
    cu.first_name || ' ' || cu.last_name  AS full_name,
    cu.email,
    ci.city,
    co.country,
    cu.create_date                         AS registered,
    COUNT(r.rental_id)                     AS total_rentals,
    COALESCE(SUM(p.amount), 0)             AS total_spent,
    ROUND(AVG(p.amount), 2)                AS avg_payment,
    MAX(r.rental_date)                     AS last_rental_date,
    COUNT(r.rental_id) FILTER (
        WHERE r.return_date > r.rental_date + f.rental_duration * INTERVAL '1 day'
    )                                      AS late_returns
FROM customer cu
JOIN address   a  ON a.address_id  = cu.address_id
JOIN city      ci ON ci.city_id    = a.city_id
JOIN country   co ON co.country_id = ci.country_id
LEFT JOIN rental   r ON r.customer_id  = cu.customer_id
LEFT JOIN payment  p ON p.rental_id    = r.rental_id
LEFT JOIN inventory inv ON inv.inventory_id = r.inventory_id
LEFT JOIN film     f  ON f.film_id     = inv.film_id
GROUP BY cu.customer_id, cu.first_name, cu.last_name, cu.email,
         ci.city, co.country, cu.create_date;


-- Film popularity and revenue
CREATE OR REPLACE VIEW v_film_stats AS
SELECT
    f.film_id,
    f.title,
    f.rating,
    f.rental_rate,
    f.rental_duration,
    f.length,
    f.replacement_cost,
    c.name                    AS category,
    COUNT(r.rental_id)        AS times_rented,
    COALESCE(SUM(p.amount), 0) AS total_revenue,
    ROUND(AVG(EXTRACT(DAY FROM (r.return_date - r.rental_date))), 1) AS avg_rental_days
FROM film f
JOIN film_category fc ON fc.film_id     = f.film_id
JOIN category      c  ON c.category_id  = fc.category_id
LEFT JOIN inventory   inv ON inv.film_id    = f.film_id
LEFT JOIN rental       r  ON r.inventory_id = inv.inventory_id
LEFT JOIN payment      p  ON p.rental_id    = r.rental_id
GROUP BY f.film_id, f.title, f.rating, f.rental_rate,
         f.rental_duration, f.length, f.replacement_cost, c.name;


-- Staff performance by month
CREATE OR REPLACE VIEW v_staff_monthly AS
SELECT
    s.staff_id,
    s.first_name || ' ' || s.last_name    AS staff_name,
    DATE_TRUNC('month', p.payment_date)   AS month,
    COUNT(p.payment_id)                   AS transactions,
    ROUND(SUM(p.amount), 2)               AS revenue,
    ROUND(AVG(p.amount), 2)               AS avg_payment
FROM staff s
JOIN payment p ON p.staff_id = s.staff_id
GROUP BY s.staff_id, s.first_name, s.last_name,
         DATE_TRUNC('month', p.payment_date);
