-- Defines small global helpers used by the bot and its modules.
--[=[
@m Color
@t util
@p r number Red component (0-255)
@p g number Green component (0-255)
@p b number Blue component (0-255)
@r number Discordia color value
@d Creates a Discordia color value from RGB components.
]=]
function Color(r,g,b) return discordia.Color.fromRGB(r or 255, g or 255, b or 255).value end
--[=[
@m is...
@t util
@p var any Value to inspect
@r boolean Whether the value is a Discordia Object Type.
@d Useful for cases where a variable may or may not be a specific Discordia object type.
]=]
function ismessage(var) return getmetatable(var).__name == 'Message' end
function ismember(var) return getmetatable(var).__name == 'Member' end
function isuser(var) return getmetatable(var).__name == 'User' end
function istype(var, typeStr) return type(var) == typeStr end
function isfunction(var) return type(var) == 'function' end
--todo: add more is... functions for other Discordia object types

-- local function getiscore() return util:getModule() == _G.BOT_GLOBAL_MODULE end
function Log(index, ...) local message = ...; logger:log(index,"[M."..string.upper(util:getModule()).."]>> "..tostring(message),select(2,...))
	-- if getiscore() then
	-- 	print(debug.traceback("Current stack"))
	-- end
end

--[=[
@m printTable
@t util
@p t table Value to print
@p f file|nil Optional output file
@r nil
@d Recursively prints a table or writes it as Lua table syntax to a file.
]=]
--==| Taken from: [gist](https://gist.github.com/marcotrosi/163b9e890e012c6a460a) Owned by Marco Trosi, Last Updated May 25th, 2015.|==--
function printTable(t, f, depthLimit)
	local tab = "  "
	local writer
	local closeOutput = false
	local maxDepth = tonumber(depthLimit) or 32
	if maxDepth < 0 then maxDepth = 0 end

	if f == nil then
		writer = function(...) io.write(...) end
	elseif type(f) == "string" then
		local file, err = io.open(f, "w")
		if not file then error("printTable: cannot open output file: " .. tostring(err), 2) end
		f = file
		closeOutput = true
	end

	if f ~= nil then
		writer = function(...) f:write(...) end
		writer("return")
	end

	local function keyName(k)
		local keyType = type(k)
		if keyType == "string" then
			return "[" .. string.format("%q", k) .. "]"
		elseif keyType == "number" or keyType == "boolean" then
			return "[" .. tostring(k) .. "]"
		else
			return "[" .. string.format("%q", tostring(k)) .. "]"
		end
	end

	local function sortKeys(a, b)
		local rank = { table = 1, ["function"] = 2, thread = 3, userdata = 4, boolean = 5, number = 6, string = 7 }
		local ta, tb = type(a), type(b)
		if ta ~= tb then
			return (rank[ta] or 8) < (rank[tb] or 8)
		elseif ta == "number" then
			return a < b
		else
			return tostring(a) < tostring(b)
		end
	end

	local seen = {}
	local function printTableHelper(obj, cnt)
		cnt = cnt or 0
		if type(obj) == "table" then
			if seen[obj] then
				writer(string.format("%q", "<already printed table: " .. tostring(obj) .. ">"))
				return
			end
			if cnt > maxDepth then
				writer(string.format("%q", "<max depth reached: " .. tostring(obj) .. ">"))
				return
			end

			seen[obj] = true
			writer("\n", string.rep(tab, cnt), "{\n")
			cnt = cnt + 1

			local keys = {}
			for k in pairs(obj) do keys[#keys + 1] = k end
			table.sort(keys, sortKeys)

			for i, k in ipairs(keys) do
				writer(string.rep(tab, cnt), keyName(k), " = ")
				printTableHelper(obj[k], cnt)
				if i < #keys then writer(",\n") else writer("\n") end
			end
			writer(string.rep(tab, cnt - 1), "}")
		elseif type(obj) == "string" then
			writer(string.format("%q", obj))
		elseif type(obj) == "nil" then
			writer("nil")
		elseif type(obj) == "boolean" or type(obj) == "number" then
			writer(tostring(obj))
		else
			writer(string.format("%q", "<" .. type(obj) .. ": " .. tostring(obj) .. ">"))
		end
	end

	local ok, err = pcall(printTableHelper, t, 0)
	if closeOutput then f:close() end
	if not ok then error(err, 2) end
end
printtable = printTable; PrintTable = printTable -- I'm tired. Different case pointing back to this one function.
--==| Taken from [gist](https://gist.github.com/dpino/af37d70554d157bbee289f489945cce5) Owned by dpino, Last updated April 25th, 2016
function print_r(t, fd, depthLimit)
    fd = fd or io.stdout
    local function print(str)
       str = str or ""
       fd:write(str.."\n")
    end
    local print_r_cache={}
    local maxDepth = tonumber(depthLimit) or 32
    if maxDepth < 0 then maxDepth = 0 end

    local function sortKeys(a, b)
        local rank = { table = 1, ["function"] = 2, thread = 3, userdata = 4, boolean = 5, number = 6, string = 7 }
        local ta, tb = type(a), type(b)
        if ta ~= tb then
            return (rank[ta] or 8) < (rank[tb] or 8)
        elseif ta == "number" then
            return a < b
        else
            return tostring(a) < tostring(b)
        end
    end

    local function sub_print_r(t,indent,depth)
        depth = depth or 0
        if depth > maxDepth then
            print(indent.."*<max depth reached: "..tostring(t)..">")
            return
        end
        if type(t) == "table" and print_r_cache[t] then
            print(indent.."*"..tostring(t))
        else
            if type(t) == "table" then print_r_cache[t]=true end
            if (type(t)=="table") then
                local keys = {}
                for pos in pairs(t) do keys[#keys + 1] = pos end
                table.sort(keys, sortKeys)
                for _,pos in ipairs(keys) do
                    local val = t[pos]
                    local posText = tostring(pos)
                    if (type(val)=="table") then
                        print(indent.."["..posText.."] => "..tostring(val).." {")
                        sub_print_r(val,indent..string.rep(" ",string.len(posText)+8),depth + 1)
                        print(indent..string.rep(" ",string.len(posText)+6).."}")
                    elseif (type(val)=="string") then
                        print(indent.."["..posText..'] => "'..val..'"')
                    else
                        print(indent.."["..posText.."] => "..tostring(val))
                    end
                end
            else
                print(indent..tostring(t))
            end
        end
    end
    if (type(t)=="table") then
        print(tostring(t).." {")
        sub_print_r(t,"  ")
        print("}")
    else
        sub_print_r(t,"  ")
    end
    print()
end
--[[function savetxt(t, filename)
   local fd = io.open(filename, "wt")
   print_r(t, fd)
   fd:close()
end --]]