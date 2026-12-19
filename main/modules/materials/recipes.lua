local source = debug.getinfo(1, "S").source
local current_file = source:sub(1, 1) == "@" and source:sub(2) or source
current_file = current_file:gsub("\\", "/"):gsub("/recipes%.lua$", "")
local path = current_file.."/recipes/facilities"
local recipeTable = {}
local facilities, recipeCount = 0,0
local moduleName = util:GetCurrentModule()

local function localizedText(value)
	if type(value) == "table" then
		return value.SourceString or value.LocalizedString
	end
	return type(value) == "string" and value or nil
end

local function parseItems(items)
	local parsed = {}
	if type(items) ~= "table" then return parsed end

	for _, item in ipairs(items) do
		if type(item) == "table"
			and type(item.CodeName) == "string"
			and type(item.Quantity) == "number" then
			table.insert(parsed, {
				name	= item.CodeName,
				amount	= item.Quantity,
				limit	= item.Limit
			})
		end
	end

	return parsed
end

local function parsefacilities(jsondatum)
	if jsondatum then
		for _, unrealcomponent in pairs(jsondatum) do
			if unrealcomponent.Properties and unrealcomponent.Properties.ConversionEntries then
				local p = unrealcomponent.Properties
				if type(p.CodeName) == "string" then
					facilities = facilities + 1
					local datum = {
						name		= localizedText(p.DisplayName) or p.CodeName,
						description	= localizedText(p.Description) or "No description available.",
						codename	= p.CodeName,
						health		= p.Health, -- Why not
						maxhealth	= p.MaxHealth,
						recipes = {}
					}
					local i = 0
					for _, ConversionEntry in pairs(unrealcomponent.Properties.ConversionEntries) do
						local iinputs	= parseItems(ConversionEntry.ItemInput)
						local finputs	= parseItems(ConversionEntry.LiquidInput)
						local ioutputs	= parseItems(ConversionEntry.ItemOutput)
						local foutputs	= parseItems(ConversionEntry.LiquidOutput)
						if #iinputs == 0 and #finputs == 0 and #ioutputs == 0 and #foutputs == 0 then
							Log(2, "Facility "..p.CodeName.." has a recipe with no inputs or outputs, skipping.")
						else
							recipeCount = recipeCount + 1
							i = i + 1
							datum.recipes[i] = {
								name		= p.CodeName.."Recipe["..i.."]",
								iinputs		= #iinputs > 0 and iinputs or nil,
								finputs		= #finputs > 0 and finputs or nil,
								ioutputs	= #ioutputs > 0 and ioutputs or nil,
								foutputs	= #foutputs > 0 and foutputs or nil,
								time		= ConversionEntry.Duration		or -1,
								power		= ConversionEntry.PowerDelta	or -1
							}
						end
					end
					recipeTable[p.CodeName] = datum
				end
			end
		end
	end
end
local function openjsons(root, oncomplete)
	local jsons,pending,completed = {},0,false
	local function finish()
		if pending == 0 and not completed then
			completed = true
			util:CallAsModule(moduleName, oncomplete, jsons)
		end
	end
	local function visit(directory)
		pending = pending + 1
		fs.readdir(directory, function(err, entries)
			util:CallAsModule(moduleName, function() --==| readdir breaks the module loop as it gets called sometime later in its own fs loop. Need this to function properly..
				if err then
					Log(1, err)
					pending = pending - 1
					finish()
					return
				end
				for _, entry in ipairs(entries) do
					local fullpath = directory.."/"..entry
					local jsondatum, openerr = util:OpenJSON(fullpath)

					if jsondatum then
						jsons[fullpath] = jsondatum
					elseif openerr == 3 then
						visit(fullpath)
					end
				end
				pending = pending - 1
				finish()
			end)
		end)
	end
	visit(root)
end
local function startrecipeparser(callback)
	openjsons(path, function(jsons)
		local count = 0
		for _, jsondatum in pairs(jsons) do
			count = count + 1
			parsefacilities(jsondatum)
		end
		Log(4, "Ate "..count.." JSON files. Which loaded "..facilities.." unique facilities with "..recipeCount.." total recipes!")
		if callback then callback() end
	end)
end

--[[
Recipe Table output example:
{
	[facility_codename] = {
		name = "Facility Name",
		description = "Facility Description",
		codename = "facility_codename",
		health = 1000,
		maxhealth = 1000,
		recipes = {
			[1] = {
				name = "facility_codenameRecipe[1]",
				iinputs = { --==| Item Inputs |==--
					--==| Amount is self explanatory, limit is the maximum amount of this item that can be put into the facility
					--==| per that recipe for a private queue, elsewise public queue take from public stockpile which is not listed here(0 = no limit)
					{name = "item_codename", amount = 10, limit = 0}, 
					{name = "item_codename2", amount = 5, limit = 0}
				},
				finputs = { --==| Fluid Inputs |==--
					{name = "fluid_codename", amount = 10, limit = 0},
					{name = "fluid_codename2", amount = 5, limit = 0}
				},
				ioutputs = { --==| Item Outputs |==--
					{name = "item_codename", amount = 10, limit = 0},
					{name = "item_codename2", amount = 5, limit = 0}
				},
				foutputs = { --==| Fluid Outputs |==--
					{name = "fluid_codename", amount = 10, limit = 0},
					{name = "fluid_codename2", amount = 5, limit = 0}
				},
				time   = 60, -- how much time, in seconds, one cycle of this recipe takes to complete.
				power  = -50 -- positive for power gain(generators), negative for power loss(consumers) usually not important
			}, [2] = {...}
		}
	},
	[...] = {...}
}
--]]
local a = os.clock(); startrecipeparser(function() local b = os.clock(); Log(4, "Recipe parsing took "..(b-a).." seconds.") end)

return recipeTable