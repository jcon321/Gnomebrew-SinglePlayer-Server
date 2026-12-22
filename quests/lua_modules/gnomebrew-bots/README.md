# gnomebrew-bots

What Gnomebrew's headless bots (`/bot` in the game) need from the server that a client can't do itself. It's
all Lua: no C++ was changed for it. `quests/global/global_player.lua` hands every `#` command the server
doesn't know to `commands.lua`.

| Command | What it does |
|---|---|
| `#botcome <zone id> <x> <y> <z>` | Moves the character that sends it there |

They work for any account, so they're off unless the data bucket `gnomebrew-bots` is `1`. Gnomebrew's
SINGLE PLAYER sets it each time it starts the server. On any other server, to turn them on:

```sql
INSERT INTO data_buckets (`key`, value) VALUES ('gnomebrew-bots', '1');
```

To add one, write `<name>.lua` here and add it to the table in `commands.lua`.
