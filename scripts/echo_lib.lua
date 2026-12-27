-- Rezolve panel.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local localPlayer = Players.LocalPlayer
local UI = {Options = {}}
local theme = {bg = Color3.fromRGB(16,18,22), rail = Color3.fromRGB(9,11,14), card = Color3.fromRGB(25,28,33), orange = Color3.fromRGB(255,132,34), text = Color3.fromRGB(246,247,249), muted = Color3.fromRGB(164,169,177)}
local function make(class, properties, parent)
    local object = Instance.new(class)
    for key, value in pairs(properties) do object[key] = value end
    object.Parent = parent
    return object
end
local function round(object, radius) make("UICorner", {CornerRadius = UDim.new(0,radius or 3)}, object) end
local function text(parent, value, size, color, bold)
    return make("TextLabel", {BackgroundTransparency=1, BorderSizePixel=0, Text=value, TextSize=size or 13, TextColor3=color or theme.text, Font=bold and Enum.Font.SourceSansSemibold or Enum.Font.SourceSans, TextXAlignment=Enum.TextXAlignment.Left}, parent)
end
local function sectionCard(column)
    local outer = make("Frame", {Size=UDim2.new(1,-8,0,28), BackgroundColor3=theme.card, BackgroundTransparency=0.08, BorderSizePixel=0}, column)
    round(outer,7)
    make("UIStroke", {Color=Color3.fromRGB(48,49,58),Transparency=0.25,Thickness=1}, outer)
    make("UIListLayout", {Padding=UDim.new(0,3), SortOrder=Enum.SortOrder.LayoutOrder}, outer)
    make("UIPadding", {PaddingLeft=UDim.new(0,11), PaddingRight=UDim.new(0,11), PaddingTop=UDim.new(0,5), PaddingBottom=UDim.new(0,6)}, outer)
    local layout = outer:FindFirstChildOfClass("UIListLayout")
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        outer.Size = UDim2.new(1,-8,0,layout.AbsoluteContentSize.Y+16)
    end)
    return outer
end
local function line(parent, value, height)
    local row = make("Frame", {Size=UDim2.new(1,0,0,height or 29), BackgroundTransparency=1}, parent)
    local caption = text(row,value,12)
    caption.Size = UDim2.new(0.7,0,1,0)
    return row, caption
end

