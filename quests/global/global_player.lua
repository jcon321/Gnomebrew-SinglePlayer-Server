-- Gnomebrew: what its headless bots need, and only where they're turned on (lua_modules/gnomebrew-bots/).
local bots = require("gnomebrew-bots.commands");
local autoscribe = require("gnomebrew-bots.autoscribe");
local autoskill = require("gnomebrew-bots.autoskill");

-- A # command the server itself doesn't know.
function event_command(e)
	return bots.dispatch(e);
end

-- Logging in too: event_connect never comes, as nothing in this server sets firstlogon back to 1.
function event_enter_zone(e)
	if (bots.enabled()) then
		autoscribe(e.self);
		autoskill(e.self);
	end
end

function event_level_up(e)
	if (bots.enabled()) then
		autoscribe(e.self);
		autoskill(e.self);
	end
end
