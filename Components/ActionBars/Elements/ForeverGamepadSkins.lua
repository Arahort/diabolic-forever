local Addon, ns = ...
if not ns.IsForever then return end
local Skins = ns:NewModule("ForeverGamepadSkins", "LibMoreEvents-1.0")
ns.ForeverGamepadSkins = Skins
local IsSecret = issecretvalue or function() return false end
local records = {}
local hosts = {}
local pendingButtons = {}
local root = "Interface\\AddOns\\" .. Addon .. "\\Assets\\gamepad\\"
local blank = root .. "blank.png"
local fields = { "NormalTexture", "PushedTexture", "HighlightTexture", "CheckedTexture", "Border", "SpellHighlightTexture" }
local focusFields = { "CircleShadowFocus", "SquareShadowFocus", "CircleGlowFocus", "SquareGlowFocus" }
local nativeAtlases = {
	Circle = {
		NormalTexture = "gamepad-actionbar-circleslot-border-normal",
		PushedTexture = "gamepad-actionbar-circleslot-border-pressed",
		HighlightTexture = "gamepad-actionbar-circleslot-border-hover",
		CheckedTexture = "gamepad-actionbar-circleslot-border-selected",
		Border = "gamepad-actionbar-circleslot-iconframe-border",
		SpellHighlightTexture = "gamepad-actionbar-circleslot-border-hover"
	},
	Square = {
		NormalTexture = "gamepad-actionbar-squareslot-border-normal",
		PushedTexture = "gamepad-actionbar-squareslot-border-pressed",
		HighlightTexture = "gamepad-actionbar-squareslot-border-hover",
		CheckedTexture = "gamepad-actionbar-squareslot-border-selected",
		Border = "UI-HUD-ActionBar-IconFrame-Border",
		SpellHighlightTexture = "gamepad-actionbar-squareslot-border-hover"
	}
}
local materials = {}
for _, style in ipairs({ "chains", "bones" }) do
	materials[style] = {}
	for _, shape in ipairs({ "Circle", "Square" }) do
		local base = root .. style .. "\\" .. string.lower(shape) .. "-"
		materials[style][shape] = {
			normal = base .. "normal.png",
			focus = base .. "focus.png",
			pressed = base .. "pressed.png",
			checked = base .. "checked.png"
		}
	end
end
local function SetMaterial(texture, path)
	texture:SetTexture(path)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetBlendMode("BLEND")
end
Skins.ApplyButton = function(self, record)
	local material = materials[self.style] and materials[self.style][record.shape]
	if not material then return end
	local button = record.button
	SetMaterial(button.NormalTexture, record.focused and material.focus or material.normal)
	SetMaterial(button.PushedTexture, material.pressed)
	SetMaterial(button.HighlightTexture, material.focus)
	SetMaterial(button.CheckedTexture, material.checked)
	SetMaterial(button.Border, material.normal)
	SetMaterial(button.SpellHighlightTexture, material.focus)
	for _, field in ipairs(focusFields) do
		if button[field] then button[field]:SetTexture(blank) end
	end
	record.applied = true
end
Skins.RestoreButton = function(self, record)
	if not record.applied then return end
	local button = record.button
	for _, field in ipairs(fields) do
		button[field]:SetAtlas(nativeAtlases[record.shape][field], false, nil, true)
		button[field]:SetBlendMode(record.blends[field])
	end
	for _, field in ipairs(focusFields) do
		local original = record.focus[field]
		if original then
			if original.atlas then button[field]:SetAtlas(original.atlas, false, nil, true) else button[field]:SetTexture(original.texture) end
		end
	end
	record.applied = nil
end
Skins.QueueButton = function(self, record)
	if not materials[self.style] then return end
	pendingButtons[record] = true
	if self.buttonRefreshScheduled then return end
	self.buttonRefreshScheduled = true
	C_Timer.After(0, function()
		self.buttonRefreshScheduled = nil
		for pending in pairs(pendingButtons) do
			pendingButtons[pending] = nil
			self:ApplyButton(pending)
		end
	end)
end
Skins.RegisterButton = function(self, button)
	if not button or records[button] or InCombatLockdown() then return end
	if not (button.SetShapeToCircle and button.SetShapeToSquare and button.Expand and button.Collapse) then return end
	local shape = button.activeButtonShape
	if IsSecret(shape) or not nativeAtlases[shape] then return end
	local record = { button = button, shape = shape, blends = {}, focus = {} }
	for _, field in ipairs(fields) do
		if not button[field] then return end
		local blend = button[field]:GetBlendMode()
		if IsSecret(blend) then return end
		record.blends[field] = blend
	end
	for _, field in ipairs(focusFields) do
		if button[field] then
			local atlas, texture = button[field]:GetAtlas(), button[field]:GetTexture()
			if IsSecret(atlas) or IsSecret(texture) then return end
			record.focus[field] = { atlas = atlas, texture = texture }
		end
	end
	local collapsed = button.collapsed
	record.focused = not IsSecret(collapsed) and collapsed == false
	records[button] = record
	-- The focus handler calls these methods before SetPreferredGamepadInteractTarget.
	-- Keep texture writes out of that native stack; coalesce them next frame.
	hooksecurefunc(button, "SetShapeToCircle", function()
		record.shape = "Circle"
		self:QueueButton(record)
	end)
	hooksecurefunc(button, "SetShapeToSquare", function()
		record.shape = "Square"
		self:QueueButton(record)
	end)
	hooksecurefunc(button, "Expand", function()
		record.focused = true
		self:QueueButton(record)
	end)
	hooksecurefunc(button, "Collapse", function()
		record.focused = false
		self:QueueButton(record)
	end)
end
Skins.DiscoverHost = function(self, host)
	if not (host and host.PageUnit) then return end
	if not hosts[host] then
		hosts[host] = true
		host:HookScript("OnShow", function() self:RequestRefresh() end)
	end
	local page = host.PageUnit
	for _, bar in pairs(page.actionBars or {}) do
		for _, button in ipairs(bar.actionButtons or {}) do self:RegisterButton(button) end
	end
	self:RegisterButton(page.LeftClassAction)
	self:RegisterButton(page.RightClassAction)
end
Skins.Refresh = function(self)
	if InCombatLockdown() then self.pending = true; return end
	self.pending = nil
	local style = ns.db and ns.db.global.gamepad and ns.db.global.gamepad.buttonStyle
	self.style = materials[style] and style or "blizzard"
	if self.style ~= "blizzard" then
		self:DiscoverHost(GamepadMainActionBarFrame)
		self:DiscoverHost(GamepadActionBarEditFrame)
	end
	for _, record in pairs(records) do
		if self.style == "blizzard" then self:RestoreButton(record) else self:ApplyButton(record) end
	end
end
Skins.RequestRefresh = function(self)
	if self.scheduled then return end
	self.scheduled = true
	C_Timer.After(0, function()
		self.scheduled = nil
		self:Refresh()
	end)
end
Skins.OnAddonLoaded = function(self, event, addon)
	if addon == "Blizzard_GamepadActionBars" or addon == "Blizzard_EditMode" then self:RequestRefresh() end
end
Skins.OnEnable = function(self)
	self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "RequestRefresh")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "RequestRefresh")
	self:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION", "RequestRefresh")
	ns.RegisterCallback(self, "Gamepad_Style_Updated", "RequestRefresh")
	self:RequestRefresh()
end
