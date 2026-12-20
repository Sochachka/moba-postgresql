-- Public portfolio version of a PostgreSQL coursework project.
-- Run in a new, empty database.
BEGIN;

CREATE SCHEMA IF NOT EXISTS game;

 -- 1. Пользователь
CREATE TABLE game.Player (
   "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
   Nickname VARCHAR(50) NOT NULL,
   Email VARCHAR(100) NOT NULL,
   RegistrationDate DATE NOT NULL DEFAULT CURRENT_DATE,
   AccountStatus VARCHAR(20) NOT NULL DEFAULT 'active',

  CONSTRAINT PK_Player PRIMARY KEY ("ID"),
  CONSTRAINT UC_Player_Nickname UNIQUE (Nickname),
  CONSTRAINT UC_Player_Email UNIQUE (Email),
  CONSTRAINT CK_Player_Status CHECK (AccountStatus IN ('active','blocked','deleted')),
  CONSTRAINT CK_Player_Email CHECK (Email LIKE '%@%.%')
);

-- 2. Рейтинг
CREATE TABLE game.Rating (
  PlayerID INTEGER NOT NULL,
  SeasonID INTEGER NOT NULL,
  Rank VARCHAR(30) NOT NULL,
  RatingPoints INTEGER NOT NULL DEFAULT 0,
  PlaceInRating INTEGER NULL,
  CONSTRAINT PK_Rating PRIMARY KEY (PlayerID, SeasonID),
  CONSTRAINT FK_Rating_Player FOREIGN KEY (PlayerID)
   REFERENCES game.Player("ID") ON DELETE CASCADE,
  CONSTRAINT CK_Rating_Points CHECK (RatingPoints >= 0),
  CONSTRAINT CK_Rating_Place CHECK (PlaceInRating > 0 OR PlaceInRating IS NULL)
);

-- 3. Сезон
CREATE TABLE game.Season (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  "Name" VARCHAR(50) NOT NULL,
  StartDate DATE NOT NULL,
  EndDate DATE NULL,
  CONSTRAINT PK_Season PRIMARY KEY ("ID"),
  CONSTRAINT UC_Season_Name UNIQUE ("Name"),
  CONSTRAINT CK_Season_Dates CHECK (EndDate IS NULL OR EndDate >= StartDate)
);

-- 4. Патч
CREATE TABLE game.Patch (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  "Number" VARCHAR(20) NOT NULL,
  ReleaseDate DATE NOT NULL,
  CONSTRAINT PK_Patch PRIMARY KEY ("ID"),
  CONSTRAINT UC_Patch_Number UNIQUE ("Number")
);

-- 5. Матч
CREATE TABLE game.Match (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  StartTime TIMESTAMP NOT NULL,
  DurationMinutes INTEGER NOT NULL,
  MatchResult VARCHAR(20) NOT NULL,
  PatchID INTEGER NOT NULL,
  SeasonID INTEGER NOT NULL,
  CONSTRAINT PK_Match PRIMARY KEY ("ID"),
  CONSTRAINT FK_Match_Patch FOREIGN KEY (PatchID) REFERENCES game.Patch("ID"),
  CONSTRAINT FK_Match_Season FOREIGN KEY (SeasonID) REFERENCES game.Season("ID"),
  CONSTRAINT CK_Match_Duration CHECK (DurationMinutes > 0),
  CONSTRAINT CK_Match_Result CHECK (MatchResult IN ('win_left','win_right','draw')),
  CONSTRAINT CK_Match_StartTime CHECK (StartTime <= CURRENT_TIMESTAMP)
);

-- 6. Команда матча
CREATE TABLE game.MatchTeam (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  MatchID INTEGER NOT NULL,
  Side VARCHAR(10) NOT NULL,

  CONSTRAINT PK_MatchTeam PRIMARY KEY ("ID"),
  CONSTRAINT FK_MatchTeam_Match FOREIGN KEY (MatchID)
   REFERENCES game.Match("ID") ON DELETE CASCADE,
  CONSTRAINT UC_MatchTeam_Side UNIQUE (MatchID, Side),
  CONSTRAINT CK_MatchTeam_Side CHECK (Side IN ('Radiant', 'Dire'))
);

