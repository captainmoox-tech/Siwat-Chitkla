local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

function Format.Number(n)
	n = math.floor(n or 0)
	if n < 1000 then
		return tostring(n)
	end
	local i = 1
	local v = n
	while v >= 1000 and i < #SUFFIXES do
		v = v / 1000
		i += 1
	end
	if v < 10 then
		return string.format("%.2f%s", v, SUFFIXES[i])
	elseif v < 100 then
		return string.format("%.1f%s", v, SUFFIXES[i])
	end
	return string.format("%.0f%s", v, SUFFIXES[i])
end

function Format.Cash(n)
	return "$" .. Format.Number(n)
end

function Format.Time(seconds)
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 60 then
		return string.format("%d:%02d", seconds // 60, seconds % 60)
	end
	return tostring(seconds) .. "s"
end

return Format
