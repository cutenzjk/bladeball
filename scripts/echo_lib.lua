-- Compact dark/magenta UI inspired by the user-provided panel recording.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local localPlayer = Players.LocalPlayer
local UI = {Options = {}}
local theme = {bg = Color3.fromRGB(20,21,25), rail = Color3.fromRGB(8,9,11), card = Color3.fromRGB(10,11,14), pink = Color3.fromRGB(207,9,76), text = Color3.fromRGB(239,239,243), muted = Color3.fromRGB(157,157,166)}
local function make(class, properties, parent)
    local object = Instance.new(class)
    for key, value in pairs(properties) do object[key] = value end
    object.Parent = parent
    return object
end
local function round(object, radius) make("UICorner", {CornerRadius = UDim.new(0,radius or 3)}, object) end
local function text(parent, value, size, color, bold)
    return make("TextLabel", {BackgroundTransparency=1, BorderSizePixel=0, Text=value, TextSize=size or 10, TextColor3=color or theme.text, Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham, TextXAlignment=Enum.TextXAlignment.Left}, parent)
end
local function sectionCard(column)
    local outer = make("Frame", {Size=UDim2.new(1,-4,0,20), BackgroundColor3=theme.card, BorderSizePixel=0}, column)
    round(outer)
    make("UIListLayout", {Padding=UDim.new(0,1), SortOrder=Enum.SortOrder.LayoutOrder}, outer)
    make("UIPadding", {PaddingLeft=UDim.new(0,5), PaddingRight=UDim.new(0,5), PaddingBottom=UDim.new(0,5)}, outer)
    local layout = outer:FindFirstChildOfClass("UIListLayout")
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        outer.Size = UDim2.new(1,-4,0,layout.AbsoluteContentSize.Y+5)
    end)
    return outer
end
local function line(parent, value, height)
    local row = make("Frame", {Size=UDim2.new(1,0,0,height or 17), BackgroundTransparency=1}, parent)
    local caption = text(row,value,9)
    caption.Size = UDim2.new(0.7,0,1,0)
    return row, caption
end

