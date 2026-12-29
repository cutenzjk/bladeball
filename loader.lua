-- nzjk hub - game picker (Roblox Luau)
local env = getgenv and getgenv() or _G
if type(env.NZJK_LOADER_UNLOAD) == "function" then
    pcall(env.NZJK_LOADER_UNLOAD)
end

local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Input = game:GetService("UserInputService")
local BASE = "https://raw.githubusercontent.com/cutenzjk/bladeball/main/"
local alive, busy = true, false
local connections = {}
local gui = Instance.new("ScreenGui")
gui.Name = "NZJK_GamePicker"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function unload()
    if not alive then return end
    alive = false
    for _, connection in ipairs(connections) do connection:Disconnect() end
    gui:Destroy()
    if env.NZJK_LOADER_UNLOAD == unload then env.NZJK_LOADER_UNLOAD = nil end
end
env.NZJK_LOADER_UNLOAD = unload
local function connect(signal, callback)
    table.insert(connections, signal:Connect(callback))
end
local function make(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function round(obj, radius)
    make("UICorner", obj, { CornerRadius = UDim.new(0, radius) })
end
local function fetch(url)
    local ok, text = pcall(function() return game:HttpGet(url) end)
    if not ok or type(text) ~= "string" or #text == 0 then return nil end
    return text
end

local parent
pcall(function() parent = gethui and gethui() end)
if not parent then pcall(function() parent = game:GetService("CoreGui") end) end
local mounted = parent and pcall(function() gui.Parent = parent end)
if not mounted then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") end

local overlay = make("TextButton", gui, {
    Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(),
    BackgroundTransparency = 0.35, Text = "", AutoButtonColor = false,
})
local card = make("Frame", overlay, {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(0.92, 0.85), BackgroundColor3 = Color3.fromRGB(19, 21, 29),
    BorderSizePixel = 0,
})
make("UISizeConstraint", card, { MaxSize = Vector2.new(480, 560) })
round(card, 14)
make("UIStroke", card, { Color = Color3.fromRGB(66, 73, 95), Thickness = 1 })
local function label(parentObj, text, y, height, size, color)
    return make("TextLabel", parentObj, {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(22, y),
        Size = UDim2.new(1, -44, 0, height), Text = text,
        Font = Enum.Font.GothamMedium, TextSize = size, TextColor3 = color,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    })
end
local white = Color3.fromRGB(239, 242, 255)
local muted = Color3.fromRGB(161, 170, 192)
label(card, "nzjk hub", 18, 30, 24, white)
label(card, "Choose a game", 52, 20, 14, muted)
local close = make("TextButton", card, {
    Name = "Close", Position = UDim2.new(1, -52, 0, 18),
    Size = UDim2.fromOffset(32, 30), BackgroundColor3 = Color3.fromRGB(38, 42, 55),
    Text = "X", TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 14,
})
round(close, 8)
connect(close.Activated, unload)

local search = make("TextBox", card, {
    Name = "Search", Position = UDim2.fromOffset(22, 86), Size = UDim2.new(1, -44, 0, 40),
    BackgroundColor3 = Color3.fromRGB(29, 33, 45), TextColor3 = white,
    PlaceholderColor3 = muted, PlaceholderText = "Search games...", Text = "",
    Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false,
})
round(search, 8)
make("UIPadding", search, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) })
local list = make("ScrollingFrame", card, {
    Name = "Games", Position = UDim2.fromOffset(22, 140), Size = UDim2.new(1, -44, 1, -260),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
    ScrollBarImageColor3 = Color3.fromRGB(105, 117, 155), CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
})
make("UIListLayout", list, { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder })
local status = label(card, "Loading games...", 0, 38, 12, muted)
status.Name = "Status"
status.Position = UDim2.new(0, 22, 1, -108)
status.TextWrapped = true
status.TextTruncate = Enum.TextTruncate.None
local loadButton = make("TextButton", card, {
    Name = "Load", Position = UDim2.new(0, 22, 1, -62), Size = UDim2.new(1, -44, 0, 42),
    BackgroundColor3 = Color3.fromRGB(91, 103, 225), Text = "Select a game",
    TextColor3 = white, Font = Enum.Font.GothamBold, TextSize = 14,
})
round(loadButton, 8)
connect(Input.InputBegan, function(key, processed)
    if not processed and key.KeyCode == Enum.KeyCode.RightShift then
        gui.Enabled = not gui.Enabled
    end
end)

