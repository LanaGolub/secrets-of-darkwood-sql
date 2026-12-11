/* Проект «Секреты Тёмнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * на покупку внутриигровой валюты «райские лепестки», а также оценить 
 * активность игроков при совершении внутриигровых покупок
 * 
 * Автор: Голубкова Светлана
 * Дата: 07.11.2025
*/

-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков

-- 1.1. Доля платящих пользователей по всем данным:
SELECT 
  COUNT(*) AS total_players,
  SUM(payer) AS paying_players,
  ROUND(AVG(payer) * 100, 2) AS paying_share_percent
FROM fantasy.users;

-- 1.2. Доля платящих пользователей в разрезе расы персонажа:
SELECT
  r.race AS character_race,
  COUNT(u.id) AS total_players_count,
  SUM(u.payer) AS paying_players_count,
  ROUND(AVG(u.payer) * 100, 2) AS paying_share_percent
FROM fantasy.users u
JOIN fantasy.race r ON u.race_id = r.race_id
GROUP BY r.race
ORDER BY r.race;

-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:
SELECT
    COUNT(*)                                   AS total_purchases,
    SUM(amount)                                AS total_amount,
    MIN(amount)                                AS min_amount,
    MAX(amount)                                AS max_amount,
    ROUND(AVG(amount)::NUMERIC, 2)        AS avg_amount,  -- приведение к NUMERIC
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY amount) AS median_amount,
    ROUND(STDDEV(amount)::NUMERIC, 2)    AS stddev_amount  -- приведение к NUMERIC
FROM fantasy.events
WHERE amount > 0;

-- 2.2: Аномальные нулевые покупки:
WITH total_stats AS (
    SELECT COUNT(*) AS total_count
    FROM fantasy.events
),
zero_purchases AS (
    SELECT COUNT(*) AS zero_count
    FROM fantasy.events
    WHERE amount = 0
)
SELECT
    zp.zero_count                                          AS zero_purchases_count,
    ROUND((zp.zero_count::NUMERIC / ts.total_count) * 100, 2) AS zero_purchases_percent
FROM zero_purchases zp, total_stats ts;

-- 2.3: Популярные эпические предметы:
WITH filtered_events AS (
    SELECT *
    FROM fantasy.events
    WHERE amount > 0
),
item_sales AS (
    SELECT
        e.item_code,
        COUNT(*) AS item_sales_count,
        COUNT(DISTINCT e.id) AS unique_purchase_count
    FROM filtered_events e
    GROUP BY e.item_code
),
total_stats AS (
    SELECT
        COUNT(*) AS total_sales,
        COUNT(DISTINCT e.id) AS total_unique_purchases
    FROM filtered_events e
)
SELECT
    i.game_items                                           AS item_name,
    isales.item_sales_count                             AS sales_count,
    ROUND((isales.item_sales_count::NUMERIC / ts.total_sales) * 100, 2) AS sales_percent,
    ROUND((isales.unique_purchase_count::NUMERIC / ts.total_unique_purchases) * 100, 2) AS purchase_share_percent
FROM item_sales isales
JOIN fantasy.items i ON isales.item_code = i.item_code
JOIN total_stats ts ON TRUE
ORDER BY isales.item_sales_count DESC;

-- Часть 2. Решение ad hoc-задачи
-- Задача: Зависимость активности игроков от расы персонажа:
WITH
race_players AS (
    SELECT
        r.race,
        COUNT(u.id) AS total_players
    FROM fantasy.users u
    JOIN fantasy.race r ON u.race_id = r.race_id
    GROUP BY r.race
),
paying_players AS (
    SELECT DISTINCT
        u.id,
        u.race_id
    FROM fantasy.users u
    JOIN fantasy.events e ON u.id = e.id
    WHERE e.amount > 0
),
race_paying_stats AS (
    SELECT
        r.race,
        COUNT(pp.id) AS paying_players,
        COUNT(CASE WHEN u.payer <> 0 THEN 1 END) AS truly_paying_players
    FROM paying_players pp
    JOIN fantasy.users u ON pp.id = u.id
    JOIN fantasy.race r ON pp.race_id = r.race_id
    GROUP BY r.race
),
player_activity AS (
    SELECT
        u.id,
        u.race_id,
        COUNT(e.id) AS purchase_count,
        SUM(e.amount) AS total_spent
    FROM fantasy.users u
    JOIN fantasy.events e ON u.id = e.id
    WHERE e.amount > 0
    GROUP BY u.id, u.race_id
),
race_activity_stats AS (
    SELECT
        r.race,
        AVG(pa.purchase_count) AS avg_purchases_per_player,
        SUM(pa.total_spent) / SUM(pa.purchase_count) AS avg_purchase_value,
        AVG(pa.total_spent) AS avg_total_spent_per_player
    FROM player_activity pa
    JOIN fantasy.race r ON pa.race_id = r.race_id
    GROUP BY r.race
)
SELECT
    rp.race AS character_race,
    rp.total_players AS total_registered_players,
    COALESCE(rps.paying_players, 0) AS paying_players_count,
    ROUND((COALESCE(rps.paying_players, 0)::NUMERIC / rp.total_players) * 100, 2) AS paying_players_percent,
    ROUND((COALESCE(rps.truly_paying_players, 0)::NUMERIC / NULLIF(rps.paying_players, 0)) * 100, 2) AS truly_paying_share_percent,
    COALESCE(ras.avg_purchases_per_player, 0) AS avg_purchases_per_paying_player,
    ROUND(COALESCE(ras.avg_purchase_value, 0)::NUMERIC, 2) AS avg_purchase_value,
    ROUND(COALESCE(ras.avg_total_spent_per_player, 0)::NUMERIC, 2) AS avg_total_spent_per_paying_player
FROM race_players rp
LEFT JOIN race_paying_stats rps ON rp.race = rps.race
LEFT JOIN race_activity_stats ras ON rp.race = ras.race
ORDER BY rp.race;