function UI:Window(settings)
    local host = (gethui and gethui()) or localPlayer:WaitForChild("PlayerGui")
    local previous = host:FindFirstChild("BladeBallEchoPanel")
    if previous then previous:Destroy() end
    local gui = make("ScreenGui", {Name="BladeBallEchoPanel",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=1000}, host)
    local shell = make("Frame", {Size=UDim2.fromOffset(430,230),Position=UDim2.new(0.5,-215,0.5,-115),BackgroundTransparency=1}, gui)
    local rail = make("Frame", {Size=UDim2.fromOffset(30,230),BackgroundColor3=theme.rail,BorderSizePixel=0}, shell)
    round(rail)
    local panel = make("Frame", {Size=UDim2.fromOffset(398,230),Position=UDim2.fromOffset(32,0),BackgroundColor3=theme.bg,BackgroundTransparency=0.07,BorderSizePixel=0}, shell)
    round(panel)
    local drag = make("TextButton", {Size=UDim2.new(1,0,0,13),BackgroundTransparency=1,Text="",ZIndex=5}, panel)
    local win = {gui=gui,shell=shell,panel=panel,rail=rail,tabs={},unloadCallbacks={}}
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
    UIS.InputBegan:Connect(function(input,processed)
        if not processed and input.KeyCode == Enum.KeyCode.RightShift then gui.Enabled=not gui.Enabled end
    end)
    local collapsed=false
    local collapse=make("TextButton", {Size=UDim2.fromOffset(24,22),Position=UDim2.new(0,3,1,-27),BackgroundColor3=theme.rail,Text="◉",TextColor3=theme.pink,TextSize=15,BorderSizePixel=0}, rail)
    collapse.MouseButton1Click:Connect(function()
        collapsed=not collapsed
        panel.Visible=not collapsed
        shell.Size=collapsed and UDim2.fromOffset(30,230) or UDim2.fromOffset(430,230)
    end)
    function win:TabGroup()
        local group={}
        function group:Tab(properties)
            local index=#win.tabs+1
            local name=properties.Name or "Tab"
            local icons={"★","▥","♟","✦","☷","⚙","●"}
            local button=make("TextButton", {Size=UDim2.fromOffset(24,23),Position=UDim2.fromOffset(3,5+(index-1)*25),BackgroundColor3=theme.rail,Text=icons[index] or "•",TextColor3=index==1 and theme.pink or theme.text,TextSize=14,Font=Enum.Font.GothamBold,BorderSizePixel=0}, rail)
            round(button)
            local page=make("Frame", {Size=UDim2.new(1,-12,1,-12),Position=UDim2.fromOffset(6,6),BackgroundTransparency=1,Visible=index==1}, panel)
            local columns={}
            for n, side in ipairs({"Left","Right"}) do
                local col=make("ScrollingFrame", {Name=side,Size=UDim2.new(0.5,-3,1,0),Position=n==1 and UDim2.fromOffset(0,0) or UDim2.new(0.5,3,0,0),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=2,ScrollBarImageColor3=theme.pink,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y}, page)
                make("UIListLayout", {Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder}, col)
                columns[side]=col
            end
            local tab={page=page,button=button,columns=columns,current=nil}
            function tab:Select()
                for _, other in ipairs(win.tabs) do
                    other.page.Visible=other==self
                    other.button.TextColor3=other==self and theme.pink or theme.text
                    other.button.BackgroundColor3=other==self and Color3.fromRGB(31,13,22) or theme.rail
                end
            end
            button.MouseButton1Click:Connect(function() tab:Select() end)
            function tab:Section(props)
                local body=sectionCard(columns[props.Side or "Left"])
                local section={body=body}
                function section:Header(p)
                    local title=text(body,"◆  "..(p.Name or p.Text or "Section"),9,theme.text,true)
                    title.Size=UDim2.new(1,0,0,17)
                    local rule=make("Frame", {Size=UDim2.new(1,0,0,1),BackgroundColor3=theme.pink,BorderSizePixel=0}, body)
                    return title
                end
                function section:Paragraph(p)
                    local heading=text(body,p.Header or "",9,theme.text,true)
                    heading.Size=UDim2.new(1,0,0,15)
                    local content=text(body,p.Body or "",9,theme.muted)
                    content.TextWrapped=true
                    content.AutomaticSize=Enum.AutomaticSize.Y
                    content.Size=UDim2.new(1,0,0,0)
                    return content
                end
                function section:Toggle(p,flag)
                    local row=line(body,p.Name)
                    local state=p.Default==true
                    local button=make("TextButton", {Size=UDim2.fromOffset(11,11),Position=UDim2.new(1,-14,0.5,-5),BackgroundColor3=state and theme.pink or Color3.fromRGB(80,35,53),Text=state and "✓" or "",TextColor3=theme.text,TextSize=8,BorderSizePixel=0}, row)
                    round(button,2)
                    local control={Value=state}
                    function control:SetValue(v)
                        self.Value=v==true
                        button.BackgroundColor3=self.Value and theme.pink or Color3.fromRGB(80,35,53)
                        button.Text=self.Value and "✓" or ""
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
                    local button=make("TextButton", {Size=UDim2.new(0.45,0,1,0),Position=UDim2.new(0.55,0,0,0),BackgroundTransparency=1,Text=tostring(choices[index] or "").."  ‹",TextColor3=theme.muted,TextSize=8,TextXAlignment=Enum.TextXAlignment.Right,Font=Enum.Font.Gotham}, row)
                    local control={Value=choices[index]}
                    function control:SetValue(v)
                        local found=table.find(choices,v)
                        if found then index=found else return end
                        self.Value=choices[index]
                        button.Text=tostring(self.Value).."  ‹"
                        if p.Callback then p.Callback(self.Value) end
                    end
                    button.MouseButton1Click:Connect(function() if #choices>0 then control:SetValue(choices[index%#choices+1]) end end)
                    if flag then UI.Options[flag]=control end
                    return control
                end
                function section:Slider(p,flag)
                    local row,caption=line(body,p.Name)
                    caption.Size=UDim2.new(0.45,0,1,0)
                    local min,max=p.Minimum or 0,p.Maximum or 100
                    local initial=p.Default or min
                    local value=text(row,tostring(initial),8,theme.muted)
                    value.Size=UDim2.new(0.17,0,1,0)
                    value.Position=UDim2.new(0.45,0,0,0)
                    local track=make("Frame", {Size=UDim2.new(0.31,0,0,2),Position=UDim2.new(0.66,0,0.5,-1),BackgroundColor3=Color3.fromRGB(84,39,55),BorderSizePixel=0}, row)
                    local fill=make("Frame", {Size=UDim2.new((initial-min)/(max-min),0,1,0),BackgroundColor3=theme.pink,BorderSizePixel=0}, track)
                    local knob=make("Frame", {Size=UDim2.fromOffset(6,6),AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.new((initial-min)/(max-min),0,0.5,0),BackgroundColor3=theme.text,BorderSizePixel=0}, track)
                    round(knob,3)
                    local control={Value=initial}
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
                    local colors={p.Default or theme.pink,Color3.fromRGB(255,255,255),Color3.fromRGB(0,255,200),Color3.fromRGB(255,170,0),Color3.fromRGB(108,96,255)}
                    local index=1
                    local button=make("TextButton", {Size=UDim2.fromOffset(20,11),Position=UDim2.new(1,-23,0.5,-5),BackgroundColor3=colors[1],Text="",BorderSizePixel=0}, row)
                    round(button,2)
                    local control={Value=colors[1]}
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
                section:Header({Name="Configuration"})
                section:Paragraph({Header="Session settings",Body="Controls reset when the script is restarted."})
                section:Button({Name="Exit panel",Callback=function() win:Unload() end})
                return section
            end
            table.insert(win.tabs,tab)
            return tab
        end
        return group
    end
    function win:Notify(p)
        local note=make("TextLabel", {Size=UDim2.fromOffset(210,30),Position=UDim2.new(1,-220,1,-40),BackgroundColor3=theme.card,Text=(p.Title or "Notice").."  "..(p.Description or ""),TextColor3=theme.text,TextSize=10,Font=Enum.Font.Gotham,BorderSizePixel=0}, gui)
        round(note,3)
        task.delay(p.Lifetime or 3,function() if note.Parent then note:Destroy() end end)
    end
    function win:onUnloaded(callback) table.insert(self.unloadCallbacks,callback) end
    function win:Unload()
        for _,callback in ipairs(self.unloadCallbacks) do pcall(callback) end
        gui:Destroy()
    end
    return win
end
function UI:SetFolder(folder) self.Folder=folder end
function UI:LoadAutoLoadConfig() end
return UI

