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
@m istype
@t util
@p var any Value to inspect
@p typeStr string Expected Lua type
@r boolean Whether the value has the requested type
@d Checks whether a value has a specific Lua type.
]=]
function istype(var, typeStr) return type(var) == typeStr end
--[=[
@m isfunction
@t util
@p var any Value to inspect
@r boolean Whether the value is a function
@d Checks whether a value is a function.
]=]
function isfunction(var) return type(var) == 'function' end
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
--todo: add more is... functions for other Discordia object types

-- local function getiscore() return util:GetCurrentModule() == _G.BOT_GLOBAL_MODULE end
function Log(index, ...) local message = ...; logger:log(index,"[M."..string.upper(util:GetCurrentModule()).."]>> "..tostring(message),select(2,...))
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
function printTable(t, f)
	local tab = "  "
	local function printTableHelper(obj, cnt)
		local cnt = cnt or 0
		if type(obj) == "table" then
			io.write("\n", string.rep(tab, cnt), "{\n")
			cnt = cnt + 1
			for k,v in pairs(obj) do
				if type(k) == "string" then
					io.write(string.rep(tab,cnt), '["'..k..'"]', ' = ')
				end
				if type(k) == "number" then
					io.write(string.rep(tab,cnt), "["..k.."]", " = ")
				end
				printTableHelper(v, cnt)
				io.write(",\n")
			end
			cnt = cnt-1
			io.write(string.rep(tab, cnt), "}")
		elseif type(obj) == "string" then
			io.write(string.format("%q", obj))
		else
			io.write(tostring(obj))
		end 
	end

	if f == nil then
		printTableHelper(t)
	else
		io.output(f)
		io.write("return")
		printTableHelper(t)
		io.output(io.stdout)
	end
end
printtable = printTable; PrintTable = printTable -- I'm tired
--==| Taken from [gist](https://gist.github.com/dpino/af37d70554d157bbee289f489945cce5) Owned by dpino, Last updated April 25th, 2016
function print_r(t, fd)
    fd = fd or io.stdout
    local function print(str)
       str = str or ""
       fd:write(str.."\n")
    end
    local print_r_cache={}
    local function sub_print_r(t,indent)
        if (print_r_cache[tostring(t)]) then
            print(indent.."*"..tostring(t))
        else
            print_r_cache[tostring(t)]=true
            if (type(t)=="table") then
                for pos,val in pairs(t) do
                    if (type(val)=="table") then
                        print(indent.."["..pos.."] => "..tostring(t).." {")
                        sub_print_r(val,indent..string.rep(" ",string.len(pos)+8))
                        print(indent..string.rep(" ",string.len(pos)+6).."}")
                    elseif (type(val)=="string") then
                        print(indent.."["..pos..'] => "'..val..'"')
                    else
                        print(indent.."["..pos.."] => "..tostring(val))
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