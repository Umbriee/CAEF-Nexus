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
function u:createButtonInteraction(sId,sLabel,sStyle,fCallback,bDontDeferr,bForce)
	if not sId or not sLabel or not sStyle or not isfunction(fCallback) then return end
	local button = discordia.Button {
		id		= sId,
		label	= sLabel,
		style	= sStyle
	}
	util:createInteractionWatch(sId,fCallback,button,bDontDeferr,bForce)
	return button
end
u.interactionWatch = {}
function u:createInteractionWatch(sId,fCallback,cButton,bDontDeferr,bForce)
	if not isfunction(fCallback) or not sId then return end
	if bDontDeferr == nil then bDontDeferr = false end
	local sId = tostring(sId)
	if self.interactionWatch[sId] and not bForce then
		log(2, "Trying to add two of the same id("..sId.."). -- append bForce[4] true to overwrite!")
		return
	else
		self.interactionWatch[sId] = {
			func = fCallback,
			module = util:getModule(),
			component = cButton,
			bDontDeferr = bDontDeferr
		}
		return
	end
end
client:on("interactionCreate", function(intr)
	if intr.data.component_type == discordia.enums.componentType.button then
		for id, datum in pairs(util.interactionWatch) do
			if intr.data.custom_id == id then
				if not datum.bDontDeferr then intr:replyDeferred(true) end
				util:callModule(datum.module, function()
					local ok, err = pcall(datum.func,intr,datum.component)
					local interact = intr
					util:addToQueue(interact.member.guild.id, nil, function()
						interact:update(datum.component)
					end)
					if not ok then errorHandle(nil,nil,ok,err) end
				end)
				break
			end
		end
	end
end)

return u