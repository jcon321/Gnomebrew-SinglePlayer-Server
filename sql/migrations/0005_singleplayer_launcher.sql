-- The launcher Gnomebrew's single player server runs (eqlaunch singleplayer): three dynamic zones,
-- enough for the zone you're in and the next one, without the boats launcher's 12 always-up zones.
-- The native and Docker servers keep using dynzone1 and boats.
INSERT IGNORE INTO `launcher` (`name`, `dynamics`) VALUES ('singleplayer', 3);
