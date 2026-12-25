local u = {}
-- function u:createdynamicWatch(sGuildId,sId,fcallback,bDontDeferr) -- more unique name, using the sGuildId into the id, and being more dynamic. Incase you need to create something specific -- as interactions are bot wide. No seperation between guilds unless specifically made to. 
-- end
--[[
	enums.buttonStyle = {
		primary		= 1,
		secondary	= 2,
		success		= 3,
		danger		= 4,
		link		= 5
	  }
	  
	  enums.componentType = {
		actionRow	= 1,
		button		= 2,
		selectMenu	= 3,
		textInput	= 4,
	  }
--]]
-- function u:combineComponents(...)

-- end
u.interactionComponents = {}
function u:createButtonInteraction(sId,sLabel,sStyle,fCallback,bDontDeferr,bForce)
	if not sId or not sLabel or not sStyle or not isfunction(fCallback) then return end
	local button = discordia.Button {
		id		= sId,
		label	= sLabel,
		style	= sStyle
	}
	self.interactionComponents[sId] = button
	util:createInteractionWatch(sId,fCallback,button,bDontDeferr,bForce)
	return button
end
u.interactionWatch = {}
function u:updateInteractionComponent(interact, component)
	if not interact.message or not interact.message.components or not component or not component.raw then return false end
	local components,updated = copyTable(interact.message.components), false
	for _, row in ipairs(components) do
		if type(row.components) == "table" then
			for index, existing in ipairs(row.components) do
				local registered = existing.custom_id and self.interactionComponents[existing.custom_id]
				if registered then
					row.components[index] = registered:raw()
					updated = true
				end
			end
		end
	end
	if not updated then return false end
	return interact:update{components=components}
end

function u:createInteractionWatch(sId,fCallback,cButton,bDontDeferr,bForce)
	if not isfunction(fCallback) or not sId then return end
	if bDontDeferr == nil then bDontDeferr = false end
	local sId = tostring(sId)
	if self.interactionWatch[sId] and not bForce then
		Log(2, "Trying to add two of the same id("..sId.."). -- append bForce[5] true to overwrite!")
		return
	else
		self.interactionWatch[sId] = {
			func		= fCallback,
			module		= util:getModule(),
			component	= cButton,
			bDontDeferr	= bDontDeferr
		}
		return
	end
end
client:on("interactionCreate", function(intr)
	if not _G.BOT_READY then
		inter:reply("Hey now!\nBot isn't set up! You probably caught me while waking up from a reboot, probably to test new code. Do what you did in _juust_ a second longer..\n-# - Apologies!")
	else
		if intr.data.component_type == discordia.enums.componentType.button then
			for id, datum in pairs(util.interactionWatch) do
				if intr.data.custom_id == id then
					if not datum.bDontDeferr then intr:replyDeferred(true) end
					util:callModule(datum.module, function()
						local ok, err = pcall(datum.func,intr,datum.component)
						local interact = intr
						util:addToQueue(interact.member.guild.id, nil, function()
							util:updateInteractionComponent(interact,datum.component)
						end)
						if not ok then errorHandle(nil,nil,ok,err) end
					end)
					break
				end
			end
		end
	end
end)

return u