# gnomebrew-bots

What Gnomebrew's headless bots (`/bot` in the game) need from the server that a client can't do itself. It's
all Lua: no C++ was changed for it. `quests/global/global_player.lua` hands every `#` command the server
doesn't know to `commands.lua`, and calls `autoscribe.lua` and `autoskill.lua` as a character comes into
a zone (logging in too) or gains a level.

| Command | What it does |
|---|---|
| `#botcome <zone id> <x> <y> <z>` | Moves the character that sends it there |
| `#botsync <level> [name]` | Brings the character that sends it up to that level (never down, nor over the server's cap). With the name of someone in the same zone, it gets their keys and zone flags too |

`#botsync` gives no armor or weapons. A GM's keys and flags aren't copied, since the server counts a GM as having them all. A new key in
`keyring_data` has to be added to the list in `botsync.lua`.

`autoscribe.lua` puts every spell of the character's class up to its level in its book, the player's own
characters' too. A book has 256 pages, and a druid or an enchanter more spells than that by 65: the
lowest that aren't memorized make room for the higher ones.

`autoskill.lua` raises every skill of the class to the most its level allows, the player's own characters' too, from
level 1. It leaves out fishing, trade skills, alcohol tolerance and begging, and takes specializations to 50.

All of it works for any account, so it's off unless the data bucket `gnomebrew-bots` is `1`. Gnomebrew's
SINGLE PLAYER sets it each time it starts the server. For the native server, `native/bots.sh on` and `off`
set it, with no restart. On any other:

```sql
INSERT INTO data_buckets (`key`, value) VALUES ('gnomebrew-bots', '1');
```

To add a command, write `<name>.lua` here and add it to the table in `commands.lua`.
