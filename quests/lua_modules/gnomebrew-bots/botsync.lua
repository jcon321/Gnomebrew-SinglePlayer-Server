-- #botsync <level> [name]: brings whoever sends it up to that level, and gives it the keys and zone flags of the
-- character called that, when they're in this zone. The spells and skills come by themselves (autoscribe.lua,
-- autoskill.lua). No armor or weapons. Its answer starts with "botsync:", which Gnomebrew looks for.
local MAX_LEVEL = 65; -- the server's cap is lower on some rulesets
local MAX_ZONE = 999;

-- keyring_data's items: there's no call that lists a character's keys.
local KEYS = {
	8010, 9294, 9425, 19710, 19711, 19719, 20033, 20034, 20035, 20036, 20037, 20038, 20039, 20600, 20883,
	20884, 22198, 22954, 27265, 28602, 28877, 28878, 29213, 29214, 29215,
};

-- A GM is let in everywhere, so the server says they have every key and flag. Those aren't copied.
local function copy_access(client, from)
	local copied = 0;
	if (from:GetGM() or client:GetGM()) then
		return copied;
	end
	for _, key in ipairs(KEYS) do
		if (from:KeyRingCheck(key) and not client:KeyRingCheck(key)) then
			client:KeyRingAdd(key);
			copied = copied + 1;
		end
	end
	for zone = 1, MAX_ZONE do
		if (from:HasZoneFlag(zone) and not client:HasZoneFlag(zone)) then
			client:SetZoneFlag(zone);
			copied = copied + 1;
		end
	end
	return copied;
end

return function(e)
	local client, level, name = e.self, tonumber(e.args[1]), e.args[2];
	if (level == nil or level < 1 or level ~= math.floor(level)) then
		client:Message(13, "Usage: #botsync <level> [name]");
		return;
	end
	level = math.min(level, tonumber(eq.get_rule("Character:MaxLevel")) or MAX_LEVEL, MAX_LEVEL);

	-- Never down, and not to the level it has: SetLevel starts the level's experience over.
	if (client:GetLevel() < level) then
		client:SetLevel(level, true);
	end
	local copied = 0;
	if (name ~= nil and name ~= "" and name ~= client:GetName()) then
		local from = eq.get_entity_list():GetClientByName(name);
		if (from ~= nil and from.valid) then
			copied = copy_access(client, from);
		end
	end
	client:Message(15, string.format("botsync: level %d, %d keys and flags copied",
		client:GetLevel(), copied));
end
