local calculator = {}

local function normalize(value)
	if type(value) ~= "string" then return nil end
	value = value:gsub("^%s+", ""):gsub("%s+$", "")
	if value == "" then return nil end
	return value:lower()
end

local function isPositiveNumber(value)
	return type(value) == "number"
		and value > 0
		and value ~= math.huge
		and value == value
end

local function validQuantity(value)
	return isPositiveNumber(value) and value % 1 == 0
end

local function copyInputs(recipe)
	local inputs = {}
	local invalid

	local function addList(list)
		if list == nil or list == false then return end
		if type(list) ~= "table" then
			invalid = "inputs must be a table"
			return
		end

		for _, input in ipairs(list) do
			if type(input) ~= "table"
				or type(input.name) ~= "string"
				or normalize(input.name) == nil
				or not isPositiveNumber(input.amount) then
				invalid = "input name and amount must be valid"
				return
			end
			table.insert(inputs, {
				name = input.name,
				amount = input.amount
			})
		end
	end

	addList(recipe.iinputs)
	addList(recipe.finputs)

	if invalid then return nil, invalid end
	return inputs
end

local function validateRecipe(recipe)
	if type(recipe) ~= "table" then
		return nil, "recipe must be a table"
	end

	local inputs, inputError = copyInputs(recipe)
	if inputError then return nil, inputError end

	local outputCount = 0
	local function validateOutputs(outputs)
		if outputs == nil or outputs == false then return end
		if type(outputs) ~= "table" then
			return "outputs must be a table"
		end

		for _, output in ipairs(outputs) do
			outputCount = outputCount + 1
			if type(output) ~= "table"
				or type(output.name) ~= "string"
				or normalize(output.name) == nil
				or not isPositiveNumber(output.amount) then
				return "output name and amount must be valid"
			end
		end
	end

	local outputError = validateOutputs(recipe.ioutputs)
	if outputError then return nil, outputError end
	outputError = validateOutputs(recipe.foutputs)
	if outputError then return nil, outputError end

	if outputCount == 0 then
		return nil, "recipe has no outputs"
	end

	return inputs
end

local function buildAliases(aliasTable)
	local aliases = {}
	if type(aliasTable) ~= "table" then return aliases end

	for alias, item in pairs(aliasTable) do
		if type(alias) == "string" and type(item) == "string" then
			local normalizedAlias = normalize(alias)
			if normalizedAlias then aliases[normalizedAlias] = item end
		end
	end

	for _, entry in ipairs(aliasTable) do
		if type(entry) == "table" then
			local alias = entry.alias or entry.name
			local item = entry.item or entry.codename
			if type(alias) == "string" and type(item) == "string" then
				local normalizedAlias = normalize(alias)
				if normalizedAlias then aliases[normalizedAlias] = item end
			end
		end
	end

	return aliases
end

local function buildIndex(recipeBook)
	local items = {}

	local function addCandidate(itemName, outputAmount, facility, recipe)
		local itemKey = normalize(itemName)
		if itemKey == nil or not isPositiveNumber(outputAmount) then return end

		local item = items[itemKey]
		if item == nil then
			item = {name = itemName, candidates = {}}
			items[itemKey] = item
		end

		table.insert(item.candidates, {
			outputAmount = outputAmount,
			facility = facility,
			recipe = recipe
		})
	end

	if type(recipeBook) == "table" then
		for _, facility in pairs(recipeBook) do
			if type(facility) == "table" and type(facility.recipes) == "table" then
				for _, recipe in ipairs(facility.recipes) do
					if type(recipe) == "table" then
						local lists = {recipe.ioutputs, recipe.foutputs}
						for _, outputs in ipairs(lists) do
							if type(outputs) == "table" then
								for _, output in ipairs(outputs) do
									if type(output) == "table" then
										addCandidate(output.name, output.amount, facility, recipe)
									end
								end
							end
						end
					end
				end
			end
		end
	end

	for _, item in pairs(items) do
		table.sort(item.candidates, function(left, right)
			local leftInputs, leftError = validateRecipe(left.recipe)
			local rightInputs, rightError = validateRecipe(right.recipe)
			if leftError ~= nil and rightError == nil then return false end
			if leftError == nil and rightError ~= nil then return true end
			if leftError ~= nil and rightError ~= nil then
				local leftFacility = left.facility.codename or ""
				local rightFacility = right.facility.codename or ""
				return leftFacility < rightFacility
			end

			local leftInputAmount, rightInputAmount = 0, 0
			for _, input in ipairs(leftInputs) do
				leftInputAmount = leftInputAmount + input.amount
			end
			for _, input in ipairs(rightInputs) do
				rightInputAmount = rightInputAmount + input.amount
			end

			local leftRatio = leftInputAmount / left.outputAmount
			local rightRatio = rightInputAmount / right.outputAmount
			if leftRatio ~= rightRatio then return leftRatio < rightRatio end
			if left.outputAmount ~= right.outputAmount then
				return left.outputAmount > right.outputAmount
			end

			local leftFacility = left.facility.codename or ""
			local rightFacility = right.facility.codename or ""
			if leftFacility ~= rightFacility then return leftFacility < rightFacility end
			return (left.recipe.name or "") < (right.recipe.name or "")
		end)
	end

	return items
end

local function cycleFrom(stack, positions, item)
	local cycle = {}
	local start = positions[item]
	for index = start, #stack do
		table.insert(cycle, stack[index])
	end
	table.insert(cycle, item)
	return cycle
