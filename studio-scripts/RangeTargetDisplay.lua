local targets=workspace:WaitForChild("StationLobby"):WaitForChild("13_WoodlandRange"):WaitForChild("PracticeTargets")
for _,m in targets:GetChildren() do
 local gui=Instance.new("BillboardGui"); gui.Name="PracticeHealth"; gui.Adornee=m.PrimaryPart; gui.Size=UDim2.fromOffset(125,35); gui.StudsOffset=Vector3.new(0,4,0); gui.MaxDistance=80; gui.AlwaysOnTop=false; gui.Parent=m
 local text=Instance.new("TextLabel"); text.Size=UDim2.fromScale(1,1); text.BackgroundColor3=Color3.fromRGB(28,33,26); text.BackgroundTransparency=.2; text.TextColor3=Color3.fromRGB(244,222,166); text.Font=Enum.Font.GothamBold; text.TextSize=14; text.Parent=gui
 local function update() local h=m:GetAttribute("Health") or 100; text.Text=h<=0 and "RESETTING..." or string.format("TARGET  %d / %d",h,m:GetAttribute("MaxHealth") or 100) end
 m:GetAttributeChangedSignal("Health"):Connect(update); update()
end