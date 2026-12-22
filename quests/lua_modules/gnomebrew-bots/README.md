# gnomebrew-bots

What Gnomebrew's headless bots (`/bot` in the game) need from the server that a client can't do itself. It's
all Lua: no C++ was changed for it. `quests/global/global_player.lua` hands every `#` command the server
doesn't know to `commands.lua`, and calls `autoscribe.lua` as a character comes into a zone (logging in
too) or gains a level.

| Command | What it does |
|---|---|
| `#botcome <zone id> <x> <y> <z>` | Moves the character that sends it there |

`autoscribe.lua` puts every spell of the character's class up to its level in its book, the player's own
characters' too. A book has 256 pages, and a druid or an enchanter more spells than that by 65: the
lowest that aren't memorized make room for the higher ones.

All of it works for any account, so it's off unless the data bucket `gnomebrew-bots` is `1`. Gnomebrew's
SINGLE PLAYER sets it each time it starts the server. On any other server, to turn it on:

```sql
INSERT INTO data_buckets (`key`, value) VALUES ('gnomebrew-bots', '1');
```

To add a command, write `<name>.lua` here and add it to the table in `commands.lua`.
