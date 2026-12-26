# Реляционная база данных MOBA

Учебный проект на PostgreSQL для хранения игровой статистики: сезонов, матчей, составов команд, покупок и рейтинга игроков.

- **11 таблиц** с первичными и внешними ключами, ограничениями `UNIQUE` и `CHECK`.
- **Пять табличных функций на SQL:** история матчей, сезонный рейтинг, статистика по героям, покупки игрока и состав матча.
- **Нормализация:** профиль хранится в `game.Player`, сезонные результаты отдельно в `game.Rating`. Составной ключ `(PlayerID, SeasonID)` не позволяет завести две записи рейтинга для одного игрока в одном сезоне.

## Основные связи

```mermaid
erDiagram
  PLAYER ||--o{ RATING : has
  SEASON ||--o{ RATING : groups
  SEASON ||--o{ MATCH : includes
  PATCH ||--o{ MATCH : defines_version
  MATCH ||--o{ MATCH_TEAM : includes
  MATCH_TEAM ||--o{ MATCH_PARTICIPANT : includes
  PLAYER ||--o{ MATCH_PARTICIPANT : plays
  HERO ||--o{ MATCH_PARTICIPANT : selected_as
  MATCH_PARTICIPANT ||--o{ PURCHASE : makes
  ITEM ||--o{ PURCHASE : bought_as
  ITEM ||--o{ ITEM_RECIPE : parent
  ITEM ||--o{ ITEM_RECIPE : component
```

## Запуск

Выполните [setup.sql](setup.sql) в **пустой базе PostgreSQL** через pgAdmin (Query Tool) или `psql -v ON_ERROR_STOP=1 -d moba_demo -f setup.sql`. Затем выполните [demo.sql](demo.sql): файл добавляет вымышленные записи, вызывает пять функций и откатывает добавление данных. Запускайте демо только в отдельной учебной базе.

Скрипт подготовлен по учебному отчёту. Публичная версия не содержит исходный отчёт, реальных пользовательских данных или полей для хранения паролей. Функции объявлены как `LANGUAGE sql`, не PL/pgSQL.
