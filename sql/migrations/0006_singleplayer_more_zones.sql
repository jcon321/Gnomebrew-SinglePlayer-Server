-- Three zones weren't enough: one stays loaded for an hour after everyone's left it (zone.shutdowndelay),
-- so the fourth zone within the hour was refused ("All zone servers are taken"), and bots can each be in
-- another. An idle zone process takes about 35 MB. Not if somebody has set their own number.
UPDATE `launcher` SET `dynamics` = 30 WHERE `name` = 'singleplayer' AND `dynamics` = 3;
