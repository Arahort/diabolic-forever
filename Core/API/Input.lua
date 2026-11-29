local Addon, ns = ...
local IsSecret = issecretvalue or function() return false end
ns.API.IsGamepadUIEnabled = function()
	if not ns.IsForever then return false end
	if C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle and Enum and Enum.InputDeviceInterfaceType and Enum.InputDeviceInterfaceType.Gamepad ~= nil then
		local ok, style = pcall(C_InputInterfaceStyle.GetCurrentStyle)
		return ok and not IsSecret(style) and style == Enum.InputDeviceInterfaceType.Gamepad
	end
	if InputUtil and InputUtil.IsGamepadUIEnabled then
		local ok, active = pcall(InputUtil.IsGamepadUIEnabled)
		return ok and not IsSecret(active) and active == true
	end
	if C_CVar and C_CVar.GetCVar then
		local ok, style = pcall(C_CVar.GetCVar, "InputDeviceInterfaceStyle")
		return ok and not IsSecret(style) and style == "1"
	end
	return false
end
