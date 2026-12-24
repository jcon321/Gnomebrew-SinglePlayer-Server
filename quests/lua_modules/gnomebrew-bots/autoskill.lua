-- Every skill of a character's class at the most its level allows, as it comes into a zone (logging in too, so
-- from level 1) and as it gains a level. The player's own characters too, since any of them can be a bot.
local LAST_SKILL = 73;
local HIGHEST_VALUE = 252; -- over it means never trained

-- Not raised: fishing, the trade skills, alcohol tolerance and begging. They're a player's own work, not
-- something a party needs. Sense traps (62) is among them by number only.
local function is_trade(skill)
	return skill >= 55 and skill <= 69 and skill ~= 62;
end

-- Specializing is to 50 in every school, the most before one is chosen by casting.
local function is_specialization(skill)
	return skill >= 43 and skill <= 47;
end

-- Silently, or each skill has a line of its own in the chat. A server from before it could be asked for
-- that says no such function: then they have their lines.
local function set_skill(client, skill, value)
	if (not pcall(function() client:SetSkill(skill, value, true); end)) then
		client:SetSkill(skill, value);
	end
end

return function(client)
	local raised = 0;
	for skill = 0, LAST_SKILL do
		if (not is_trade(skill)) then
			local cap, value = client:MaxSkill(skill), client:GetRawSkill(skill);
			if (is_specialization(skill)) then
				cap = math.min(cap, 50);
			end
			if (value > HIGHEST_VALUE) then
				value = 0;
			end
			if (value < cap) then
				set_skill(client, skill, cap);
				raised = raised + 1;
			end
		end
	end
	if (raised > 0) then
		client:Message(15, (raised == 1 and "One of your skills has" or raised .. " of your skills have") ..
			" risen to the most for your level.");
	end
end
