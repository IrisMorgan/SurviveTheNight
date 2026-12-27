-- DownedClient (LocalScript)
-- วางที่: Place "Forest" > StarterPlayer > StarterCharacterScripts
-- หน้าที่: กันไม่ให้ตัวละครตายทันทีตอนเลือดหมด (ให้ล้มนั่งลงรอเพื่อนช่วยแทน)

local character = script.Parent
local humanoid = character:WaitForChild("Humanoid")

humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

character:GetAttributeChangedSignal("Downed"):Connect(function()
	local isDowned = character:GetAttribute("Downed") == true
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, not isDowned)
	humanoid.Sit = isDowned
end)

character:GetAttributeChangedSignal("BledOut"):Connect(function()
	if character:GetAttribute("BledOut") then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
		humanoid:ChangeState(Enum.HumanoidStateType.Dead)
	end
end)
