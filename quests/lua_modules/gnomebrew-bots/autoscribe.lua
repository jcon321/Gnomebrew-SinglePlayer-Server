-- Every spell of its class up to its level straight into a character's book, as it comes into a zone (logging in
-- too) and as it gains a level: no scrolls, no scribing. The player's own characters too, since any of them can be a bot.
local function by_level(client, ids)
	local class_index = client:GetClass() - 1;
	local spells = {};
	for _, id in pairs(ids) do
		table.insert(spells, { id = id, level = Spell(id):Classes(class_index) });
	end
	table.sort(spells, function(a, b)
		if (a.level ~= b.level) then
			return a.level < b.level;
		end
		return a.id < b.id;
	end);
	return spells;
end

return function(client)
	local missing = by_level(client, client:GetScribeableSpells(1, client:GetLevel()));
	if (#missing == 0) then
		return;
	end
	local pages, page = {}, client:GetNextAvailableSpellBookSlot();
	while (page ~= -1 and #pages < #missing) do
		table.insert(pages, page);
		page = client:GetNextAvailableSpellBookSlot(page + 1);
	end

	-- A book has 256 pages, and a druid or an enchanter more spells than that by 65. The lowest go without:
	-- the ones not in yet, and then the ones that are, unless they're memorized, for a higher one.
	local short = #missing - #pages;
	if (short > 0) then
		local memorized = {};
		for _, id in pairs(client:GetMemmedSpells()) do
			memorized[id] = true;
		end
		local next_missing = #missing - #pages;
		local freed = {};
		for _, old in ipairs(by_level(client, client:GetScribedSpells())) do
			local new = missing[next_missing - #freed];
			if (new == nil or old.level >= new.level) then
				break;
			end
			if (not memorized[old.id]) then
				table.insert(freed, client:FindSpellBookSlotBySpellID(old.id));
			end
		end
		for _, slot in ipairs(freed) do
			table.insert(pages, slot);
		end
	end

	-- In the order a player would have learned them.
	table.sort(pages);
	local skip = #missing - #pages;
	for i, slot in ipairs(pages) do
		client:ScribeSpell(missing[skip + i].id, slot);
	end
	if (#pages > 0) then
		client:Message(15, "You have learned " .. (#pages == 1 and "a new spell" or #pages .. " new spells") .. "!");
	end
end
