-- Run in a fresh demo database after setup.sql.
BEGIN;

INSERT INTO game.Player (Nickname, Email) VALUES ('demo-player', 'player@example.invalid');
INSERT INTO game.Season ("Name", StartDate) VALUES ('Demo season', CURRENT_DATE - 30);
INSERT INTO game.Patch ("Number", ReleaseDate) VALUES ('demo-1', CURRENT_DATE - 30);
INSERT INTO game.Hero ("Name") VALUES ('Demo hero');
INSERT INTO game.Item ("Name", Cost) VALUES ('Demo item', 150);
INSERT INTO game.Rating (PlayerID, SeasonID, Rank, RatingPoints, PlaceInRating)
SELECT p."ID", s."ID", 'Silver', 1250, 1
FROM game.Player p CROSS JOIN game.Season s
WHERE p.Nickname = 'demo-player' AND s."Name" = 'Demo season';
INSERT INTO game.Match (StartTime, DurationMinutes, MatchResult, PatchID, SeasonID)
SELECT CURRENT_DATE::timestamp - interval '1 day', 30, 'win_left', p."ID", s."ID"
FROM game.Patch p CROSS JOIN game.Season s
WHERE p."Number" = 'demo-1' AND s."Name" = 'Demo season';
INSERT INTO game.MatchTeam (MatchID, Side)
SELECT m."ID", sides.side FROM game.Match m
CROSS JOIN (VALUES ('Radiant'), ('Dire')) AS sides(side)
JOIN game.Season s ON m.SeasonID = s."ID"
WHERE s."Name" = 'Demo season';
INSERT INTO game.MatchParticipant
  (MatchTeamID, PlayerID, HeroID, Kills, Deaths, Assists, CreepsKilled, EarnedGold, ParticipantRole)
SELECT mt."ID", p."ID", h."ID", 5, 2, 8, 90, 7500, 'Mid'
FROM game.MatchTeam mt JOIN game.Match m ON mt.MatchID = m."ID"
JOIN game.Season s ON m.SeasonID = s."ID"
CROSS JOIN game.Player p CROSS JOIN game.Hero h
WHERE s."Name" = 'Demo season' AND mt.Side = 'Radiant'
  AND p.Nickname = 'demo-player' AND h."Name" = 'Demo hero';
INSERT INTO game.Purchase (MatchParticipantID, ItemID, PurchaseTime)
SELECT mp."ID", i."ID", m.StartTime + interval '5 minutes'
FROM game.MatchParticipant mp JOIN game.Player p ON mp.PlayerID = p."ID"
JOIN game.MatchTeam mt ON mp.MatchTeamID = mt."ID"
JOIN game.Match m ON mt.MatchID = m."ID"
JOIN game.Season s ON m.SeasonID = s."ID"
CROSS JOIN game.Item i
WHERE p.Nickname = 'demo-player' AND s."Name" = 'Demo season' AND i."Name" = 'Demo item';

-- Each result should contain one row.
SELECT * FROM game.get_player_matches((SELECT "ID" FROM game.Player WHERE Nickname = 'demo-player'), CURRENT_DATE - 7, CURRENT_DATE);
SELECT * FROM game.get_season_rating((SELECT "ID" FROM game.Season WHERE "Name" = 'Demo season'));
SELECT * FROM game.get_player_hero_stats((SELECT "ID" FROM game.Player WHERE Nickname = 'demo-player'));
SELECT * FROM game.get_match_purchases(
  (SELECT m."ID" FROM game.Match m JOIN game.Season s ON s."ID" = m.SeasonID WHERE s."Name" = 'Demo season'),
  (SELECT "ID" FROM game.Player WHERE Nickname = 'demo-player'));
SELECT * FROM game.get_match_roster(
  (SELECT m."ID" FROM game.Match m JOIN game.Season s ON s."ID" = m.SeasonID WHERE s."Name" = 'Demo season'));

ROLLBACK;