function UI:Window(settings)
    local host = (gethui and gethui()) or localPlayer:WaitForChild("PlayerGui")
    local previous = host:FindFirstChild("RezolvePanel")
    if previous then previous:Destroy() end
    local oldBlur = Lighting:FindFirstChild("RezolveBlur")
    if oldBlur then oldBlur:Destroy() end
    local gui = make("ScreenGui", {Name="RezolvePanel",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=1000}, host)
    pcall(function() UIS.MouseIcon = "" end)
    UI.Options={}
    local shell = make("Frame", {Size=UDim2.fromOffset(700,340),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),BackgroundTransparency=1}, gui)
    local scale = make("UIScale", {Scale=1}, shell)
    local function fit()
        local viewport=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280,720)
        scale.Scale=math.min(1.28,(viewport.X-24)/700,(viewport.Y-32)/340)
    end
    fit()
    if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end
    local rail = make("Frame", {Size=UDim2.new(0,54,1,0),BackgroundColor3=theme.rail,BorderSizePixel=0}, shell)
    round(rail,8)
    local panel = make("Frame", {Size=UDim2.new(1,-60,1,0),Position=UDim2.fromOffset(60,0),BackgroundColor3=theme.bg,BackgroundTransparency=0.18,BorderSizePixel=0}, shell)
    round(panel,8)
    make("UIStroke",{Color=Color3.fromRGB(70,54,39),Thickness=1,Transparency=0.1},panel)
    local mark=text(panel,"R",24,theme.orange,true)
    mark.Size=UDim2.fromOffset(25,30); mark.Position=UDim2.fromOffset(14,7)
    mark.TextXAlignment=Enum.TextXAlignment.Center
    local brand=text(panel,"REZOLVE",17,theme.text,true)
    brand.Size=UDim2.fromOffset(120,28); brand.Position=UDim2.fromOffset(42,9)
    local version=text(panel,"v"..tostring(settings.Version or "1.1.69-rezolve"),10,theme.muted)
    version.Size=UDim2.fromOffset(130,20); version.Position=UDim2.new(0,15,1,-23)
    make("Frame",{Size=UDim2.new(1,-28,0,1),Position=UDim2.fromOffset(14,44),BackgroundColor3=Color3.fromRGB(52,57,65),BorderSizePixel=0},panel)
    local drag = make("TextButton", {Size=UDim2.new(1,0,0,47),BackgroundTransparency=1,Text="",ZIndex=5}, panel)
    local blur = make("BlurEffect", {Name="RezolveBlur",Size=12,Enabled=true}, Lighting)
    local win = {gui=gui,shell=shell,panel=panel,rail=rail,blur=blur,tabs={},unloadCallbacks={}}
    local fullSize = shell.Size
    local move, start, original = false
    drag.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then move=true; start=input.Position; original=shell.Position end
    end)
    UIS.InputChanged:Connect(function(input)
        if move and input.UserInputType == Enum.UserInputType.MouseMovement then
            local d=input.Position-start
            shell.Position=UDim2.new(original.X.Scale,original.X.Offset+d.X,original.Y.Scale,original.Y.Offset+d.Y)
        end
    end)
    UIS.InputEnded:Connect(function(input) if input.UserInputType == Enum.UserInputType.MouseButton1 then move=false end end)
    local resizing=nil
    local menuKey=Enum.KeyCode.RightShift
    local waitingForMenuKey=false
    local menuKeyLabel
    local startPointer=nil
    local startRect=nil
    local function guiPoint(position)
        local inset=GuiService:GetGuiInset()
        return Vector2.new(position.X-inset.X,position.Y-inset.Y)
    end
    local function resizeTo(pointer)
        if not resizing or not startPointer or not startRect then return end
        local dx=pointer.X-startPointer.X
        local dy=pointer.Y-startPointer.Y
        local left,top,right,bottom=startRect[1],startRect[2],startRect[3],startRect[4]
        if resizing:find("W") then left=left+dx else right=right+dx end
        if resizing:find("N") then top=top+dy else bottom=bottom+dy end
        local factor=scale.Scale
        local minW,minH=520*factor,280*factor
        local viewport=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280,720)
        local maxW,maxH=viewport.X-18,viewport.Y-18
        if right-left<minW then if resizing:find("W") then left=right-minW else right=left+minW end end
        if bottom-top<minH then if resizing:find("N") then top=bottom-minH else bottom=top+minH end end
        if right-left>maxW then if resizing:find("W") then left=right-maxW else right=left+maxW end end
        if bottom-top>maxH then if resizing:find("N") then top=bottom-maxH else bottom=top+maxH end end
        shell.Size=UDim2.fromOffset((right-left)/factor,(bottom-top)/factor)
        shell.Position=UDim2.fromOffset((left+right)/2,(top+bottom)/2)
        fullSize=shell.Size
    end
    for _,spec in ipairs({{"NW",0,0,"nwse"},{"NE",1,0,"nesw"},{"SW",0,1,"nesw"},{"SE",1,1,"nwse"}}) do
        local id,x,y=spec[1],spec[2],spec[3]
        local handle=make("TextButton",{Name="Resize"..id,Size=UDim2.fromOffset(14,14),AnchorPoint=Vector2.new(x,y),Position=UDim2.fromScale(x,y),BackgroundTransparency=1,Text="",AutoButtonColor=false,ZIndex=20},shell)
        handle.InputBegan:Connect(function(input)
            if input.UserInputType==Enum.UserInputType.MouseButton1 then
                resizing=id
                startPointer=guiPoint(input.Position)
                local pos,size=shell.AbsolutePosition,shell.AbsoluteSize
                startRect={pos.X,pos.Y,pos.X+size.X,pos.Y+size.Y}
            end
        end)
    end
    UIS.InputChanged:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseMovement then
            if resizing then resizeTo(guiPoint(input.Position)) end
        end
    end)
    UIS.InputEnded:Connect(function(input)
        if input.UserInputType==Enum.UserInputType.MouseButton1 and resizing then
            resizing=nil
        end
    end)
    UIS.InputBegan:Connect(function(input,processed)
        if not gui.Parent then return end
        if waitingForMenuKey and input.UserInputType==Enum.UserInputType.Keyboard then
            waitingForMenuKey=false
            menuKey=input.KeyCode
            if menuKeyLabel then menuKeyLabel.Text=menuKey.Name end
            return
        end
        if not processed and input.KeyCode == menuKey then
            gui.Enabled=not gui.Enabled
            blur.Enabled=gui.Enabled
        end
    end)
    function win:TabGroup()
        local group={}
        function group:Tab(properties)
            local index=#win.tabs+1
            local name=properties.Name or "Tab"
            local icons={
                Main="rbxassetid://7734056411", Curve="rbxassetid://7743872758",
                Visual="rbxassetid://7733964126", Player="rbxassetid://7743871002",
                Server="rbxassetid://7734053426", Config="rbxassetid://7734053495", Settings="rbxassetid://7734053495",
                Credits="rbxassetid://7733964719"
            }
            local button=make("TextButton", {Size=UDim2.fromOffset(34,34),Position=UDim2.fromOffset(10,14+(index-1)*44),BackgroundColor3=index==1 and Color3.fromRGB(64,39,21) or theme.rail,Text="",BorderSizePixel=0}, rail)
            round(button,7)
            local icon=make("ImageLabel",{Name="Icon",Size=UDim2.fromOffset(19,19),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),BackgroundTransparency=1,Image=icons[name] or properties.Image or icons.Main,ImageColor3=index==1 and theme.orange or theme.muted,ScaleType=Enum.ScaleType.Fit},button)
            local page=make("Frame", {Size=UDim2.new(1,-28,1,-82),Position=UDim2.fromOffset(14,52),BackgroundTransparency=1,Visible=index==1}, panel)
            local columns={}
            for n, side in ipairs({"Left","Right"}) do
                local col=make("ScrollingFrame", {Name=side,Size=UDim2.new(0.5,-5,1,0),Position=n==1 and UDim2.fromOffset(0,0) or UDim2.new(0.5,5,0,0),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=theme.orange,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y}, page)
                make("UIListLayout", {Padding=UDim.new(0,7),SortOrder=Enum.SortOrder.LayoutOrder}, col)
                columns[side]=col
            end
            local tab={page=page,button=button,columns=columns,current=nil}
            function tab:Select()
                for _, other in ipairs(win.tabs) do
                    other.page.Visible=other==self
                    other.button.Icon.ImageColor3=other==self and theme.orange or theme.muted
                    other.button.BackgroundColor3=other==self and Color3.fromRGB(64,39,21) or theme.rail
                end
            end
            button.MouseButton1Click:Connect(function() tab:Select() end)
            function tab:Section(props)
                local column=columns[props.Side or "Left"]
                local body
                local section={body=body}
                function section:Header(p)
                    body=sectionCard(column)
                    self.body=body
                    local title=text(body,"◆  "..(p.Name or p.Text or "Section"),12,theme.text,true)
                    title.Size=UDim2.new(1,0,0,21)
                    make("Frame", {Size=UDim2.new(1,0,0,2),BackgroundColor3=theme.orange,BorderSizePixel=0}, body)
                    return title
                end
                function section:Paragraph(p)
                    local heading=text(body,p.Header or "",12,theme.text,true)
                    heading.Size=UDim2.new(1,0,0,22)
                    local content=text(body,p.Body or "",11,theme.muted)
                    content.TextWrapped=true
                    content.AutomaticSize=Enum.AutomaticSize.Y
                    content.Size=UDim2.new(1,0,0,0)
                    return content
                end
                function section:Toggle(p,flag)
                    local row,caption=line(body,p.Name,30)
                    caption.Size=UDim2.new(1,-62,1,0)
                    local state=p.Default==true
                    local button=make("TextButton", {Size=UDim2.fromOffset(48,26),Position=UDim2.new(1,-50,0.5,-13),BackgroundColor3=state and theme.orange or Color3.fromRGB(69,73,81),Text="",AutoButtonColor=false,BorderSizePixel=0}, row)
                    round(button,13)
                    local knob=make("Frame",{Size=UDim2.fromOffset(20,20),Position=UDim2.fromOffset(state and 25 or 3,3),BackgroundColor3=theme.text,BorderSizePixel=0},button)
                    round(knob,10)
                    local pop=make("UIScale",{Scale=1},button)
                    local control={Value=state,Kind="Toggle"}
                    function control:SetValue(v)
                        self.Value=v==true
                        TweenService:Create(button,TweenInfo.new(0.18,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundColor3=self.Value and theme.orange or Color3.fromRGB(69,73,81)}):Play()
                        TweenService:Create(knob,TweenInfo.new(0.26,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Position=UDim2.fromOffset(self.Value and 25 or 3,3)}):Play()
                        pop.Scale=0.88
                        TweenService:Create(pop,TweenInfo.new(0.26,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Scale=1}):Play()
                        if p.Callback then p.Callback(self.Value) end
                    end
                    button.MouseButton1Click:Connect(function() control:SetValue(not control.Value) end)
                    if flag then UI.Options[flag]=control end
                    return control
                end
                function section:Button(p)
                    local row=line(body,p.Name)
                    local button=make("TextButton", {Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Text=""}, row)
                    button.MouseButton1Click:Connect(function() if p.Callback then p.Callback() end end)
                    return button
                end
                function section:Dropdown(p,flag)
                    local row,caption=line(body,p.Name)
                    caption.Size=UDim2.new(0.55,0,1,0)
                    local choices=p.Options or {}
                    local index=type(p.Default)=="number" and p.Default or 1
                    index=math.clamp(index,1,math.max(#choices,1))
                    local button=make("TextButton", {Size=UDim2.new(0.45,0,1,0),Position=UDim2.new(0.55,0,0,0),BackgroundTransparency=1,Text=tostring(choices[index] or "").."  ▾",TextColor3=theme.muted,TextSize=11,TextXAlignment=Enum.TextXAlignment.Right,Font=Enum.Font.SourceSansSemibold}, row)
                    local control={Value=choices[index],Kind="Dropdown"}
                    local popup=nil
                    local outsideConnection=nil
                    local function closePopup()
                        if outsideConnection then outsideConnection:Disconnect(); outsideConnection=nil end
                        if popup then popup:Destroy(); popup=nil end
                        button.Text=tostring(control.Value or "").."  ▾"
                    end
                    function control:SetValue(v)
                        local found=table.find(choices,v)
                        if found then index=found else return end
                        self.Value=choices[index]
                        closePopup()
                        if p.Callback then p.Callback(self.Value) end
                    end
                    button.MouseButton1Click:Connect(function()
                        if popup then closePopup(); return end
                        if #choices==0 then return end
                        local pos=button.AbsolutePosition
                        local size=button.AbsoluteSize
                        local view=workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280,720)
                        local popupHeight=math.min(#choices*28,168)
                        local y=pos.Y+size.Y
                        if y+popupHeight>view.Y-8 then y=math.max(8,pos.Y-popupHeight) end
                        popup=make("ScrollingFrame",{Name="DropdownOptions",Position=UDim2.fromOffset(pos.X,y),Size=UDim2.fromOffset(math.max(size.X,150),popupHeight),BackgroundColor3=theme.card,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=theme.orange,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ZIndex=50},gui)
                        round(popup,6)
                        make("UIStroke",{Color=Color3.fromRGB(66,70,78),Thickness=1,Transparency=0.15},popup)
                        make("UIListLayout",{Padding=UDim.new(0,2),SortOrder=Enum.SortOrder.LayoutOrder},popup)
                        make("UIPadding",{PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4),PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4)},popup)
                        for optionIndex,option in ipairs(choices) do
                            local selected=optionIndex==index
                            local item=make("TextButton",{Size=UDim2.new(1,-8,0,26),BackgroundColor3=selected and Color3.fromRGB(64,39,21) or theme.card,Text=tostring(option),TextColor3=selected and theme.orange or theme.text,TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Font=Enum.Font.SourceSansSemibold,AutoButtonColor=true,BorderSizePixel=0,LayoutOrder=optionIndex,ZIndex=51},popup)
                            make("UIPadding",{PaddingLeft=UDim.new(0,8)},item)
                            round(item,4)
                            item.MouseButton1Click:Connect(function() control:SetValue(option) end)
                        end
                        outsideConnection=UIS.InputBegan:Connect(function(input)
                            if input.UserInputType~=Enum.UserInputType.MouseButton1 then return end
                            local point=guiPoint(input.Position)
                            local ppos,psize=popup.AbsolutePosition,popup.AbsoluteSize
                            if point.X<ppos.X or point.X>ppos.X+psize.X or point.Y<ppos.Y or point.Y>ppos.Y+psize.Y then closePopup() end
                        end)
                        button.Text=tostring(control.Value or "").."  ▴"
                    end)
                    if flag then UI.Options[flag]=control end
                    return control
                end
                function section:Slider(p,flag)
                    local row,caption=line(body,p.Name)
                    caption.Size=UDim2.new(0.45,0,1,0)
                    local min,max=p.Minimum or 0,p.Maximum or 100
                    local initial=p.Default or min
                    local value=text(row,tostring(initial),11,theme.muted)
                    value.Size=UDim2.new(0.17,0,1,0)
                    value.Position=UDim2.new(0.45,0,0,0)
                    local track=make("Frame", {Size=UDim2.new(0.31,0,0,4),Position=UDim2.new(0.66,0,0.5,-2),BackgroundColor3=Color3.fromRGB(109,67,39),BorderSizePixel=0}, row)
                    round(track,2)
                    local fill=make("Frame", {Size=UDim2.new((initial-min)/(max-min),0,1,0),BackgroundColor3=theme.orange,BorderSizePixel=0}, track)
                    local knob=make("Frame", {Size=UDim2.fromOffset(10,10),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.new((initial-min)/(max-min),0,0.5,0),BackgroundColor3=theme.text,BorderSizePixel=0}, track)
                    round(knob,5)
                    local control={Value=initial,Kind="Slider"}
                    function control:SetValue(v)
                        v=math.clamp(v,min,max)
                        if (p.Precision or 0)==0 then v=math.floor(v+0.5) end
                        self.Value=v
                        local ratio=(v-min)/(max-min)
                        fill.Size=UDim2.new(ratio,0,1,0)
                        knob.Position=UDim2.new(ratio,0,0.5,0)
                        value.Text=tostring(v)
                        if p.Callback then p.Callback(v) end
                    end
                    local active=false
                    local function fromX(x)
                        control:SetValue(min+(max-min)*math.clamp((x-track.AbsolutePosition.X)/math.max(track.AbsoluteSize.X,1),0,1))
                    end
                    track.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then active=true; fromX(i.Position.X) end end)
                    UIS.InputChanged:Connect(function(i) if active and i.UserInputType==Enum.UserInputType.MouseMovement then fromX(i.Position.X) end end)
                    UIS.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then active=false end end)
                    if flag then UI.Options[flag]=control end
                    return control
                end
                function section:Colorpicker(p,flag)
                    local row=line(body,p.Name)
                    local colors={p.Default or theme.orange,Color3.fromRGB(255,255,255),Color3.fromRGB(0,255,200),Color3.fromRGB(255,170,0),Color3.fromRGB(108,96,255)}
                    local index=1
                    local button=make("TextButton", {Size=UDim2.fromOffset(32,18),Position=UDim2.new(1,-34,0.5,-9),BackgroundColor3=colors[1],Text="",BorderSizePixel=0}, row)
                    round(button,4)
                    local control={Value=colors[1],Kind="Colorpicker"}
                    function control:SetColor(c)
                        self.Value=c; button.BackgroundColor3=c
                        if p.Callback then p.Callback(c) end
                    end
                    button.MouseButton1Click:Connect(function() index=index%#colors+1; control:SetColor(colors[index]) end)
                    if flag then UI.Options[flag]=control end
                    return control
                end
                return section
            end
            function tab:InsertConfigSection(side)
                local section=self:Section({Side=side or "Right"})
                section:Header({Name="Menu hotkey"})
                local row,caption=line(section.body,"Menu toggle key",34)
                caption.Size=UDim2.new(0.55,0,1,0)
                menuKeyLabel=make("TextButton",{Size=UDim2.new(0.42,0,0,27),Position=UDim2.new(0.58,0,0.5,-13),BackgroundColor3=Color3.fromRGB(43,46,53),Text=menuKey.Name,TextColor3=theme.text,TextSize=11,Font=Enum.Font.SourceSansSemibold,AutoButtonColor=true,BorderSizePixel=0},row)
                round(menuKeyLabel,5)
                menuKeyLabel.MouseButton1Click:Connect(function()
                    waitingForMenuKey=true
                    menuKeyLabel.Text="Press a key..."
                end)
                section:Header({Name="Config profiles"})
                local nameRow,nameCaption=line(section.body,"Profile name",32)
                nameCaption.Size=UDim2.new(0.38,0,1,0)
                local nameBox=make("TextBox",{Size=UDim2.new(0.58,0,0,27),Position=UDim2.new(0.42,0,0.5,-13),BackgroundColor3=Color3.fromRGB(43,46,53),Text="default",PlaceholderText="Enter a name",TextColor3=theme.text,PlaceholderColor3=theme.muted,TextSize=12,Font=Enum.Font.SourceSans,ClearTextOnFocus=false,BorderSizePixel=0},nameRow)
                round(nameBox,5)
                local function report(ok,message)
                    win:Notify({Title=ok and "Config" or "Config error",Description=message,Lifetime=3})
                end
                section:Button({Name="Save profile",Callback=function()
                    local ok,message=UI:SaveConfig(nameBox.Text)
                    report(ok,message)
                end})
                section:Button({Name="Load profile",Callback=function()
                    local ok,message=UI:LoadConfig(nameBox.Text)
                    report(ok,message)
                end})
                section:Button({Name="Set as auto load",Callback=function()
                    local ok,message=UI:SetAutoLoad(nameBox.Text)
                    report(ok,message)
                end})
                section:Button({Name="Delete profile",Callback=function()
                    local ok,message=UI:DeleteConfig(nameBox.Text)
                    report(ok,message)
                end})
                return section
            end
            table.insert(win.tabs,tab)
            return tab
        end
        return group
    end
    function win:Notify(p)
        local note=make("TextLabel", {Size=UDim2.fromOffset(210,30),Position=UDim2.new(1,-220,1,-40),BackgroundColor3=theme.card,Text=(p.Title or "Notice").."  "..(p.Description or ""),TextColor3=theme.text,TextSize=10,Font=Enum.Font.SourceSans,BorderSizePixel=0}, gui)
        round(note,3)
        task.delay(p.Lifetime or 3,function() if note.Parent then note:Destroy() end end)
    end
    function win:onUnloaded(callback) table.insert(self.unloadCallbacks,callback) end
    function win:Unload()
        for _,callback in ipairs(self.unloadCallbacks) do pcall(callback) end
        blur:Destroy()
        gui:Destroy()
    end
    return win
end
local function safeProfileName(name)
    name=tostring(name or ""):gsub("[^%w_%- ]",""):gsub("^%s+",""):gsub("%s+$","")
    if name=="" then return nil end
    return name
end
local function configFolder()
    return tostring(UI.Folder or "Rezolve")
end
local function ensureConfigFolder()
    if type(makefolder)=="function" and type(isfolder)=="function" then
        local folder=configFolder()
        if not isfolder(folder) then makefolder(folder) end
    end
end
function UI:SetFolder(folder)
    self.Folder=safeProfileName(folder) or "Rezolve"
    pcall(ensureConfigFolder)
end
function UI:SaveConfig(name)
    name=safeProfileName(name)
    if not name then return false,"Enter a profile name." end
    if type(writefile)~="function" then return false,"File saving is unavailable in this executor." end
    local ok,result=pcall(function()
        ensureConfigFolder()
        local data={Options={}}
        for flag,control in pairs(self.Options) do
            local value=control.Value
            if control.Kind=="Colorpicker" and typeof(value)=="Color3" then
                value={R=value.R,G=value.G,B=value.B}
            end
            data.Options[flag]=value
        end
        writefile(configFolder().."/"..name..".json",HttpService:JSONEncode(data))
    end)
    return ok,ok and ("Saved "..name..".") or tostring(result)
end
function UI:LoadConfig(name)
    name=safeProfileName(name)
    if not name then return false,"Enter a profile name." end
    if type(readfile)~="function" then return false,"File loading is unavailable in this executor." end
    local ok,result=pcall(function()
        local data=HttpService:JSONDecode(readfile(configFolder().."/"..name..".json"))
        for flag,value in pairs(data.Options or {}) do
            local control=self.Options[flag]
            if control then
                if control.Kind=="Colorpicker" and type(value)=="table" then
                    control:SetColor(Color3.new(value.R or 1,value.G or 1,value.B or 1))
                elseif control.Kind=="Toggle" or control.Kind=="Slider" or control.Kind=="Dropdown" then
                    control:SetValue(value)
                end
            end
        end
    end)
    return ok,ok and ("Loaded "..name..".") or tostring(result)
end
function UI:SetAutoLoad(name)
    name=safeProfileName(name)
    if not name then return false,"Enter a profile name." end
    if type(writefile)~="function" then return false,"File saving is unavailable in this executor." end
    local ok,result=pcall(function()
        ensureConfigFolder()
        writefile(configFolder().."/autoload.txt",name)
    end)
    return ok,ok and (name.." will load next time.") or tostring(result)
end
function UI:DeleteConfig(name)
    name=safeProfileName(name)
    if not name then return false,"Enter a profile name." end
    if type(delfile)~="function" then return false,"File deletion is unavailable in this executor." end
    local ok,result=pcall(function() delfile(configFolder().."/"..name..".json") end)
    return ok,ok and ("Deleted "..name..".") or tostring(result)
end
function UI:LoadAutoLoadConfig()
    if type(readfile)~="function" then return false,"File loading is unavailable in this executor." end
    local ok,loaded,message=pcall(function()
        local name=readfile(configFolder().."/autoload.txt")
        return self:LoadConfig(name)
    end)
    if not ok then return false,tostring(loaded) end
    return loaded,message
end
return UI