local chess = {
    id = "rochess", name = "nzjk hub", game = "RoChess",
    placeId = 130878180532794, available = true,
    url = BASE .. "chess/nzjk-hub.luau",
}
local selected
local rows = {}
local function matches(entry)
    if tonumber(entry.placeId) == game.PlaceId then return true end
    if tonumber(entry.universeId) == game.GameId and game.GameId > 0 then return true end
    if type(entry.placeIds) == "table" then
        for _, id in ipairs(entry.placeIds) do
            if tonumber(id) == game.PlaceId then return true end
        end
    end
    return false
end
local function selectEntry(entry)
    if busy then return end
    selected = entry
    for _, row in ipairs(rows) do
        row.button.BackgroundColor3 = row.entry == entry
            and Color3.fromRGB(55, 64, 112) or Color3.fromRGB(29, 33, 45)
    end
    loadButton.Text = "Load " .. entry.game
    status.Text = matches(entry) and ("Ready: " .. entry.game .. " is your current game.")
        or ("Join " .. entry.game .. " before loading this script.")
end
local function getUrl(entry)
    local url = entry.url
    if not url and type(entry.loadstring) == "string" then
        url = entry.loadstring:match("https://[^'\"%s]+")
    end
    if type(url) ~= "string" or not url:match("^https://") then return nil end
    return url
end

connect(loadButton.Activated, function()
    if busy or not selected then return end
    local entry = selected
    if not matches(entry) then status.Text = "Join " .. entry.game .. " first, then run this loader."; return end
    local url = getUrl(entry)
    if not url then status.Text = "No valid download URL for this game."; return end
    busy = true
    loadButton.Text = "Loading..."
    status.Text = "Downloading " .. entry.game .. "..."
    task.spawn(function()
        local source = fetch(url)
        if not alive then return end
        if not source then
            busy = false; loadButton.Text = "Retry " .. entry.game
            status.Text = "Download failed. Check your connection and retry."; return
        end
        local fn, err = loadstring(source)
        if not fn then
            busy = false; loadButton.Text = "Retry " .. entry.game
            status.Text = "Script could not compile. See console."
            warn("nzjk hub: " .. tostring(err)); return
        end
        gui.Enabled = false
        local ok, runError = pcall(fn)
        if not alive then return end
        if ok then unload() else
            gui.Enabled = true; busy = false
            loadButton.Text = "Retry " .. entry.game
            status.Text = "Script failed to start. See console."
            warn("nzjk hub: " .. tostring(runError))
        end
    end)
end)

task.spawn(function()
    local entries = {
        chess,
        {
            id = "bladeball", name = "nzjk hub", game = "Blade Ball",
            placeId = 13772394625, available = true,
            url = BASE .. "scripts/blade_mac.lua",
        },
    }
    if not alive then return end
    table.sort(entries, function(a, b)
        if matches(a) ~= matches(b) then return matches(a) end
        return a.game:lower() < b.game:lower()
    end)
    for i, entry in ipairs(entries) do
        local button = make("TextButton", list, {
            Name = "Game_" .. tostring(entry.id or i), LayoutOrder = i, Size = UDim2.new(1, -8, 0, 48),
            BackgroundColor3 = Color3.fromRGB(29, 33, 45), TextColor3 = white,
            Text = entry.game .. (matches(entry) and "  [Current game]" or ""),
            Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        })
        round(button, 8)
        make("UIPadding", button, { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 10) })
        table.insert(rows, { entry = entry, button = button })
        connect(button.Activated, function() selectEntry(entry) end)
    end
    connect(search:GetPropertyChangedSignal("Text"), function()
        local query, count = search.Text:lower(), 0
        for _, row in ipairs(rows) do
            row.button.Visible = row.entry.game:lower():find(query, 1, true) ~= nil
            if row.button.Visible then count = count + 1 end
        end
        list.CanvasPosition = Vector2.zero
        if not busy then status.Text = count == 0 and "No games match your search." or "Select a game, then press Load." end
    end)
    status.Text = "Select RoChess or Blade Ball, then press Load."
end)
