-- Gnomebrew: the # commands its headless bots send (README.md here). A command is a file of its own,
-- returning function(e), and a line in this table.
local commands = {
	botcome = require("gnomebrew-bots.botcome"),
	botsync = require("gnomebrew-bots.botsync"),
};

local M = {};

-- Any account may send these, so they work only where bots are turned on: Gnomebrew does that on its single
-- player server each time it starts it.
function M.enabled()
	return eq.get_data("gnomebrew-bots") == "1";
end

-- 1: ours, handled. 0: not ours, or bots are off: "not recognized", as without us.
function M.dispatch(e)
	local command = commands[e.command];
	if (command == nil or not M.enabled()) then
		return 0;
	end
	command(e);
	return 1;
end

return M;
