local commands = {}

local function formatNumber(value)
	return string.format("%.15g", value)
end

commands["lookup"] = {
	cmd = "lookup",
	helper = "lookup [item] <quantity>",
	fields = {"string","number"},
	func = function(message, args)
		local item = args[2]
		local quantity = util:parseNumber(args[3]) or 1

		if not item then
			message:replydel("Usage: !lookup [item name] <number quantity>")
			message:delete()
			return
		end

		local result = util.materials.calculate(item, quantity)
		if not result.ok then
			local errorMessage
			if result.error == "invalid_quantity" then
				errorMessage = "Quantity must be a positive whole number."
			elseif result.error == "unknown_item" then
				errorMessage = "Unknown item: "..tostring(result.item)
			elseif result.error == "cycle_detected" then
				errorMessage = "Recipe cycle detected: "..table.concat(result.cycle, " -> ")
			elseif result.error == "invalid_recipe" then
				errorMessage = "Invalid recipe for "..tostring(result.item)..": "..tostring(result.detail)
			else
				errorMessage = "Invalid item."
			end
			message:replydel(errorMessage)
			message:delete()
			return
		end

		local fields = {}
		for _, total in ipairs(result.totals) do
			table.insert(fields, util:buildEmbedField(total.name, formatNumber(total.quantity), true))
		end

		local steps = {}
		for _, step in ipairs(result.steps) do
			local text = ("%s x%s -- %s operation(s)"):format(step.item, formatNumber(step.quantity), formatNumber(step.operations))
			if step.facility then
				text = text.." at "..step.facility
			end
			table.insert(steps, text)
		end
		table.insert(fields, util:buildEmbedField("Production Steps", table.concat(steps, "\n"), false))

		local payload = util:buildEmbedPayload(true,
			"Materials Calculator",
			("Raw materials required for %s x %s"):format(formatNumber(quantity), item),
			discordia.Color.fromRGB(94, 180, 121).value,
			fields
		)
		message:replyq(payload)
		message:delete()
	end
}

return commands