-- 7. Персонаж
CREATE TABLE game.Hero (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  "Name" VARCHAR(50) NOT NULL,
  Abilities VARCHAR(200) NULL,
  CONSTRAINT PK_Hero PRIMARY KEY ("ID"),
  CONSTRAINT UC_Hero_Name UNIQUE ("Name")
);

-- 8. Предмет
CREATE TABLE game.Item (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  "Name" VARCHAR(50) NOT NULL,
  Cost INTEGER NOT NULL,
  CONSTRAINT PK_Item PRIMARY KEY ("ID"),
  CONSTRAINT UC_Item_Name UNIQUE ("Name"),
  CONSTRAINT CK_Item_Cost CHECK (Cost >= 0)
);

-- 9. Рецепт предмета
CREATE TABLE game.ItemRecipe (
  ItemID INTEGER NOT NULL,
  ComponentID INTEGER NOT NULL,
  CONSTRAINT PK_ItemRecipe PRIMARY KEY (ItemID, ComponentID),
  CONSTRAINT FK_ItemRecipe_Item FOREIGN KEY (ItemID)
   REFERENCES game.Item("ID") ON DELETE CASCADE,
  CONSTRAINT FK_ItemRecipe_Component FOREIGN KEY (ComponentID)
   REFERENCES game.Item("ID") ON DELETE CASCADE,
  CONSTRAINT CK_ItemRecipe_Self CHECK (ItemID <> ComponentID)
);

-- 10. Участник матча
CREATE TABLE game.MatchParticipant (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  MatchTeamID INTEGER NOT NULL,
  PlayerID INTEGER NOT NULL,
  HeroID INTEGER NOT NULL,
  Kills INTEGER NOT NULL DEFAULT 0,
  Deaths INTEGER NOT NULL DEFAULT 0,
  Assists INTEGER NOT NULL DEFAULT 0,
  CreepsKilled INTEGER NOT NULL DEFAULT 0,
  EarnedGold INTEGER NOT NULL DEFAULT 0,
  ParticipantRole VARCHAR(20) NULL,
  Praise VARCHAR(200) NULL,
  CONSTRAINT PK_MatchParticipant PRIMARY KEY ("ID"),
  CONSTRAINT FK_MP_Team FOREIGN KEY (MatchTeamID)
   REFERENCES game.MatchTeam("ID") ON DELETE CASCADE,
  CONSTRAINT FK_MP_Player FOREIGN KEY (PlayerID) REFERENCES game.Player("ID"),
  CONSTRAINT FK_MP_Hero FOREIGN KEY (HeroID) REFERENCES game.Hero("ID"),
  CONSTRAINT UC_MP_PlayerInMatch UNIQUE (MatchTeamID, PlayerID),
  CONSTRAINT UC_MP_HeroInTeam UNIQUE (MatchTeamID, HeroID),
  CONSTRAINT UC_MP_RoleInTeam UNIQUE (MatchTeamID, ParticipantRole),
  CONSTRAINT CK_MP_Stats CHECK (
   Kills >= 0 AND Deaths >= 0 AND Assists >= 0
   AND CreepsKilled >= 0 AND EarnedGold >= 0

  ),
  CONSTRAINT CK_MP_Role CHECK (
    ParticipantRole IN ('Carry', 'Mid', 'Offlane', 'Support 4', 'Support 5')
  )
);

-- 11. Покупка предмета
CREATE TABLE game.Purchase (
  "ID" INTEGER NOT NULL GENERATED ALWAYS AS IDENTITY,
  MatchParticipantID INTEGER NOT NULL,
  ItemID INTEGER NOT NULL,
  PurchaseTime TIMESTAMP NOT NULL,
  CONSTRAINT PK_Purchase PRIMARY KEY ("ID"),
  CONSTRAINT FK_Purchase_MP FOREIGN KEY (MatchParticipantID)
   REFERENCES game.MatchParticipant("ID") ON DELETE CASCADE,
  CONSTRAINT FK_Purchase_Item FOREIGN KEY (ItemID) REFERENCES game.Item("ID"),
  CONSTRAINT UC_Purchase_MP_Item UNIQUE (MatchParticipantID, ItemID)
);

