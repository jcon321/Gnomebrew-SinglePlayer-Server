-- #botcome <zone id> <x> <y> <z>: moves whoever sends it there. A bot sends it for itself, to where its
-- player is. The zone's own rules (level, status, flags) still hold.
return function(e)
	local zone, x, y, z = tonumber(e.args[1]), tonumber(e.args[2]), tonumber(e.args[3]), tonumber(e.args[4]);
	if (zone == nil or zone < 1 or x == nil or y == nil or z == nil) then
		e.self:Message(13, "Usage: #botcome <zone id> <x> <y> <z>");
		return;
	end
	e.self:MovePC(zone, x, y, z, 0);
end
