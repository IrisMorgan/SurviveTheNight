local SS=game:GetService("ServerStorage")
local P={
Trees={3755594081,4649946363,139664456469994,15799943463,5324013703},
Houses={16703737576,17385388938,6555077252,17041074973,874263859,9282478298,13636385150,229631785,9287691688,10267454900,539121004,9060065139,6194772244,13162893155},
Tents={113988419746213,295872867,516532273,95676065810911,10411805870},
Hospitals={12535583093,64574752,8069852631},
Weapons={13571092884,17837372738,14295216647,12086027881,14370060688,13566650492,8865050093,15256500102,99752614832635,13074348727,178785159,8640678553,7004608388,129287147968372,12533929566,10580379395,394619621,12857564167,17323610744},
}
local r=SS:FindFirstChild("CustomModels") or Instance.new("Folder")
r.Name,r.Parent="CustomModels",SS
local okN,badN=0,0
local function hasVis(inst)
	if inst:IsA("BasePart") and inst.Transparency<0.95 then return true end
	for _,d in ipairs(inst:GetDescendants()) do if d:IsA("BasePart") and d.Transparency<0.95 then return true end end
	return false
end
for c,ids in pairs(P) do
	local f=r:FindFirstChild(c) or Instance.new("Folder")
	f.Name,f.Parent=c,r
	for _,id in ipairs(ids) do
		local k=tostring(id)
		local old=f:FindFirstChild(k)
		if old and c~="Weapons" and hasVis(old) then
			okN+=1
		else
			if old then old:Destroy() end
			local ok,o=pcall(function() return game:GetObjects("rbxassetid://"..k) end)
			local valid={}
			if ok and o then
				for _,item in ipairs(o) do
					if item:IsA("LuaSourceContainer") then item:Destroy()
					else
						pcall(function() item.Archivable=true end)
						for _,d in ipairs(item:GetDescendants()) do
							if d:IsA("LuaSourceContainer") then d:Destroy()
							else pcall(function() d.Archivable=true end) end
						end
						table.insert(valid,item)
					end
				end
			end
			local x=nil
			if #valid==1 then x=valid[1]
			elseif #valid>1 then
				x=Instance.new("Model")
				for _,it in ipairs(valid) do it.Parent=x end
			end
			if x and hasVis(x) then x.Name,x.Parent=k,f; okN+=1
			else if x then x:Destroy() end; warn("Skip "..c.." "..k); badN+=1 end
		end
	end
end
print(("[CustomModels] Loaded: %d | Failed: %d (Ctrl+S to Save)"):format(okN,badN))