-- Дополнительный внешний ключ для рейтинга на сезон
ALTER TABLE game.Rating
ADD CONSTRAINT FK_Rating_Season
FOREIGN KEY (SeasonID) REFERENCES game.Season("ID") ON DELETE CASCADE;

CREATE OR REPLACE FUNCTION game.get_player_matches(
  p_player_id INTEGER,
  p_from DATE,
  p_to DATE
)
RETURNS TABLE (
  match_id INTEGER,
  start_time TIMESTAMP,
  duration INTEGER,
  result VARCHAR(20),
  hero_name VARCHAR(50)
)
LANGUAGE sql STABLE AS $$
  SELECT m."ID", m.StartTime, m.DurationMinutes,
      m.MatchResult, h."Name"
  FROM game.MatchParticipant mp
  JOIN game.MatchTeam mt ON mp.MatchTeamID = mt."ID"
  JOIN game.Match m ON mt.MatchID = m."ID"


   JOIN game.Hero h ON mp.HeroID = h."ID"
   WHERE mp.PlayerID = p_player_id
     AND m.StartTime::date BETWEEN p_from AND p_to;
 $$;

CREATE OR REPLACE FUNCTION game.get_season_rating(
   p_season_id INTEGER
 )
 RETURNS TABLE (
   player_id INTEGER,
   nickname VARCHAR(50),
   player_rank VARCHAR(30),
   rating_points INTEGER,
   rating_place INTEGER
 )
 LANGUAGE sql STABLE AS $$
   SELECT pl."ID", pl.Nickname, r.Rank,
       r.RatingPoints, r.PlaceInRating
   FROM game.Rating r
   JOIN game.Player pl ON r.PlayerID = pl."ID"
   WHERE r.SeasonID = p_season_id;
 $$;

CREATE OR REPLACE FUNCTION game.get_player_hero_stats(
   p_player_id INTEGER
 )
 RETURNS TABLE (
   hero_name VARCHAR(50),
   matches_played BIGINT,
   total_kills BIGINT,
   total_deaths BIGINT,
   total_assists BIGINT
 )
 LANGUAGE sql STABLE AS $$
   SELECT h."Name", COUNT(mp."ID"),
       SUM(mp.Kills), SUM(mp.Deaths), SUM(mp.Assists)
   FROM game.MatchParticipant mp
   JOIN game.Hero h ON mp.HeroID = h."ID"
   WHERE mp.PlayerID = p_player_id
   GROUP BY h."Name";
 $$;

CREATE OR REPLACE FUNCTION game.get_match_purchases(
  p_match_id INTEGER,
  p_player_id INTEGER
)
RETURNS TABLE (
  item_name VARCHAR(50),
  item_cost INTEGER,
  purchase_time TIMESTAMP,
  hero_name VARCHAR(50)
)
LANGUAGE sql STABLE AS $$
  SELECT i."Name", i.Cost, pu.PurchaseTime, h."Name"
  FROM game.Purchase pu
  JOIN game.Item i ON pu.ItemID = i."ID"
  JOIN game.MatchParticipant mp
    ON pu.MatchParticipantID = mp."ID"
  JOIN game.MatchTeam mt ON mp.MatchTeamID = mt."ID"
  JOIN game.Hero h ON mp.HeroID = h."ID"
  WHERE mt.MatchID = p_match_id
    AND mp.PlayerID = p_player_id;
$$;

CREATE OR REPLACE FUNCTION game.get_match_roster(
  p_match_id INTEGER
)
RETURNS TABLE (
  nickname VARCHAR(50),
  team_side VARCHAR(10),
  hero_name VARCHAR(50),
  participant_role VARCHAR(20),
  kills INTEGER,
  deaths INTEGER,
  assists INTEGER,
  earned_gold INTEGER
)
LANGUAGE sql STABLE AS $$
  SELECT pl.Nickname, mt.Side, h."Name",
       mp.ParticipantRole, mp.Kills, mp.Deaths,
       mp.Assists, mp.EarnedGold
  FROM game.MatchParticipant mp
  JOIN game.Player pl ON mp.PlayerID = pl."ID"
  JOIN game.MatchTeam mt ON mp.MatchTeamID = mt."ID"
  JOIN game.Hero h ON mp.HeroID = h."ID"
  WHERE mt.MatchID = p_match_id;
$$;

COMMIT;
