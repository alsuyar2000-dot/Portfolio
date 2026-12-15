/* Проект «Секреты Тёмнолесья»
 * Цель проекта: изучить влияние характеристик игроков и их игровых персонажей 
 * на покупку внутриигровой валюты «райские лепестки», а также оценить 
 * активность игроков при совершении внутриигровых покупок
 * 
 * Автор: Яруллина Алсу 
*/

-- Часть 1. Исследовательский анализ данных
-- Задача 1. Исследование доли платящих игроков
-- 1.1. Доля платящих пользователей по всем данным:
SELECT COUNT(payer) AS count_users,
       SUM(payer) AS payer_users,
       ROUND(AVG(payer), 2) AS part_payer_users
FROM fantasy.users;

-- 1.2. Доля платящих пользователей в разрезе расы персонажа:
SELECT
    r.race AS race,
    COUNT(*) AS total_users,
    SUM(u.payer) AS total_payers,
    AVG(u.payer)::numeric(5,4) AS share_payers
FROM fantasy.users AS u
LEFT JOIN fantasy.race AS r USING(race_id)
GROUP BY r.race
ORDER BY share_payers DESC;

-- Задача 2. Исследование внутриигровых покупок
-- 2.1. Статистические показатели по полю amount:
SELECT COUNT(*) AS count_buys,
       SUM(amount) AS sum_amount,
       MAX(amount) AS max_amount,
       MIN(amount) AS min_amount,
       ROUND(AVG(amount)::numeric, 4) AS avg_amount,
       PERCENTILE_CONT(0.5) WITHIN GROUP(ORDER BY amount) AS percentile_cont,
       STDDEV(amount) AS stand_dev
FROM fantasy.events e 
WHERE amount > 0;
-- 2.2: Аномальные нулевые покупки:
SELECT
    COUNT(*) FILTER (WHERE amount = 0) AS count_null_amount,
    COUNT(*) AS total_amounts,
    ROUND(COUNT(*) FILTER (WHERE amount = 0)::numeric / COUNT(*), 4) AS percentage
FROM fantasy.events; 

-- 2.3: Популярные эпические предметы:
-- Общее количество внутриигровых продаж в абсолютном и относительном значениях
SELECT DISTINCT game_items AS game_items,           
       COUNT(e.transaction_id) OVER(PARTITION BY i.game_items) AS count_transaction,
       COUNT(e.transaction_id) OVER(PARTITION BY i.game_items)::REAL/(SELECT COUNT(*) AS total FROM fantasy.events WHERE amount > 0) AS  item_percentage
FROM fantasy.events AS e 
JOIN fantasy.items AS i 
ON e.item_code = i.item_code
WHERE amount > 0
ORDER BY count_transaction DESC;


SELECT game_items,
       COUNT(DISTINCT id) AS unique_players_with_item,
       (COUNT(DISTINCT id)::REAL/(SELECT COUNT(DISTINCT id) FROM fantasy.users))::NUMERIC(5,4) AS percentage_of_total_buyers
FROM fantasy.events AS e 
LEFT JOIN fantasy.items AS i 
ON e.item_code = i.item_code
WHERE amount > 0
GROUP BY game_items
ORDER BY unique_players_with_item DESC, percentage_of_total_buyers DESC;

-- Часть 2. Решение ad hoc-задачи
-- Задача: Зависимость активности игроков от расы персонажа:
-- 1. Общее количество зарегистрированных игроков по расам
WITH count_players AS ( 
SELECT COUNT(id) AS count_player, -- количество зарегистрированных игроков для каждой расы
       race
FROM fantasy.users AS u 
LEFT JOIN fantasy.race AS r 
ON u.race_id = r.race_id 
GROUP BY race 
), 
-- 2. Игроки, совершившие покупки
count_buy_players AS (
SELECT COUNT(DISTINCT e.id) AS count_buy_player, -- количество игроков, которые совершили внутриигровую покупку сгруппированные по расе 
       race
FROM fantasy.race AS r 
JOIN  fantasy.users AS u  ON r.race_id = u.race_id 
JOIN fantasy.events AS e  ON u.id = e.id
WHERE amount > 0
GROUP BY race
), 
-- 3. Платящие среди покупателей
count_payer_players AS (
SELECT COUNT(id) AS count_payer, -- количество платящих игроков для каждой расы 
       race      
FROM fantasy.race AS r 
JOIN  fantasy.users AS u ON r.race_id = u.race_id 
WHERE payer = 1 AND u.id IN (SELECT DISTINCT e.id FROM fantasy.events e WHERE e.amount > 0)
GROUP BY race
), 

-- 4. Детальная статистика покупок по каждому покупателю
buyer_purchase_stats AS (
SELECT r.race,
       COUNT(e.transaction_id) AS purchases_per_user,
       (SUM(e.amount)::real/COUNT(e.transaction_id))::NUMERIC(19, 4) AS avg_purchases_price,
       (SUM(e.amount)::REAL/COUNT(DISTINCT e.id))::NUMERIC(19, 4) AS avg_total_amount_per_users
FROM fantasy.events e
JOIN fantasy.users u ON e.id = u.id
LEFT JOIN fantasy.race r ON u.race_id = r.race_id
WHERE e.amount > 0
GROUP BY r.race 
)
-- 6. Финальный результат
SELECT 
    cp.race,
    cp.count_player,
    cbp.count_buy_player,
    (cbp.count_buy_player::real/count_player)::NUMERIC(19, 4) AS percentage_of_total_player,
    cpp.count_payer,
    (cpp.count_payer::real/count_buy_player)::NUMERIC(19, 4) AS percentage_of_payer_buyer,
    (purchases_per_user::real/cbp.count_buy_player)::NUMERIC(19, 4) AS avg_purchases_per_buyer,
    avg_purchases_price,
    avg_total_amount_per_users
FROM count_players cp
LEFT JOIN count_buy_players cbp ON cp.race = cbp.race
LEFT JOIN count_payer_players cpp ON cp.race = cpp.race
LEFT JOIN buyer_purchase_stats bps ON cp.race = bps.race
ORDER BY cp.count_player DESC, cbp.count_buy_player DESC, cpp.count_payer DESC;




