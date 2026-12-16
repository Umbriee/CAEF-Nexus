local m = {}
m.module = {
	name = "Materials Calculator",
	desc = "Calculates raw Foxhole materials for recipes.",
	version = "1.0"
}

local current_file = string.gsub(debug.getinfo(1, "S").source, "/shared.lua", "")
local recipeBook = require(current_file.."/recipes")
local calculator = require(current_file.."/calculator")

m.util = {materials = calculator.new(recipeBook)}
m.commands = require(current_file.."/commands")

return m
