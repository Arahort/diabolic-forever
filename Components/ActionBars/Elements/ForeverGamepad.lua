local Addon, ns = ...
if not ns.IsForever then return end
local Gamepad = ns:NewModule("ForeverGamepad", "LibMoreEvents-1.0")
ns.ForeverGamepad = Gamepad
Gamepad.Refresh = function(self)
	if InCombatLockdown() then self.pending = true; return end
	if self.refreshing or not ns.db then return end
	self.refreshing = true
	self.pending = nil
	self.active = ns.API.IsGamepadUIEnabled()
	local actionBars = ns:GetModule("ActionBars", true)
	local bars = actionBars and actionBars:GetModule("Bars", true)
	local menu = actionBars and actionBars:GetModule("MicroMenu", true)
	local bags = actionBars and actionBars:GetModule("BagButton", true)
	if bars and bars:IsEnabled() and bars.UpdateGamepadMode then bars:UpdateGamepadMode() end
	if menu and menu.UpdateGamepadMode then menu:UpdateGamepadMode() end
	if bags and bags:IsEnabled() then bags:SetupBagsBar() end
	if ns.StoneHUD then ns.StoneHUD:Refresh() end
	self.refreshing = nil
end
Gamepad.RequestRefresh = function(self)
	if self.scheduled then return end
	self.scheduled = true
	C_Timer.After(0, function()
		self.scheduled = nil
		self:Refresh()
	end)
end
Gamepad.OnEnable = function(self)
	self:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION", "RequestRefresh")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "RequestRefresh")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", "RequestRefresh")
	ns.RegisterCallback(self, "ActionBars_Forever_Ready", "RequestRefresh")
	ns.RegisterCallback(self, "OrbStyle_Updated", "RequestRefresh")
	self:RequestRefresh()
end
