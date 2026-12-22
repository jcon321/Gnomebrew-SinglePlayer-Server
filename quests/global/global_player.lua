-- Gnomebrew: the # commands the server itself doesn't know. The bots' are in lua_modules/gnomebrew-bots/.
local bots = require("gnomebrew-bots.commands");

function event_command(e)
	return bots.dispatch(e);
end