end

function calculator.new(recipeBook, aliasTable)
	local aliases = buildAliases(aliasTable)

	local function resolveKey(itemKey)
		local aliased = aliases[itemKey]
		if aliased then return normalize(aliased) end
		return itemKey
	end

	local function resolveItem(itemName, items)
		local itemKey = normalize(itemName)
		if itemKey == nil then return nil end

		itemKey = resolveKey(itemKey)

		local item = items[itemKey]
		if item then return itemKey, item end
		return nil
	end

	local function calculate(itemName, quantity)
		if not validQuantity(quantity) then
			return {ok = false, error = "invalid_quantity"}
		end

		local items = buildIndex(recipeBook)
		local targetKey, target = resolveItem(itemName, items)
		if target == nil then
			return {
				ok = false,
				error = "unknown_item",
				item = itemName
			}
		end

		local plan = {}
		local stack = {}
		local positions = {}

		local function buildPlan(itemKey)
			if plan[itemKey] ~= nil then
				return {
					ok = true,
					candidate = plan[itemKey]
				}
			end

			if positions[itemKey] then
				return {
					ok = false,
					error = "cycle_detected",
					cycle = cycleFrom(stack, positions, itemKey)
				}
			end

			local item = items[itemKey]
			if item == nil then
				plan[itemKey] = false
				return {ok = true, candidate = false}
			end

			positions[itemKey] = #stack + 1
			table.insert(stack, itemKey)

			local invalidDetail
			local cycleResult
			for _, candidate in ipairs(item.candidates) do
				local inputs, inputError = validateRecipe(candidate.recipe)
				if inputError then
					invalidDetail = inputError
				else
					local valid = true
					for _, input in ipairs(inputs) do
						local inputKey = normalize(input.name)
						if inputKey then
							inputKey = resolveKey(inputKey)
							local inputResult = buildPlan(inputKey)
							if not inputResult.ok then
								valid = false
								if inputResult.error == "cycle_detected" then
									cycleResult = inputResult
								elseif inputResult.error == "invalid_recipe" then
									invalidDetail = inputResult.detail
								end
								break
							end
						end
					end

					if valid then
						candidate.inputs = inputs
						plan[itemKey] = candidate
						table.remove(stack)
						positions[itemKey] = nil
						return {ok = true, candidate = candidate}
					end
				end
			end

			table.remove(stack)
			positions[itemKey] = nil

			if cycleResult then
				return cycleResult
			end
			return {
				ok = false,
				error = "invalid_recipe",
				item = item.name,
				detail = invalidDetail or "no valid recipe"
			}
		end

		local targetPlan = buildPlan(targetKey)
		if not targetPlan.ok then
			return {
				ok = false,
				error = targetPlan.error,
				item = targetPlan.item,
				detail = targetPlan.detail,
				cycle = targetPlan.cycle
			}
		end

		local demands = {[targetKey] = quantity}
		local processed = {}
		local queued = {[targetKey] = true}
		local queue = {targetKey}
		local rawTotals = {}
		local rawOrder = {}
		local itemNames = {}
		local steps = {}
		local stepOrder = {}

		local function enqueue(itemKey, amount, itemName)
			if amount <= 0 then return end
			itemNames[itemKey] = itemName or itemNames[itemKey] or itemKey
			demands[itemKey] = (demands[itemKey] or 0) + amount
			if not queued[itemKey] then
				queued[itemKey] = true
				table.insert(queue, itemKey)
			end
		end

		while #queue > 0 do
			local itemKey = table.remove(queue, 1)
			queued[itemKey] = false
			local demand = demands[itemKey]
			local oldDemand = processed[itemKey] or 0
			if demand > oldDemand then
				local candidate = plan[itemKey]
				if candidate == false then
					if rawTotals[itemKey] == nil then
						rawTotals[itemKey] = 0
						table.insert(rawOrder, itemKey)
					end
					rawTotals[itemKey] = rawTotals[itemKey] + demand - oldDemand
				else
					if steps[itemKey] == nil then
						steps[itemKey] = {
							item = candidate.itemName or items[itemKey].name,
							quantity = 0,
							operations = 0,
							facility = candidate.facility.name or candidate.facility.codename,
							facilityCodename = candidate.facility.codename,
							recipe = candidate.recipe.name
						}
						table.insert(stepOrder, itemKey)
					end

					local oldOperations = math.ceil(oldDemand / candidate.outputAmount)
					local newOperations = math.ceil(demand / candidate.outputAmount)
					for _, input in ipairs(candidate.inputs) do
						local inputKey = normalize(input.name)
						if inputKey then
							inputKey = resolveKey(inputKey)
							enqueue(inputKey,
								(newOperations - oldOperations) * input.amount,
								input.name)
						end
					end

					steps[itemKey].quantity = demand
					steps[itemKey].operations = newOperations
				end
				processed[itemKey] = demand
			end
		end

		local totals = {}
		for _, itemKey in ipairs(rawOrder) do
			table.insert(totals, {
				name = items[itemKey] and items[itemKey].name or itemNames[itemKey],
				quantity = rawTotals[itemKey]
			})
		end

		local productionSteps = {}
		for _, itemKey in ipairs(stepOrder) do
			table.insert(productionSteps, steps[itemKey])
		end

		return {
			ok = true,
			totals = totals,
			steps = productionSteps
		}
	end

	return {
		calculate = calculate
	}
end

return calculator
