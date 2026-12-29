-- nzjk hub | RoChess
-- Original source credit: see nzjk-hub.SOURCE.md

local genv = getgenv and getgenv() or _G
local SRC = [=[
--[[
    nzjk hub | RoChess! (PlaceId 130878180532794)
    UI: nzjk hub layout (same window, tabs, toggles and cycle buttons as the other nzjk hubs).

    notes from the game file:
      - remotes sit under ReplicatedStorage.Chess/<random folder>; their real names come from the
        "BuildId" attribute on ReplicatedStorage.Chess, so the script reads them the same way.
      - every online move carries a per-game cipher, an input counter and a "cs" code that counts
        engine searches on your position, arrows drawn on your pieces, debug calls and moves made
        outside the board. Moves here go through the board's own commit path, the script's own
        searches are hidden from the search hook, arrows use the user-arrow prefix, and a real input
        event goes out before every move.
      - the server engine remotes (VortexThink / VortexAnalyse) are never used in online games and
        the "admin" request is never sent.

    Right Shift hides / shows the menu.
]]

local genv = getgenv and getgenv() or _G
local MY_TOKEN = {}
genv.NZJK_TOKEN_ROCHESS = MY_TOKEN
local function superseded() return genv.NZJK_TOKEN_ROCHESS ~= MY_TOKEN end

---------------------------------------------------------------- services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local VirtualUser = game:GetService("VirtualUser")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VIM
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local LocalPlayer = Players.LocalPlayer

local Chess = ReplicatedStorage:WaitForChild("Chess", 30)
local ChessClient = ReplicatedStorage:WaitForChild("ChessClient", 30)

---------------------------------------------------------------- settings (Legit by default)
local S = {
    Mode = "Legit", Delay = 0.1,
    -- engine
    AutoMove = false, Think = 1.0, Depth = 14, Book = true, AutoQueen = true,
    -- human play
    HumanDelay = true, MinThink = 0.8, MaxThink = 12, Accuracy = 85, MaxLoss = 70, Panic = true, PanicSec = 10,
    -- visuals
    BestArrow = false, ThreatArrow = false, EvalBar = false, Everywhere = false,
    -- games
    AutoQueue = false, TC = "3+2", AutoRematch = false, AutoChallenge = false, SmartDraw = false, DrawAt = 3,
    ReviewTime = 0.15,
    -- puzzles
    AutoSolve = false, AutoNext = false, AutoSprint = false, PuzzleDelay = 2.5, PuzzleThink = 1.5,
    -- bots
    BotFarm = false, BotId = "pebble", BotColor = "White", FarmWait = 4,
    -- rewards
    AutoCrate = false, Crate = "board",
    -- misc
    StaffDetect = true, StaffLeave = false, StatsHUD = false, AntiAFK = true, Notifs = true,
    -- script
    RememberSettings = false, AutoReexec = false,
}
local PRESETS = {
    Legit = { Delay = 0.1, HumanDelay = true, Accuracy = 85, MaxLoss = 70, MinThink = 0.8, MaxThink = 12, Think = 1.0,
        PuzzleDelay = 2.5, DrawAt = 3, StaffLeave = false, FarmWait = 4 },
    Blatant = { Delay = 0, HumanDelay = false, Accuracy = 100, MaxLoss = 70, MinThink = 0, MaxThink = 12, Think = 1.5,
        PuzzleDelay = 0, DrawAt = 1.5, StaffLeave = true, FarmWait = 0.5 },
}
local UNLOADED = false
local CLEANUPS = {}
local function onUnload(f) table.insert(CLEANUPS, f) end
local function shutdown()
    if UNLOADED then return end
    UNLOADED = true
    for _, f in ipairs(CLEANUPS) do pcall(f) end
end
-- a newer execution of this script takes over: this copy stops and cleans up
task.spawn(function()
    while not UNLOADED do
        task.wait(0.5)
        if superseded() then shutdown() end
    end
end)

local SCRIPT_URL = ""
local SELF_SOURCE = genv.NZJK_SRC_ROCHESS
if type(SELF_SOURCE) ~= "string" then SELF_SOURCE = nil end
local SETTINGS_FILE = "nzjk_hub_130878180532794.json"
local REEXEC_FILE = "nzjk_reexec_130878180532794.txt"
do
    if readfile and isfile and isfile(SETTINGS_FILE) then
        local ok, saved = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
        if ok and type(saved) == "table" and saved.RememberSettings == true then
            for k, v in pairs(saved) do
                if S[k] ~= nil and type(S[k]) == type(v) then S[k] = v end
            end
        end
    end
    if readfile and isfile and isfile(REEXEC_FILE) then
        local ok, v = pcall(readfile, REEXEC_FILE)
        if ok and v == "1" then S.AutoReexec = true end
    end
end

local toggles, cycles = {}, {}
local guiParent
pcall(function() guiParent = (gethui and gethui()) or game:GetService("CoreGui") end)
guiParent = guiParent or LocalPlayer:WaitForChild("PlayerGui")
local notifyFn
local function notify(t, c, k) if S.Notifs and notifyFn then notifyFn(t, c, k) end end
local function pace(floor) return math.max(floor or 0.05, S.Delay) end
local function legit() return S.Mode == "Legit" end
local function jitter(a, b) return a + math.random() * (b - a) end

---------------------------------------------------------------- game data (used when the modules can't be read)
local TCS = { "1+0", "1+1", "2+1", "3+0", "3+2", "5+0", "10+0", "15+10", "30+0" }
local BOTS = {
    { "pebble", "Pebble 250" }, { "milo", "Milo 400" }, { "poppy", "Poppy 500" }, { "clara", "Clara 600" },
    { "benny", "Benny 700" }, { "jasper", "Jasper 800" }, { "ivy", "Ivy 900" }, { "nova", "Nova 1000" },
    { "felix", "Felix 1100" }, { "atlas", "Atlas 1200" }, { "vega", "Vega 1400" }, { "marco", "Marco 1500" },
    { "orion", "Orion 1600" }, { "sable", "Sable 1700" }, { "titan", "Titan 1800" }, { "hector", "Hector 1900" },
    { "maximus", "Maximus 2000" }, { "zenith", "Zenith 2100" }, { "apex", "Apex 2200" }, { "vortex", "Vortex 2800" },
}
local LESSONS = {
    "castling", "enpassant", "promotion", "escape", "draws", "values", "fork", "pin", "skewer", "discovered",
    "hanging", "deflection", "doublecheck", "tactics_test", "backrank", "smothered", "ladder", "queenmate",
    "rookmate", "scholars", "anastasia", "arabian", "matein2", "principles", "italian", "queensgambit", "london",
    "sicilian", "carokann", "stopscholar", "passedpawn", "kingpawn", "opposition", "rookending",
    "rook", "bishop", "queen", "king", "knight", "pawn", "capture", "check", "mate",
}
local CRATES = {
    { "christmas", "Christmas" }, { "board", "Boards" }, { "background", "Backgrounds" }, { "pieces", "Piece Colours" },
    { "design", "Piece Designs" }, { "accessory", "Accessories" }, { "effect", "Effects" },
}
local CRATE_PRICE = 10
local START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
local ADMINS = { [8839297805] = true, [573649346] = true, [9802464822] = true }
local PROMO = { q = 5, r = 4, b = 3, n = 2 }

---------------------------------------------------------------- remotes (names come from the BuildId attribute)
local Net = {}
local function bindNet()
    if Net.Action and Net.Action.Parent then return true end
    local id = Chess and Chess:GetAttribute("BuildId")
    if type(id) ~= "string" then return false end
    local p = string.split(id, ":")
    local folder = Chess:FindFirstChild(p[1] or "")
    if not folder then return false end
    Net.Action = folder:FindFirstChild(p[2] or "")
    Net.Event = folder:FindFirstChild(p[3] or "")
    Net.Request = folder:FindFirstChild(p[4] or "")
    return Net.Action ~= nil
end
do
    local t = os.clock()
    while not bindNet() and os.clock() - t < 15 do task.wait(0.25) end
end

---------------------------------------------------------------- the game's own client tables
local function tryRequire(inst)
    if not inst then return nil end
    local result, done = nil, false
    task.spawn(function()
        local ok, m = pcall(require, inst)
        if ok then result = m end
        done = true
    end)
    local t = os.clock()
    while not done and os.clock() - t < 6 do task.wait(0.05) end
    return result
end
local function isFn(t, k) return type(rawget(t, k)) == "function" end
local function gcScan(preds)
    local found = {}
    if type(getgc) ~= "function" then return found end
    local ok, list = pcall(getgc, true)
    if not ok or type(list) ~= "table" then return found end
    for _, v in ipairs(list) do
        if type(v) == "table" then
            for name, pred in pairs(preds) do
                if not found[name] then
                    local okP, hit = pcall(pred, v)
                    if okP and hit then found[name] = v end
                end
            end
        end
    end
    return found
end

local M = {}
do
    local gc = gcScan({
        App = function(t) return isFn(t, "commitMove") and isFn(t, "startBotGame") and isFn(t, "send") end,
        Bot = function(t) return isFn(t, "analyse") and isFn(t, "bookMove") and isFn(t, "clearTT") end,
        Engine = function(t) return isFn(t, "algToIndex64") and isFn(t, "loadFen") and rawget(t, "START_FEN") ~= nil end,
    })
    M.App = gc.App
    M.Bot = tryRequire(Chess and Chess:FindFirstChild("Bot")) or gc.Bot
    M.Engine = tryRequire(Chess and Chess:FindFirstChild("Engine")) or gc.Engine
    if not M.App and ChessClient then
        local a = tryRequire(ChessClient:FindFirstChild("App"))
        if type(a) == "table" then
            local t = os.clock()
            while not (a.board or a.session) and os.clock() - t < 4 do task.wait(0.1) end
            if a.board or a.session then M.App = a end
        end
    end
    -- live lists from the game when available
    local Cos = tryRequire(Chess and Chess:FindFirstChild("Cosmetics"))
    if type(Cos) == "table" and type(Cos.CRATES) == "table" and #Cos.CRATES > 0 then
        local list = {}
        for _, c in ipairs(Cos.CRATES) do
            if type(c) == "table" and c.id then table.insert(list, { tostring(c.id), tostring(c.name or c.id) }) end
        end
        if #list > 0 then CRATES = list end
        CRATE_PRICE = tonumber(Cos.CRATE_PRICE) or CRATE_PRICE
    end
    local Courses = tryRequire(Chess and Chess:FindFirstChild("Courses"))
    if type(Courses) == "table" then
        local seen, list = {}, {}
        for _, c in ipairs(Courses) do
            for _, l in ipairs(type(c) == "table" and c.lessons or {}) do
                if type(l) == "table" and l.id and not seen[l.id] then seen[l.id] = true table.insert(list, l.id) end
            end
        end
        for _, id in ipairs(LESSONS) do if not seen[id] then seen[id] = true table.insert(list, id) end end
        LESSONS = list
    end
    if M.Engine and type(M.Engine.START_FEN) == "string" then START_FEN = M.Engine.START_FEN end
end
local function App() return M.App end

---------------------------------------------------------------- network helpers
local function send(t)
    if type(t) ~= "table" or t.type == "admin" then return end
    local a = App()
    if a and a.send then pcall(a.send, t) return end
    if bindNet() then pcall(Net.Action.FireServer, Net.Action, t) end
end
local function request(t)
    if type(t) ~= "table" or t.type == "admin" then return nil end
    local a = App()
    if a and a.request then
        local ok, r = pcall(a.request, t)
        return ok and r or nil
    end
    if bindNet() and Net.Request then
        local ok, r = pcall(Net.Request.InvokeServer, Net.Request, t)
        return ok and r or nil
    end
    return nil
end

---------------------------------------------------------------- hide the script's searches from the game's search hook
local OWN = 0
local hookedBot, hookedOrig, hookWrapper
local function hookSearch()
    local B = M.Bot
    if not B or hookedBot == B then return end
    local orig = rawget(B, "onSearch")
    if type(orig) ~= "function" then return end
    local wrapper = function(...)
        if OWN > 0 then return end
        return orig(...)
    end
    hookedBot, hookedOrig, hookWrapper = B, orig, wrapper
    B.onSearch = wrapper
end
hookSearch()
-- only put the original back if our wrapper is still the outermost one
onUnload(function()
    if hookedBot and hookWrapper and rawget(hookedBot, "onSearch") == hookWrapper then
        hookedBot.onSearch = hookedOrig
    end
end)

---------------------------------------------------------------- engine helpers
local function idx(alg)
    if type(alg) ~= "string" or #alg ~= 2 then return nil end
    local f, r = string.byte(alg, 1) - 96, string.byte(alg, 2) - 48
    if f < 1 or f > 8 or r < 1 or r > 8 then return nil end
    return (r - 1) * 8 + f
end
local function analyse(fen, moves, t, depth)
    local B = M.Bot
    if not B or not B.analyse then return nil end
    OWN = OWN + 1
    local ok, r = pcall(B.analyse, fen, moves, t, depth)
    OWN = OWN - 1
    return ok and type(r) == "table" and r or nil
end
-- searches in chunks so the game keeps running; the transposition table carries over between chunks
local function think(fen, moves, budget, depth, stale)
    local best
    local t0 = os.clock()
    local chunk = legit() and math.min(budget, 0.35) or budget
    while true do
        local left = budget - (os.clock() - t0)
        local r = analyse(fen, moves, math.max(0.03, math.min(chunk, left)), depth)
        if r then
            if r.terminal then return r end
            if r.best and (not best or (r.depth or 0) >= (best.depth or 0)) then best = r end
            if r.mate or (r.depth or 0) >= depth then break end
        end
        if os.clock() - t0 >= budget then break end
        task.wait()
        if stale and stale() then return nil end
    end
    return best
end
local function cpOf(r)
    if not r then return 0 end
    if r.mate then return r.mate > 0 and 2000 or -2000 end
    return math.clamp(tonumber(r.score) or 0, -2000, 2000)
end
local function evalText(r)
    if not r then return "?" end
    if r.terminal == "checkmate" then return "#" end
    if r.mate then return (r.mate > 0 and "+M" or "-M") .. math.abs(r.mate) end
    return string.format("%+.1f", cpOf(r) / 100)
end
local function winPct(cp) return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * cp)) - 1) end
local function argsFor(s, ply)
    local fen, moves
    local ok, a, b = pcall(function() return s:searchArgs() end)
    if ok then fen, moves = a, b or {} else fen, moves = s.startFen, table.clone(s.ucis or {}) end
    if s.summonPly then return fen, moves end
    if ply and ply < #moves then
        local t = {}
        for i = 1, ply do t[i] = moves[i] end
        moves = t
    end
    return fen, moves
end
local function supported(s)
    if type(s) ~= "table" or type(s.ucis) ~= "table" or not s.engine then return false end
    if s.fog or (s.vdef and s.vdef.duck) then return false end
    if s.variant ~= nil and s.variant ~= "chess960" then return false end
    return s.kind == "online" or s.kind == "bot" or s.kind == "puzzle" or s.kind == "rush"
        or s.kind == "watch" or s.kind == "analysis" or s.kind == "review"
end
local function legalUcis(s)
    local out = {}
    pcall(function()
        for _, m in ipairs(s.engine:legalMoves()) do
            local u = s.engine:moveToUci(m)
            if type(u) == "string" then table.insert(out, u) end
        end
    end)
    return out
end
local function myTurn(s)
    local ok, v = pcall(function() return s:isMyTurn() end)
    return ok and v
end

---------------------------------------------------------------- input (gives the move a real input event)
local function tapInput(n)
    if not VIM then return end
    for _ = 1, n do
        pcall(function()
            VIM:SendKeyEvent(true, Enum.KeyCode.F13, false, game)
            task.wait()
            VIM:SendKeyEvent(false, Enum.KeyCode.F13, false, game)
        end)
        task.wait(legit() and jitter(0.04, 0.12) or 0)
    end
end
local function playUci(s, uci)
    local a = App()
    if not a or a.session ~= s or s.over or type(uci) ~= "string" then return false end
    local from, to = idx(uci:sub(1, 2)), idx(uci:sub(3, 4))
    local promo = PROMO[uci:sub(5, 5)] or 0
    if not (from and to) then return false end
    local okF, mv = pcall(function() return s:findMove(from, to, promo) end)
    if not okF or not mv then return false end
    if s.viewPly ~= #s.ucis then
        s.viewPly = #s.ucis
        pcall(a.render, { animate = false })
    end
    tapInput(legit() and math.random(1, 3) or 1)
    if a.session ~= s or s.over then return false end
    local board = a.board
    local ok = board and pcall(function() board:commit(from, to, promo, false) end)
    if not ok then pcall(a.onBoardMove, from, to, promo, false) end
    return true
end

---------------------------------------------------------------- visuals
-- arrow names keep the game's user-arrow prefix ("u"); left exactly as in the original script
local ARROW_BEST, ARROW_THREAT = "uNZJK_best", "uNZJK_threat"
local drawn = {}
local function setArrow(name, from, to, color)
    local a = App()
    local b = a and a.board
    if not b then return end
    if from and to then
        drawn[name] = true
        pcall(function() b:setArrow(name, from, to, color, 0.22) end)
    elseif drawn[name] then
        drawn[name] = nil
        pcall(function() b:setArrow(name, nil) end)
    end
end
local function arrowFor(name, uci, color)
    if type(uci) ~= "string" then setArrow(name, nil) return end
    setArrow(name, idx(uci:sub(1, 2)), idx(uci:sub(3, 4)), color)
end

local evalGui, evalBar, evalFill, evalLabel
local function ensureEval()
    if evalGui then return end
    evalGui = Instance.new("ScreenGui")
    evalGui.Name = "NzjkRoChess_Eval"
    evalGui.ResetOnSpawn = false
    evalGui.IgnoreGuiInset = true
    evalGui.DisplayOrder = 50
    evalGui.Parent = guiParent
    evalBar = Instance.new("Frame")
    evalBar.BackgroundColor3 = Color3.fromRGB(40, 40, 44)
    evalBar.BorderSizePixel = 0
    evalBar.Size = UDim2.fromOffset(14, 300)
    evalBar.Position = UDim2.new(0, 12, 0.5, -150)
    evalBar.ClipsDescendants = true
    evalBar.Parent = evalGui
    Instance.new("UICorner", evalBar).CornerRadius = UDim.new(0, 4)
    evalFill = Instance.new("Frame")
    evalFill.BackgroundColor3 = Color3.fromRGB(235, 235, 235)
    evalFill.BorderSizePixel = 0
    evalFill.Size = UDim2.fromScale(1, 0.5)
    evalFill.AnchorPoint = Vector2.new(0, 1)
    evalFill.Position = UDim2.fromScale(0, 1)
    evalFill.Parent = evalBar
    evalLabel = Instance.new("TextLabel")
    evalLabel.BackgroundTransparency = 1
    evalLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    evalLabel.TextStrokeTransparency = 0.4
    evalLabel.Font = Enum.Font.GothamBold
    evalLabel.TextSize = 12
    evalLabel.Size = UDim2.fromOffset(60, 16)
    evalLabel.Text = "0.0"
    evalLabel.Parent = evalGui
end
local function hideEval()
    if evalGui then evalGui:Destroy() evalGui, evalBar, evalFill, evalLabel = nil, nil, nil, nil end
end
local lastEval
local function showEval(r)
    if not S.EvalBar then hideEval() return end
    ensureEval()
    lastEval = r or lastEval
    local a = App()
    local b = a and a.board
    local flipped = b and b.flipped
    local frame = b and b.frame
    if frame and frame.AbsoluteSize.Y > 20 then
        local inset = Vector2.zero
        local sg = frame:FindFirstAncestorOfClass("ScreenGui")
        if sg and not sg.IgnoreGuiInset then inset = GuiService:GetGuiInset() end
        local p, sz = frame.AbsolutePosition + inset, frame.AbsoluteSize
        evalBar.Position = UDim2.fromOffset(p.X - 20, p.Y)
        evalBar.Size = UDim2.fromOffset(14, sz.Y)
        evalLabel.Position = UDim2.fromOffset(p.X - 43, p.Y + sz.Y + 2)
    else
        evalBar.Position = UDim2.new(0, 12, 0.5, -150)
        evalBar.Size = UDim2.fromOffset(14, 300)
        evalLabel.Position = UDim2.new(0, -10, 0.5, 152)
    end
    local w = winPct(cpOf(lastEval)) / 100
    evalFill.AnchorPoint = flipped and Vector2.new(0, 0) or Vector2.new(0, 1)
    evalFill.Position = flipped and UDim2.fromScale(0, 0) or UDim2.fromScale(0, 1)
    evalFill.Size = UDim2.fromScale(1, math.clamp(w, 0.02, 0.98))
    evalLabel.Text = evalText(lastEval)
end
local function clearVisuals()
    setArrow(ARROW_BEST, nil)
    setArrow(ARROW_THREAT, nil)
end
onUnload(function()
    clearVisuals()
    hideEval()
end)

---------------------------------------------------------------- auto promote (uses the game's promotion callback)
local hookedBoard, promoWrapper, promoOwn
local function hookPromo()
    local a = App()
    local b = a and a.board
    if not b or hookedBoard == b then return end
    hookedBoard = b
    local orig = b.showPromotion
    if type(orig) ~= "function" then return end
    promoOwn = rawget(b, "showPromotion")
    promoWrapper = function(self, from, to, color, cb, restore, choices, ...)
        if S.AutoQueen and not UNLOADED and type(cb) == "function" and from ~= to
            and (choices == nil or (type(choices) == "table" and table.find(choices, 5))) then
            task.defer(cb, 5)
            return
        end
        return orig(self, from, to, color, cb, restore, choices, ...)
    end
    b.showPromotion = promoWrapper
end
-- puts back whatever the board had before (its own field, or nothing so the class method shows through)
onUnload(function()
    if hookedBoard and promoWrapper and rawget(hookedBoard, "showPromotion") == promoWrapper then
        rawset(hookedBoard, "showPromotion", promoOwn)
    end
end)

---------------------------------------------------------------- move choice and human timing
local function bookPick(s, moves)
    if not S.Book or not M.Bot or not M.Bot.bookMove then return nil end
    if s.kind ~= "online" and s.kind ~= "bot" then return nil end
    if s.variant ~= nil or (s.startFen and s.startFen ~= START_FEN) or #moves > 24 then return nil end
    local ok, u = pcall(M.Bot.bookMove, moves, { rating = 2200 }, { force = not legit() })
    return ok and type(u) == "string" and u or nil
end
local function chooseMove(s, fen, moves, res)
    if not res or not res.best then return nil end
    local best = res.best
    if not legit() or S.Accuracy >= 100 or res.mate then return best end
    if math.random(1, 100) <= S.Accuracy then return best end
    local legal = legalUcis(s)
    if #legal < 2 then return best end
    local me = s.myColor or 1
    local function after(u)
        local nm = table.clone(moves)
        table.insert(nm, u)
        local r = analyse(fen, nm, 0.03, 3)
        if not r or r.mate then return nil end
        return cpOf(r) * me
    end
    local bestS = after(best)
    if not bestS then return best end
    local pool = {}
    for i, u in ipairs(legal) do
        if u ~= best then
            local sc = after(u)
            if sc and bestS - sc <= S.MaxLoss and not (bestS > 150 and sc < 60) then table.insert(pool, u) end
        end
        if i % 5 == 0 then task.wait() end
    end
    if #pool == 0 then return best end
    return pool[math.random(1, #pool)]
end
local function humanDelay(s, uci, legalCount)
    if not legit() or not S.HumanDelay then return S.Delay end
    local remain
    if s.kind == "online" and s.clocks and s.myColor then
        local ok, ms = pcall(function() return s:clockFor(s.myColor, workspace:GetServerTimeNow()) end)
        if ok and tonumber(ms) then remain = ms / 1000 end
    end
    if not remain then
        return jitter(S.MinThink, math.max(S.MinThink, S.MaxThink * 0.3))
    end
    if S.Panic and remain <= S.PanicSec then return jitter(0.12, 0.35) end
    local inc = s.tc and tonumber(s.tc.inc) or 0
    local ply = #s.ucis
    local movesLeft = math.max(16, 42 - ply / 2)
    local t = (remain / movesLeft + inc * 0.75) * jitter(0.35, 1.55)
    if ply < 14 then t = t * 0.45 end
    local last = s.ucis[#s.ucis]
    local quick = legalCount == 1 or (type(last) == "string" and type(uci) == "string" and last:sub(3, 4) == uci:sub(3, 4))
    if quick then t = t * 0.35 end
    local cap = math.max(S.MinThink, math.min(S.MaxThink, remain * 0.2))
    return math.clamp(tonumber(t) or S.MinThink, S.MinThink, cap)
end

---------------------------------------------------------------- turn player
local moving = false
local missedRun = {}
local stats = { w = 0, l = 0, d = 0, puzzles = 0, eval = nil, best = nil, depth = 0 }
local function puzzleSol(s)
    local pz = s.pz
    if type(pz) ~= "table" or pz.live or type(pz.sol) ~= "table" then return nil end
    local u = pz.sol[pz.step]
    return type(u) == "string" and u or nil
end
local A = { key = nil, res = nil, session = nil, fails = {} }
local function playTurn(s, uci, res, fen, moves)
    if moving then return end
    moving = true
    local played, failed = false, false
    local key = A.key
    pcall(function()
        local a = App()
        local n0 = #s.ucis
        local function stale() return UNLOADED or not a or a.session ~= s or s.over or #s.ucis ~= n0 or not myTurn(s) end
        local puzzle = s.kind == "puzzle" or s.kind == "rush"
        local delay
        if puzzle then
            local pz = s.pz
            local t = os.clock()
            while pz and pz.busy and os.clock() - t < 4 do task.wait(0.05) end
            if not pz or pz.done or pz.wrong then return end
            uci = puzzleSol(s) or uci or (res and res.best)
            -- one human-looking slip per Sprint run in Legit
            local run = pz.run
            local token = run and run.token
            if legit() and s.kind == "rush" and token and not missedRun[token] and pz.step == 1 and math.random() < 0.03 then
                local legal = legalUcis(s)
                local wrong = {}
                for _, u in ipairs(legal) do if u ~= uci then table.insert(wrong, u) end end
                if #wrong > 0 then
                    missedRun[token] = true
                    uci = wrong[math.random(1, #wrong)]
                end
            end
            delay = S.PuzzleDelay > 0 and S.PuzzleDelay * jitter(0.6, 1.4) or S.Delay
        else
            uci = uci or chooseMove(s, fen, moves, res)
            delay = humanDelay(s, uci, #legalUcis(s))
        end
        if not uci then return end
        local elapsed = 0
        if s.kind == "online" and tonumber(s.turnStart) then
            elapsed = math.max(0, workspace:GetServerTimeNow() - s.turnStart)
        end
        local waitFor = math.max(0, delay - elapsed)
        local t = os.clock()
        while os.clock() - t < waitFor do
            if stale() then return end
            task.wait(0.05)
        end
        if stale() then return end
        played = playUci(s, uci)
        failed = not played
    end)
    moving = false
    -- a move that didn't go through gets re-searched (twice at most per position)
    if failed and key and A.key == key and not UNLOADED then
        A.fails[key] = (A.fails[key] or 0) + 1
        if A.fails[key] <= 2 then
            task.wait(0.3)
            if A.key == key then A.key = nil end
        end
    end
end

---------------------------------------------------------------- engine loop
local function engineTick()
    local a = App()
    if not a or not M.Bot then return end
    hookSearch()
    hookPromo()
    local s = a.session
    if not supported(s) or s.over then
        clearVisuals()
        A.key = nil
        return
    end
    local myGame = s.kind == "online" or s.kind == "bot"
    local puzzle = s.kind == "puzzle" or s.kind == "rush"
    local needMove = (myGame and (S.AutoMove or (s.kind == "bot" and S.BotFarm)))
        or (puzzle and (S.AutoSolve or (s.kind == "rush" and S.AutoSprint)))
    local viewOK = (myGame or S.Everywhere) and (S.BestArrow or S.ThreatArrow or S.EvalBar or S.StatsHUD)
    if not needMove and not viewOK then
        clearVisuals()
        A.key = nil
        return
    end
    local live = #s.ucis
    local ply = needMove and live or math.min(tonumber(s.viewPly) or live, live)
    local key = tostring(s) .. "#" .. live .. "#" .. ply
    if key == A.key then return end
    A.key = key
    A.res = nil
    local mine = ply == live and myTurn(s)
    local fen, moves = argsFor(s, ply)
    local v0 = s.viewPly

    -- known puzzle answer or book move: no search needed
    if needMove and mine then
        local quick = puzzle and puzzleSol(s) or (not puzzle and bookPick(s, moves))
        if quick then
            if S.BestArrow and viewOK then arrowFor(ARROW_BEST, quick, Color3.fromRGB(90, 200, 120)) end
            task.spawn(playTurn, s, quick, nil, fen, moves)
            return
        end
    end

    local budget = puzzle and S.PuzzleThink or S.Think
    if not mine then budget = math.min(budget, 0.6) end
    local depth = puzzle and math.min(30, S.Depth + 4) or S.Depth
    local function stale()
        return UNLOADED or a.session ~= s or #s.ucis ~= live or s.over or (not needMove and s.viewPly ~= v0)
    end
    local res = think(fen, moves, budget, depth, stale)
    if stale() then A.key = nil return end
    A.res, A.session = res, s
    stats.eval, stats.best, stats.depth = res and evalText(res) or "?", res and res.best or "-", res and res.depth or 0
    if viewOK and S.BestArrow and res then arrowFor(ARROW_BEST, res.best, Color3.fromRGB(90, 200, 120)) else setArrow(ARROW_BEST, nil) end
    if viewOK and S.EvalBar then showEval(res) end
    if viewOK and S.ThreatArrow and ply == live and not puzzle then
        local okT, threat = pcall(function()
            local e = s.engine
            if e:inCheck() then return nil end
            local parts = string.split(e:getFen(), " ")
            parts[2] = parts[2] == "w" and "b" or "w"
            parts[4] = "-"
            local r = analyse(table.concat(parts, " "), {}, 0.12, 5)
            return r and r.best
        end)
        arrowFor(ARROW_THREAT, okT and threat or nil, Color3.fromRGB(230, 80, 80))
    else
        setArrow(ARROW_THREAT, nil)
    end
    if needMove and mine and res then task.spawn(playTurn, s, nil, res, fen, moves) end
end
task.spawn(function()
    while not UNLOADED do
        task.wait(0.05)
        pcall(engineTick)
    end
end)
task.spawn(function()
    while not UNLOADED do
        task.wait(0.3)
        if S.EvalBar and lastEval then pcall(showEval, nil) elseif not S.EvalBar then hideEval() end
    end
end)

---------------------------------------------------------------- button clicker (for the game's own Next / Start buttons)
local function visibleChain(g)
    local p = g
    while p and p:IsA("GuiObject") do
        if not p.Visible then return false end
        if p:IsA("CanvasGroup") and p.GroupTransparency > 0.95 then return false end
        p = p.Parent
    end
    if p and p:IsA("LayerCollector") and not p.Enabled then return false end
    return true
end
local function activate(btn)
    if firesignal then
        if pcall(firesignal, btn.Activated) then return true end
    end
    if getconnections then
        local okC, list = pcall(getconnections, btn.Activated)
        if okC and type(list) == "table" and #list > 0 then
            for _, c in ipairs(list) do
                pcall(function() if c.Fire then c:Fire() elseif c.Function then c.Function() end end)
            end
            return true
        end
    end
    if VIM then
        local inset = Vector2.zero
        local sg = btn:FindFirstAncestorOfClass("ScreenGui")
        if sg and not sg.IgnoreGuiInset then inset = GuiService:GetGuiInset() end
        local p = btn.AbsolutePosition + btn.AbsoluteSize / 2 + inset
        pcall(function()
            VIM:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 0)
            task.wait(0.05)
            VIM:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 0)
        end)
        return true
    end
    return false
end
local function clickText(texts)
    local a = App()
    local root = (a and a.gui) or LocalPlayer:FindFirstChild("PlayerGui")
    if not root then return false end
    for _, d in ipairs(root:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and table.find(texts, d.Text) and visibleChain(d) then
            local btn = d:IsA("GuiButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
            if btn and btn.AbsoluteSize.X > 0 and visibleChain(btn) then return activate(btn) end
        end
    end
    return false
end

---------------------------------------------------------------- server events (challenges, draws, rematches, results)
local function onEvent(p)
    if UNLOADED or type(p) ~= "table" then return end
    local a = App()
    local s = a and a.session
    if p.type == "challenge" and S.AutoChallenge and p.id then
        task.wait(legit() and jitter(1, 2.5) or S.Delay)
        send({ type = "challengeResponse", accept = true, id = p.id })
        if a and a.modals and a.modals.challengeGone then pcall(a.modals.challengeGone, p.id) end
    elseif p.type == "drawOffer" and S.SmartDraw and s and s.id == p.id and A.session == s and A.res then
        local cp = cpOf(A.res) * (s.myColor or 1)
        local accept = cp <= -S.DrawAt * 100
        if accept or cp >= 100 then
            task.wait(legit() and jitter(1, 3) or S.Delay)
            if a.respondDraw then pcall(a.respondDraw, accept) else send({ type = "drawResponse", id = s.id, accept = accept }) end
        end
    elseif p.type == "rematchOffer" and S.AutoRematch and s and s.id == p.id then
        task.wait(legit() and jitter(1, 2.5) or S.Delay)
        if a.rematch then pcall(a.rematch) else send({ type = "rematch", id = p.id }) end
    elseif p.type == "gameEnd" and s and s.id == p.id and s.myColor then
        local r = p.result
        if r == "1/2-1/2" then stats.d = stats.d + 1
        elseif r == "1-0" or r == "0-1" then
            if (r == "1-0") == (s.myColor == 1) then stats.w = stats.w + 1 else stats.l = stats.l + 1 end
        end
    end
end
if Net.Event then Net.Event.OnClientEvent:Connect(function(p) task.spawn(pcall, onEvent, p) end) end

---------------------------------------------------------------- flow loop (queue, rematch, bots, puzzles, sprint)
local lastGame
local flow = { overKey = nil, overAt = 0, rematched = false, queueAt = 0, botAt = 0, nextAt = 0, sprintAt = 0,
    puzzleId = nil, puzzleSeen = 0, counted = {}, botOver = nil }
local function inLive(a)
    local ok, v = pcall(a.inLiveGame)
    return ok and v
end
local function queue(a)
    if os.clock() - flow.queueAt < 5 then return end
    flow.queueAt = os.clock()
    if a and a.startSearch then pcall(a.startSearch, S.TC) else send({ type = "queue", tc = S.TC }) end
end
local function flowTick()
    local a = App()
    if not a then
        if S.AutoQueue then queue(nil) end
        return
    end
    local s = a.session
    -- keep the last finished game for the review button
    if s and (s.kind == "online" or s.kind == "bot") and s.over and supported(s) and #s.ucis > 1 then
        if not lastGame or lastGame.ref ~= s then
            lastGame = { ref = s, startFen = s.startFen, ucis = table.clone(s.ucis), sans = table.clone(s.sans or {}), myColor = s.myColor }
            if s.kind == "bot" and s.result and s.myColor then
                if s.result == "1/2-1/2" then stats.d = stats.d + 1
                elseif (s.result == "1-0") == (s.myColor == 1) then stats.w = stats.w + 1 else stats.l = stats.l + 1 end
            end
        end
    end
    -- puzzles solved counter
    if s and s.kind == "puzzle" and type(s.pz) == "table" and s.pz.done and type(s.pz.data) == "table" and s.pz.data.id then
        local id = s.pz.data.id
        if not flow.counted[id] and not s.pz.missed then flow.counted[id] = true stats.puzzles = stats.puzzles + 1 end
    end

    -- online: rematch then queue
    if s and s.kind == "online" and s.over then
        local k = tostring(s)
        if k ~= flow.overKey then flow.overKey, flow.overAt, flow.rematched = k, os.clock(), false end
        if S.AutoRematch and not flow.rematched then
            flow.rematched = true
            task.wait(legit() and jitter(1.5, 3) or S.Delay)
            pcall(a.rematch)
        end
        local gap = S.AutoRematch and 8 or (legit() and 4 or 0.5)
        if S.AutoQueue and os.clock() - flow.overAt > gap then queue(a) end
        return
    end
    if S.AutoQueue and not inLive(a) and not a.searching and not a.joining then queue(a) end

    -- bot farm
    if S.BotFarm and not a.searching and not a.joining then
        if s and s.kind == "bot" and s.over then
            if flow.botOver ~= s then flow.botOver, flow.botAt = s, os.clock() end
            if os.clock() - flow.botAt >= S.FarmWait then
                local color = S.BotColor == "White" and "white" or (S.BotColor == "Black" and "black" or "random")
                flow.botAt = os.clock() + 3
                pcall(a.startBotGame, S.BotId, color)
            end
        elseif not inLive(a) and os.clock() - flow.botAt > 3 then
            flow.botAt = os.clock()
            local color = S.BotColor == "White" and "white" or (S.BotColor == "Black" and "black" or "random")
            pcall(a.startBotGame, S.BotId, color)
        end
    end

    -- auto next puzzle
    if S.AutoNext and not inLive(a) and os.clock() >= flow.nextAt then
        if not s or s.kind ~= "puzzle" then
            flow.nextAt = os.clock() + 4
            pcall(a.openPuzzles)
        else
            local pz = s.pz
            local id = type(pz) == "table" and type(pz.data) == "table" and pz.data.id
            if id ~= flow.puzzleId then flow.puzzleId, flow.puzzleSeen = id, os.clock() end
            local finished = s.over or (type(pz) == "table" and pz.done)
            local stuck = os.clock() - flow.puzzleSeen > 40
            if finished or stuck then
                flow.nextAt = os.clock() + (legit() and jitter(1.2, 2.5) or 0.6)
                task.wait(legit() and jitter(0.6, 1.4) or S.Delay)
                if not clickText({ "Next", "Next Puzzle" }) then
                    pcall(a.goHome)
                    task.wait(0.3)
                    pcall(a.openPuzzles)
                end
                flow.puzzleSeen = os.clock()
            end
        end
    end

    -- puzzle sprint
    if S.AutoSprint and not inLive(a) and os.clock() - flow.sprintAt > 5 then
        local running = s and s.kind == "rush" and not s.over
        if not running then
            flow.sprintAt = os.clock()
            pcall(a.openRush)
            task.wait(legit() and jitter(0.8, 1.6) or 0.6)
            clickText({ "Start", "Play Again" })
        end
    end
end
task.spawn(function()
    while not UNLOADED do
        task.wait(0.5)
        pcall(flowTick)
    end
end)

---------------------------------------------------------------- rewards
local function tokensNow()
    local a = App()
    if not a then return 0 end
    local t = type(a.tasks) == "table" and tonumber(a.tasks.tokens)
    if not t and type(a.profile) == "table" then t = tonumber(a.profile.tokens) end
    return t or 0
end
task.spawn(function()
    local backoff = 0
    while not UNLOADED do
        task.wait(legit() and 6 or 2)
        if S.AutoCrate and os.clock() >= backoff then
            pcall(function()
                if tokensNow() < CRATE_PRICE then
                    local r = request({ type = "tasks" })
                    if type(r) == "table" and App() then App().tasks = r end
                    if tokensNow() < CRATE_PRICE then backoff = os.clock() + 30 return end
                end
                local r = request({ type = "openCrate", crate = S.Crate })
                if type(r) == "table" and r.ok then
                    notify("Crate", "Opened a crate.", "Success")
                else
                    backoff = os.clock() + 30
                end
            end)
        end
    end
end)
local function levelOf(xp)
    xp = math.max(0, math.floor(tonumber(xp) or 0))
    local function total(n) local m = n - 1 return 25 * (m * (m + 1) / 2 + m) end
    local n = 1
    while total(n + 1) <= xp and n < 10000 do n = n + 1 end
    return n
end

---------------------------------------------------------------- local game review
local function reviewGame(box)
    local g = lastGame
    local a = App()
    local s = a and a.session
    if (not g) and s and supported(s) and #s.ucis > 1 then
        g = { startFen = s.startFen, ucis = table.clone(s.ucis), sans = table.clone(s.sans or {}), myColor = s.myColor }
    end
    if not g or #g.ucis < 2 then notify("Review", "Finish a game first.", "Warning") return end
    if not M.Bot then notify("Review", "The engine isn't available here.", "Error") return end
    local n = #g.ucis
    local scores = {}
    for i = 0, n do
        local mv = {}
        for j = 1, i do mv[j] = g.ucis[j] end
        local r = analyse(g.startFen, mv, S.ReviewTime, 14)
        scores[i] = r and cpOf(r) or (scores[i - 1] or 0)
        if i % 4 == 0 then pcall(function() box:SetDesc(string.format("Reviewing... %d/%d", i, n)) end) end
        task.wait()
        if UNLOADED then return end
    end
    local first = 1
    if type(g.startFen) == "string" and string.split(g.startFen, " ")[2] == "b" then first = -1 end
    local side = { [1] = { acc = 0, n = 0, b = 0, m = 0, i = 0, worst = nil, wl = 0 },
        [-1] = { acc = 0, n = 0, b = 0, m = 0, i = 0, worst = nil, wl = 0 } }
    for i = 1, n do
        local mover = (i % 2 == 1) and first or -first
        local before, after = scores[i - 1] * mover, scores[i] * mover
        local loss = math.max(0, before - after)
        local wb, wa = winPct(before), winPct(after)
        local acc = wa >= wb and 100 or math.clamp(103.1668 * math.exp(-0.04354 * (wb - wa)) - 3.1669, 0, 100)
        local t = side[mover]
        t.acc, t.n = t.acc + acc, t.n + 1
        if loss >= 300 then t.b = t.b + 1 elseif loss >= 120 then t.m = t.m + 1 elseif loss >= 60 then t.i = t.i + 1 end
        if loss > t.wl then
            local num = math.floor((i + (first == 1 and 1 or 2)) / 2)
            local mark = loss >= 300 and "??" or (loss >= 120 and "?" or "?!")
            t.wl = loss
            t.worst = string.format("%d%s %s%s (-%.1f)", num, mover == 1 and "." or "...", tostring(g.sans[i] or g.ucis[i]), mark, loss / 100)
        end
    end
    local function line(c, label)
        local t = side[c]
        local acc = t.n > 0 and t.acc / t.n or 0
        return string.format("%s: %.1f%%  |  %d blunders, %d mistakes, %d inaccuracies%s", label, acc, t.b, t.m, t.i,
            t.worst and ("\n   worst: " .. t.worst) or "")
    end
    local me = g.myColor
    local wl = me == 1 and "You (White)" or (me == -1 and "Opponent (White)" or "White")
    local bl = me == -1 and "You (Black)" or (me == 1 and "Opponent (Black)" or "Black")
    pcall(function() box:SetDesc(line(1, wl) .. "\n" .. line(-1, bl)) end)
end

---------------------------------------------------------------- staff detector
local function isStaff(plr)
    if ADMINS[plr.UserId] then return true end
    local ids = Chess and Chess:GetAttribute("ModIds")
    if type(ids) == "string" then
        for num in ids:gmatch("%d+") do if tonumber(num) == plr.UserId then return true end end
    end
    return false
end
local STOP_ON_STAFF = { "AutoMove", "BotFarm", "AutoSolve", "AutoSprint", "BestArrow", "ThreatArrow", "EvalBar" }
local function onStaff(plr)
    if not S.StaffDetect or UNLOADED or plr == LocalPlayer or not isStaff(plr) then return end
    for _, k in ipairs(STOP_ON_STAFF) do
        if S[k] then S[k] = false if toggles[k] then pcall(function() toggles[k]:Set(false) end) end end
    end
    clearVisuals()
    hideEval()
    notify("Staff", plr.Name .. " is staff. Engine stopped.", "Warning")
    if S.StaffLeave then
        task.wait(0.5)
        LocalPlayer:Kick("nzjk hub: a staff member joined the server.")
    end
end
Players.PlayerAdded:Connect(function(p) task.spawn(onStaff, p) end)
task.spawn(function() for _, p in ipairs(Players:GetPlayers()) do onStaff(p) end end)

---------------------------------------------------------------- anti afk
task.spawn(function()
    while not UNLOADED do
        task.wait(55)
        if S.AntiAFK and VIM then
            pcall(function()
                VIM:SendKeyEvent(true, Enum.KeyCode.F13, false, game)
                task.wait()
                VIM:SendKeyEvent(false, Enum.KeyCode.F13, false, game)
            end)
        end
    end
end)
LocalPlayer.Idled:Connect(function()
    if not S.AntiAFK or UNLOADED then return end
    pcall(function() VirtualUser:CaptureController() VirtualUser:ClickButton2(Vector2.new()) end)
end)

---------------------------------------------------------------- stats HUD
local hudGui, hudLabel
local function setHUD(on)
    if on and not hudGui then
        hudGui = Instance.new("ScreenGui")
        hudGui.Name = "NzjkRoChess_Stats"
        hudGui.ResetOnSpawn = false
        hudGui.Parent = guiParent
        hudLabel = Instance.new("TextLabel")
        hudLabel.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
        hudLabel.BackgroundTransparency = 0.35
        hudLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        hudLabel.Font = Enum.Font.GothamMedium
        hudLabel.TextSize = 13
        hudLabel.TextXAlignment = Enum.TextXAlignment.Left
        hudLabel.Size = UDim2.fromOffset(230, 118)
        hudLabel.Position = UDim2.new(1, -240, 0.3, 0)
        hudLabel.Parent = hudGui
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 8)
        pad.Parent = hudLabel
        Instance.new("UICorner", hudLabel).CornerRadius = UDim.new(0, 8)
    elseif not on and hudGui then
        hudGui:Destroy()
        hudGui, hudLabel = nil, nil
    end
end
onUnload(function() setHUD(false) end)
task.spawn(function()
    while not UNLOADED do
        task.wait(1)
        if hudLabel then
            pcall(function()
                local a = App()
                local prof = a and a.profile or {}
                local rt = type(prof.ratings) == "table" and prof.ratings[S.TC]
                local rating = type(rt) == "table" and (rt.r or rt.rating) or "?"
                hudLabel.Text = string.format("NZJK Stats\nEval: %s  (depth %s)\nBest: %s\nRecord: %dW %dL %dD\nPuzzles: %d\nTokens: %s  Level: %s\nRating (%s): %s",
                    tostring(stats.eval or "?"), tostring(stats.depth or 0), tostring(stats.best or "-"),
                    stats.w, stats.l, stats.d, stats.puzzles, tostring(tokensNow()),
                    prof.xp and tostring(levelOf(prof.xp)) or "?", S.TC, tostring(rating))
            end)
        end
    end
end)

---------------------------------------------------------------- servers
local function hop()
    local okH, res = pcall(function()
        return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
    end)
    for _, sv in ipairs(okH and res and res.data or {}) do
        if sv.id ~= game.JobId and sv.playing < sv.maxPlayers then
            pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, sv.id, LocalPlayer) end)
            return
        end
    end
    notify("Servers", "No other server found.", "Warning")
end

---------------------------------------------------------------- settings file / auto re-execute / debug
local lastSaved = nil
local function saveSettings()
    if not writefile then return end
    local snap, data
    if S.RememberSettings then
        local keys = {}
        for k in pairs(S) do table.insert(keys, k) end
        table.sort(keys)
        local parts = {}
        for _, k in ipairs(keys) do table.insert(parts, k .. "=" .. tostring(S[k])) end
        snap, data = table.concat(parts, ";"), S
    else
        snap, data = "off", { RememberSettings = false }
    end
    if snap == lastSaved then return end
    lastSaved = snap
    pcall(function() writefile(SETTINGS_FILE, HttpService:JSONEncode(data)) end)
end
task.spawn(function()
    while not UNLOADED do
        task.wait(1)
        if not UNLOADED then pcall(saveSettings) end
    end
end)

local reexecQueued = false
local function queueReexecute()
    local queueKey = tostring(game.PlaceId) .. ":" .. tostring(game.JobId)
    if genv.NZJK_QUEUED_JOB_ROCHESS == queueKey then
        reexecQueued = true
        return true
    end
    if reexecQueued then return true end
    local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if not q then
        notify("Auto Re-execute", "Your executor has no queue_on_teleport.", "Warning")
        return false
    end
    local loader
    if SCRIPT_URL ~= "" then
        loader = 'loadstring(game:HttpGet("' .. SCRIPT_URL .. '"))()'
    elseif SELF_SOURCE then
        local eq = "="
        while string.find(SELF_SOURCE, "]" .. eq .. "]", 1, true) do eq = eq .. "=" end
        loader = "local genv = getgenv and getgenv() or _G "
            .. "genv.NZJK_SRC_ROCHESS = [" .. eq .. "[\n" .. SELF_SOURCE .. "]" .. eq .. "] "
            .. "local f = loadstring(genv.NZJK_SRC_ROCHESS) if f then f() end"
    else
        notify("Auto Re-execute", "Run the hub from the wrapper file or set SCRIPT_URL.", "Warning")
        return false
    end
    local code = 'if not game:IsLoaded() then game.Loaded:Wait() end '
        .. 'if isfile and isfile("' .. REEXEC_FILE .. '") and readfile("' .. REEXEC_FILE .. '") == "0" then return end '
        .. loader
    local ok = pcall(q, code)
    if ok then
        reexecQueued = true
        genv.NZJK_QUEUED_JOB_ROCHESS = queueKey
    end
    return ok
end

local function supportText()
    return string.format("Game client: %s\nEngine: %s\nRemotes: %s\nMove input: %s\nButtons: %s",
        M.App and "Found" or "Missing (engine features off)",
        M.Bot and "Found" or "Missing",
        Net.Action and "Found" or "Waiting",
        VIM and "Yes" or "No input events",
        (firesignal and "firesignal") or (getconnections and "getconnections") or (VIM and "clicks") or "No")
end

local function debugReport()
    local L = {}
    local function add(s) table.insert(L, s) end
    add("PlaceId " .. tostring(game.PlaceId) .. "  JobId " .. tostring(game.JobId))
    add(supportText())
    pcall(function()
        local a = App()
        local s = a and a.session
        if s then
            add(string.format("Session: kind=%s over=%s plies=%s myColor=%s variant=%s supported=%s myTurn=%s",
                tostring(s.kind), tostring(s.over), tostring(type(s.ucis) == "table" and #s.ucis or "?"),
                tostring(s.myColor), tostring(s.variant), tostring(supported(s)), tostring(myTurn(s))))
        else
            add("Session: none")
        end
    end)
    add(string.format("Engine: eval=%s best=%s depth=%s   searchHook=%s promoHook=%s",
        tostring(stats.eval or "?"), tostring(stats.best or "-"), tostring(stats.depth or 0),
        tostring(hookedBot ~= nil), tostring(hookedBoard ~= nil)))
    add(string.format("Mode=%s Delay=%s Think=%s Depth=%s Accuracy=%s", tostring(S.Mode), tostring(S.Delay),
        tostring(S.Think), tostring(S.Depth), tostring(S.Accuracy)))
    local text = table.concat(L, "\n")
    print(text)
    local cb = setclipboard or toclipboard or (syn and syn.write_clipboard)
    if cb then pcall(cb, text) notify("Debug", "Debug info copied to the clipboard.", "Info")
    else notify("Debug", "Debug info printed to the console (F9).", "Info") end
end

---------------------------------------------------------------- UI (nzjk hub layout)
if UNLOADED then return end

local ACCENT = Color3.fromRGB(168, 255, 96)
local BG = Color3.fromRGB(24, 24, 28)
local TAB_BG = Color3.fromRGB(30, 30, 35)
local ROW_BG = Color3.fromRGB(30, 30, 35)
local BTN_BG = Color3.fromRGB(35, 35, 40)
local TEXT = Color3.fromRGB(255, 255, 255)
local SUB = Color3.fromRGB(160, 160, 165)
local FONT_BOLD = Enum.Font.GothamBold
local FONT = Enum.Font.Gotham
local FONT_MED = Enum.Font.GothamMedium
local TAB_COUNT = 6

for _, parent in ipairs({ guiParent, LocalPlayer:FindFirstChild("PlayerGui") }) do
    pcall(function()
        local old = parent:FindFirstChild("NzjkRoChessHub")
        if old then old:Destroy() end
    end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "NzjkRoChessHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
pcall(function() ScreenGui.Parent = guiParent end)
if not ScreenGui.Parent then ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
onUnload(function() pcall(function() ScreenGui:Destroy() end) end)

local Toast = Instance.new("TextLabel")
Toast.AnchorPoint = Vector2.new(0.5, 1)
Toast.Position = UDim2.new(0.5, 0, 1, -24)
Toast.Size = UDim2.fromOffset(440, 38)
Toast.BackgroundColor3 = BG
Toast.BackgroundTransparency = 1
Toast.TextTransparency = 1
Toast.TextColor3 = TEXT
Toast.Font = FONT_MED
Toast.TextSize = 13
Toast.TextWrapped = true
Toast.Text = ""
Toast.ZIndex = 10
Toast.Parent = ScreenGui
Instance.new("UICorner", Toast).CornerRadius = UDim.new(0, 8)
local toastId = 0
local function toast(text)
    toastId = toastId + 1
    local id = toastId
    Toast.Text = text
    Toast.BackgroundTransparency = 0.1
    Toast.TextTransparency = 0
    task.delay(3, function()
        if id ~= toastId or UNLOADED then return end
        TweenService:Create(Toast, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
    end)
end
notifyFn = function(t, c) toast((c and c ~= "") and (t .. ": " .. c) or tostring(t)) end

local Main = Instance.new("Frame")
Main.Size = UDim2.fromOffset(600, 420)
Main.Position = UDim2.new(0.5, -300, 0.5, -210)
Main.BackgroundColor3 = BG
Main.BorderSizePixel = 0
Main.Active = true
Main.Draggable = true
Main.ClipsDescendants = true
Main.Parent = ScreenGui
Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 12)
local stroke = Instance.new("UIStroke", Main)
stroke.Color = Color3.fromRGB(50, 50, 55)
stroke.Thickness = 1.5

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 90)
TopBar.BackgroundTransparency = 1
TopBar.Parent = Main

local Title = Instance.new("TextLabel")
Title.Size = UDim2.fromOffset(190, 40)
Title.Position = UDim2.fromOffset(20, 11)
Title.BackgroundTransparency = 1
Title.Text = "nzjk hub"
Title.TextColor3 = ACCENT
Title.Font = FONT_BOLD
Title.TextSize = 18
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local StatLbl = Instance.new("TextLabel")
StatLbl.Size = UDim2.fromOffset(290, 40)
StatLbl.Position = UDim2.fromOffset(215, 11)
StatLbl.BackgroundTransparency = 1
StatLbl.Text = ""
StatLbl.TextColor3 = SUB
StatLbl.Font = FONT
StatLbl.TextSize = 12
StatLbl.TextXAlignment = Enum.TextXAlignment.Left
StatLbl.TextTruncate = Enum.TextTruncate.AtEnd
StatLbl.Parent = TopBar

local unload
local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.fromOffset(32, 32)
CloseBtn.Position = UDim2.new(1, -45, 0, 15)
CloseBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(220, 80, 80)
CloseBtn.TextSize = 22
CloseBtn.Font = FONT_BOLD
CloseBtn.Parent = TopBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)
CloseBtn.MouseButton1Click:Connect(function() if unload then unload() end end)

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.fromOffset(32, 32)
MinBtn.Position = UDim2.new(1, -85, 0, 15)
MinBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
MinBtn.TextSize = 22
MinBtn.Font = FONT_BOLD
MinBtn.Parent = TopBar
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 8)

local TabContainer = Instance.new("Frame")
TabContainer.Size = UDim2.new(1, 0, 0, 34)
TabContainer.Position = UDim2.fromOffset(0, 60)
TabContainer.BackgroundTransparency = 1
TabContainer.Parent = TopBar

local tabPadding = Instance.new("UIPadding")
tabPadding.PaddingLeft = UDim.new(0, 15)
tabPadding.PaddingRight = UDim.new(0, 15)
tabPadding.Parent = TabContainer

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 8)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
tabLayout.Parent = TabContainer

local Divider = Instance.new("Frame")
Divider.Size = UDim2.new(1, -30, 0, 2)
Divider.Position = UDim2.fromOffset(15, 105)
Divider.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
Divider.BorderSizePixel = 0
Divider.Parent = Main

local Content = Instance.new("Frame")
Content.Size = UDim2.new(1, -30, 1, -125)
Content.Position = UDim2.fromOffset(15, 115)
Content.BackgroundTransparency = 1
Content.Parent = Main

local tabs, tabCount, activeTab = {}, 0, nil
local function switchTab(name)
    if activeTab == name then return end
    activeTab = name
    for tName, data in pairs(tabs) do
        data.btn.BackgroundColor3 = TAB_BG
        data.btn.TextColor3 = SUB
        data.btn.Font = FONT
        data.frame.Visible = (tName == name)
    end
    local active = tabs[name]
    active.btn.BackgroundColor3 = ACCENT
    active.btn.TextColor3 = Color3.new(0, 0, 0)
    active.btn.Font = FONT_BOLD
end

local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    Main.Size = minimized and UDim2.fromOffset(600, 60) or UDim2.fromOffset(600, 420)
    MinBtn.Text = minimized and "+" or "-"
    TabContainer.Visible = not minimized
    Divider.Visible = not minimized
    Content.Visible = not minimized
end)

local orderOf = {}
local function nextOrder(parent)
    orderOf[parent] = (orderOf[parent] or 0) + 1
    return orderOf[parent]
end

local function addTab(name)
    tabCount = tabCount + 1
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1 / TAB_COUNT, -7, 0, 34)
    btn.BackgroundColor3 = TAB_BG
    btn.Text = name
    btn.TextColor3 = SUB
    btn.Font = FONT_MED
    btn.TextSize = 13
    btn.AutoButtonColor = false
    btn.LayoutOrder = tabCount
    btn.Parent = TabContainer
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 2
    scroll.ScrollBarImageColor3 = ACCENT
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Visible = false
    scroll.Parent = Content

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 10)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    tabs[name] = { btn = btn, frame = scroll }
    btn.MouseButton1Click:Connect(function() switchTab(name) end)
    return scroll
end

local function addHeader(parent, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 30)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = TEXT
    lbl.Font = FONT_BOLD
    lbl.TextSize = 20
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.LayoutOrder = nextOrder(parent)
    lbl.Parent = parent
end

local function addSection(parent, title)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 25)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.TextColor3 = SUB
    lbl.Font = FONT_MED
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.LayoutOrder = nextOrder(parent)
    lbl.Parent = parent
end

-- toggle row. toggles[flag]:Set(value, silent) changes it from code (silent = don't run the callback)
local function addToggle(parent, flag, title, desc, callback)
    local bg = Instance.new("TextButton")
    bg.Size = UDim2.new(1, -5, 0, 45)
    bg.BackgroundColor3 = ROW_BG
    bg.Text = ""
    bg.AutoButtonColor = false
    bg.LayoutOrder = nextOrder(parent)
    bg.Parent = parent
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -80, 1, 0)
    lbl.Position = UDim2.fromOffset(15, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = (desc and desc ~= "") and (title .. "  -  " .. desc) or title
    lbl.TextColor3 = TEXT
    lbl.Font = FONT_MED
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = bg

    local stateInd = Instance.new("Frame")
    stateInd.Size = UDim2.fromOffset(40, 20)
    stateInd.Position = UDim2.new(1, -55, 0.5, -10)
    stateInd.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
    stateInd.Parent = bg
    Instance.new("UICorner", stateInd).CornerRadius = UDim.new(1, 0)

    local indThumb = Instance.new("Frame")
    indThumb.Size = UDim2.fromOffset(16, 16)
    indThumb.Position = UDim2.fromOffset(2, 2)
    indThumb.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
    indThumb.Parent = stateInd
    Instance.new("UICorner", indThumb).CornerRadius = UDim.new(1, 0)

    local state = S[flag] and true or false
    local function paint(on)
        TweenService:Create(stateInd, TweenInfo.new(0.12), {
            BackgroundColor3 = on and ACCENT or Color3.fromRGB(50, 50, 55),
        }):Play()
        TweenService:Create(indThumb, TweenInfo.new(0.12), {
            BackgroundColor3 = on and Color3.new(1, 1, 1) or Color3.fromRGB(150, 150, 150),
            Position = on and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2),
        }):Play()
    end
    paint(state)

    local function set(v, silent)
        state = v and true or false
        S[flag] = state
        paint(state)
        if callback and not silent then task.spawn(function() pcall(callback, state) end) end
    end
    bg.MouseButton1Click:Connect(function() set(not state) end)

    local obj = { Frame = bg }
    function obj:Set(v, silent) set(v, silent) end
    toggles[flag] = obj
    return obj
end

local function hoverable(btn, lbl, extra)
    btn.MouseEnter:Connect(function()
        btn.BackgroundColor3 = ACCENT
        lbl.TextColor3 = Color3.new(0, 0, 0)
        if extra then extra.TextColor3 = Color3.new(0, 0, 0) end
    end)
    btn.MouseLeave:Connect(function()
        btn.BackgroundColor3 = BTN_BG
        lbl.TextColor3 = TEXT
        if extra then extra.TextColor3 = ACCENT end
    end)
end

local function addButton(parent, title, desc, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -5, 0, 45)
    btn.BackgroundColor3 = BTN_BG
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = nextOrder(parent)
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -30, 1, 0)
    lbl.Position = UDim2.fromOffset(15, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = desc and (title .. "  |  " .. desc) or title
    lbl.TextColor3 = TEXT
    lbl.Font = FONT_MED
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = btn

    hoverable(btn, lbl)
    btn.MouseButton1Click:Connect(function() task.spawn(function() pcall(callback) end) end)
    return btn
end

-- cycle row (click to step through the options). Used for every value that was a slider or dropdown.
-- cycles[flag]:Set(value, silent) changes it from code. Saved values that aren't in the list are shown
-- as the nearest option but left untouched until you click.
local function addCycle(parent, flag, title, options, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -5, 0, 45)
    btn.BackgroundColor3 = BTN_BG
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.LayoutOrder = nextOrder(parent)
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0.55, 0, 1, 0)
    lbl.Position = UDim2.fromOffset(15, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.TextColor3 = TEXT
    lbl.Font = FONT_MED
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.Parent = btn

    local val = Instance.new("TextLabel")
    val.Size = UDim2.new(0.45, -30, 1, 0)
    val.Position = UDim2.new(0.55, 0, 0, 0)
    val.BackgroundTransparency = 1
    val.TextColor3 = ACCENT
    val.Font = FONT_BOLD
    val.TextSize = 13
    val.TextXAlignment = Enum.TextXAlignment.Right
    val.TextTruncate = Enum.TextTruncate.AtEnd
    val.Parent = btn

    local function indexOf(v)
        for i, o in ipairs(options) do if o.value == v then return i end end
        if type(v) == "number" then
            local best, bd
            for i, o in ipairs(options) do
                if type(o.value) == "number" then
                    local d = math.abs(o.value - v)
                    if not bd or d < bd then best, bd = i, d end
                end
            end
            return best, true
        end
        return nil
    end
    local idx = indexOf(S[flag])
    if not idx then
        idx = 1
        S[flag] = options[1].value
    end
    local function show() val.Text = options[idx].label .. "  >" end
    show()

    local function set(v, silent)
        idx = indexOf(v) or 1
        S[flag] = options[idx].value
        show()
        if callback and not silent then task.spawn(function() pcall(callback, S[flag]) end) end
    end

    hoverable(btn, lbl, val)
    btn.MouseButton1Click:Connect(function()
        idx = idx % #options + 1
        S[flag] = options[idx].value
        show()
        if callback then task.spawn(function() pcall(callback, S[flag]) end) end
    end)

    local obj = { Button = btn }
    function obj:Set(v, silent) set(v, silent) end
    cycles[flag] = obj
    return obj
end

-- read-only text box (replaces the old Paragraph). obj:SetDesc(text) changes the body.
local function addInfo(parent, title, text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -5, 0, 0)
    lbl.AutomaticSize = Enum.AutomaticSize.Y
    lbl.BackgroundColor3 = ROW_BG
    lbl.TextColor3 = SUB
    lbl.Font = FONT
    lbl.TextSize = 12
    lbl.TextWrapped = true
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextYAlignment = Enum.TextYAlignment.Top
    lbl.LayoutOrder = nextOrder(parent)
    lbl.Parent = parent
    Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 8)
    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 10)
    pad.PaddingBottom = UDim.new(0, 10)
    pad.PaddingLeft = UDim.new(0, 15)
    pad.PaddingRight = UDim.new(0, 15)
    pad.Parent = lbl
    local obj = {}
    function obj:SetDesc(t) lbl.Text = title .. "\n" .. tostring(t) end
    obj:SetDesc(text)
    return obj
end

-- text input row, callback runs when the box loses focus
local function addInput(parent, title, placeholder, callback)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -5, 0, 45)
    row.BackgroundColor3 = ROW_BG
    row.LayoutOrder = nextOrder(parent)
    row.Parent = parent
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0.5, 0, 1, 0)
    lbl.Position = UDim2.fromOffset(15, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = title
    lbl.TextColor3 = TEXT
    lbl.Font = FONT_MED
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local box = Instance.new("TextBox")
    box.AnchorPoint = Vector2.new(1, 0.5)
    box.Position = UDim2.new(1, -10, 0.5, 0)
    box.Size = UDim2.new(0.4, 0, 0, 29)
    box.BackgroundColor3 = BG
    box.BorderSizePixel = 0
    box.Text = ""
    box.PlaceholderText = placeholder or ""
    box.PlaceholderColor3 = SUB
    box.TextColor3 = ACCENT
    box.Font = FONT_MED
    box.TextSize = 13
    box.ClearTextOnFocus = false
    box.Parent = row
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
    box.FocusLost:Connect(function()
        if callback then task.spawn(function() pcall(callback, box.Text) end) end
    end)
    return box
end

---------------------------------------------------------------- shared UI logic (mode presets, exclusive toggles, panic, unload)
local modeBox
local function modeText(mode)
    return mode == "Blatant" and "Blatant: instant best moves every time."
        or "Legit: human timing, mostly top moves."
end
local function applyMode(mode)
    local p = PRESETS[mode]
    if not p then return end
    S.Mode = mode
    for k, v in pairs(p) do
        S[k] = v
        if cycles[k] then pcall(function() cycles[k]:Set(v, true) end)
        elseif toggles[k] then pcall(function() toggles[k]:Set(v, true) end) end
    end
    if modeBox then pcall(function() modeBox:SetDesc(modeText(mode)) end) end
    notify("Mode", mode .. " applied.", mode == "Legit" and "Success" or "Warning")
end

local EXCL = { "AutoQueue", "BotFarm", "AutoNext", "AutoSprint" }
local function exclusive(k)
    for _, o in ipairs(EXCL) do
        if o ~= k and S[o] then
            S[o] = false
            if toggles[o] then pcall(function() toggles[o]:Set(false) end) end
        end
    end
end
local function modeToggle(parent, k, title, desc)
    return addToggle(parent, k, title, desc, function(v) if v then exclusive(k) end end)
end

local KEEP = { Notifs = true, AntiAFK = true, Book = true, AutoQueen = true, Panic = true, StaffDetect = true,
    HumanDelay = true, StaffLeave = true, RememberSettings = true, AutoReexec = true }
local function panic(quiet)
    for k, v in pairs(S) do
        if type(v) == "boolean" and v and not KEEP[k] and toggles[k] then
            S[k] = false
            pcall(function() toggles[k]:Set(false) end)
        end
    end
    clearVisuals()
    hideEval()
    setHUD(false)
    if not quiet then notify("Panic", "Everything is off.", "Warning") end
end

unload = function()
    if UNLOADED then return end
    pcall(panic, true)
    pcall(function() if writefile then writefile(REEXEC_FILE, "0") end end) -- don't re-run after a manual unload
    shutdown()
end

UserInputService.InputBegan:Connect(function(input, gp)
    if UNLOADED or gp then return end
    if input.KeyCode == Enum.KeyCode.RightShift then Main.Visible = not Main.Visible end
end)

---------------------------------------------------------------- option lists (cycle buttons replace the sliders)
local function numOpts(list, suffix)
    local out = {}
    for _, v in ipairs(list) do table.insert(out, { label = tostring(v) .. (suffix or ""), value = v }) end
    return out
end
local OPT = {
    Delay = numOpts({ 0, 0.05, 0.1, 0.25, 0.5, 1, 2 }, "s"),
    Think = numOpts({ 0.2, 0.5, 1, 1.5, 2, 3, 6 }, "s"),
    Depth = numOpts({ 6, 10, 14, 18, 22, 26, 30 }),
    MinThink = numOpts({ 0, 0.3, 0.8, 1.5, 3, 5 }, "s"),
    MaxThink = numOpts({ 3, 6, 12, 20, 40 }, "s"),
    Accuracy = numOpts({ 50, 60, 70, 80, 85, 90, 95, 100 }, "%"),
    MaxLoss = numOpts({ 30, 50, 70, 100, 150 }, " cp"),
    PanicSec = numOpts({ 5, 10, 20, 30, 60 }, "s"),
    DrawAt = numOpts({ 0.5, 1, 1.5, 2, 3, 5, 9 }, " pawns"),
    ReviewTime = numOpts({ 0.05, 0.15, 0.3, 0.6, 1 }, "s"),
    PuzzleDelay = numOpts({ 0, 0.5, 1, 2.5, 5, 10 }, "s"),
    PuzzleThink = numOpts({ 0.3, 0.7, 1.5, 3, 6 }, "s"),
    FarmWait = numOpts({ 0, 0.5, 1, 2, 4, 8, 15 }, "s"),
}
local TC_OPTS, BOT_OPTS, CRATE_OPTS = {}, {}, {}
for _, tc in ipairs(TCS) do table.insert(TC_OPTS, { label = tc, value = tc }) end
for _, b in ipairs(BOTS) do table.insert(BOT_OPTS, { label = b[2], value = b[1] }) end
for _, c in ipairs(CRATES) do table.insert(CRATE_OPTS, { label = c[2], value = c[1] }) end
local COLOR_OPTS = {
    { label = "White", value = "White" }, { label = "Black", value = "Black" }, { label = "Random", value = "Random" },
}
local MODE_OPTS = { { label = "Legit", value = "Legit" }, { label = "Blatant", value = "Blatant" } }

---------------------------------------------------------------- tabs
-- Engine
local f_en = addTab("Engine")
addHeader(f_en, "Engine")
addSection(f_en, "Mode")
addCycle(f_en, "Mode", "Mode", MODE_OPTS, applyMode)
addCycle(f_en, "Delay", "Action Delay", OPT.Delay)
modeBox = addInfo(f_en, "Current Mode", modeText(S.Mode))
addSection(f_en, "Engine")
addToggle(f_en, "AutoMove", "Auto Move", "Plays the best move for you")
addCycle(f_en, "Think", "Think Time", OPT.Think)
addCycle(f_en, "Depth", "Max Depth", OPT.Depth)
addToggle(f_en, "Book", "Opening Book", "Instant natural moves in the opening")
addToggle(f_en, "AutoQueen", "Auto Promote", "Always promotes to a queen")
addSection(f_en, "Human Play")
addToggle(f_en, "HumanDelay", "Human Timing", "Thinks like a human on the clock")
addCycle(f_en, "MinThink", "Min Think", OPT.MinThink)
addCycle(f_en, "MaxThink", "Max Think", OPT.MaxThink)
addCycle(f_en, "Accuracy", "Accuracy", OPT.Accuracy)
addCycle(f_en, "MaxLoss", "Second-Best Limit", OPT.MaxLoss)
addToggle(f_en, "Panic", "Clock Panic", "Moves instantly when time is low")
addCycle(f_en, "PanicSec", "Panic Seconds", OPT.PanicSec)
addInfo(f_en, "Tip", "Keep Roblox focused during your games.")
addSection(f_en, "Visuals")
addToggle(f_en, "BestArrow", "Best Move Arrow", "Draws the engine's move", function(v) if not v then setArrow(ARROW_BEST, nil) end end)
addToggle(f_en, "ThreatArrow", "Threat Arrow", "Shows what your opponent threatens", function(v) if not v then setArrow(ARROW_THREAT, nil) end end)
addToggle(f_en, "EvalBar", "Eval Bar", "Who's winning and by how much", function(v) if not v then hideEval() end end)
addToggle(f_en, "Everywhere", "Engine Everywhere", "Also in puzzles, spectating, analysis")

-- Games
local f_gm = addTab("Games")
addHeader(f_gm, "Games")
addSection(f_gm, "Matchmaking")
modeToggle(f_gm, "AutoQueue", "Auto Queue", "Joins rated games back to back")
addCycle(f_gm, "TC", "Time Control", TC_OPTS)
addToggle(f_gm, "AutoRematch", "Auto Rematch", "Asks for and accepts rematches")
addToggle(f_gm, "AutoChallenge", "Auto Accept Challenges", "Accepts every challenge")
addToggle(f_gm, "SmartDraw", "Smart Draws", "Takes draws losing, refuses winning")
addCycle(f_gm, "DrawAt", "Accept Draw Below", OPT.DrawAt)
addSection(f_gm, "Review")
addCycle(f_gm, "ReviewTime", "Review Time", OPT.ReviewTime)
local reviewBox
addButton(f_gm, "Review Last Game", "Accuracy, blunders and mistakes, free", function() reviewGame(reviewBox) end)
reviewBox = addInfo(f_gm, "Review", "Finish a game, then press Review.")

-- Puzzles
local f_pz = addTab("Puzzles")
addHeader(f_pz, "Puzzles")
addSection(f_pz, "Puzzles")
addToggle(f_pz, "AutoSolve", "Auto Solve Puzzles", "Plays every puzzle move for you")
modeToggle(f_pz, "AutoNext", "Auto Next Puzzle", "Opens the next puzzle when done")
addCycle(f_pz, "PuzzleDelay", "Puzzle Delay", OPT.PuzzleDelay)
addCycle(f_pz, "PuzzleThink", "Puzzle Think Time", OPT.PuzzleThink)
addSection(f_pz, "Sprint")
modeToggle(f_pz, "AutoSprint", "Auto Puzzle Sprint", "Starts and solves Sprint runs")
addInfo(f_pz, "Sprint Mode", "Uses the mode picked in Sprint.")

-- Bots
local f_bo = addTab("Bots")
addHeader(f_bo, "Bots")
addSection(f_bo, "Bot Farm")
modeToggle(f_bo, "BotFarm", "Bot Farm", "Beats bots over and over")
addCycle(f_bo, "BotId", "Bot", BOT_OPTS)
addCycle(f_bo, "BotColor", "Play As", COLOR_OPTS)
addCycle(f_bo, "FarmWait", "Farm Wait", OPT.FarmWait)

-- Rewards
local f_rw = addTab("Rewards")
addHeader(f_rw, "Rewards")
addSection(f_rw, "Crates")
addToggle(f_rw, "AutoCrate", "Auto Open Crates", "Opens a crate whenever you can")
addCycle(f_rw, "Crate", "Crate", CRATE_OPTS)
addSection(f_rw, "Codes")
local codeText = ""
addInput(f_rw, "Code", "CODE", function(v) codeText = tostring(v) end)
addButton(f_rw, "Redeem Code", "Redeems the code you typed", function()
    if codeText == "" then return end
    local r = request({ type = "redeemCode", code = codeText })
    if type(r) == "table" and r.ok then
        notify("Code", "Redeemed " .. tostring(r.code or codeText) .. "!", "Success")
    else
        notify("Code", type(r) == "table" and tostring(r.reason or r.msg or "Didn't work.") or "No answer.", "Warning")
    end
end)
addSection(f_rw, "Learn")
addButton(f_rw, "Complete All Lessons", "Marks every Learn lesson as done", function()
    notify("Learn", "Marking " .. #LESSONS .. " lessons...", "Info")
    for _, id in ipairs(LESSONS) do
        if UNLOADED then return end
        request({ type = "learnDone", id = id })
        task.wait(pace(0.15))
    end
    notify("Learn", "All lessons marked done.", "Success")
end)

-- Settings
local f_st = addTab("Settings")
addHeader(f_st, "Settings")
addSection(f_st, "View")
addToggle(f_st, "StatsHUD", "Stats HUD", "Eval, record and tokens on screen", function(v) setHUD(v) end)
addSection(f_st, "Safety")
addToggle(f_st, "StaffDetect", "Staff Detector", "Warns you and stops the engine")
addToggle(f_st, "StaffLeave", "Leave On Staff", "Leaves the server when staff join")
addSection(f_st, "Script")
addToggle(f_st, "RememberSettings", "Remember Settings", "Keeps everything you had on after you leave or hop", function(on)
    if on and not (writefile and readfile) then
        notify("Remember Settings", "Your executor can't save files.", "Warning")
        return
    end
    lastSaved = nil
    saveSettings()
    notify("Remember Settings", on and "Settings will be remembered." or "Settings are no longer remembered.", "Info")
end)
addToggle(f_st, "AutoReexec", "Auto Re-execute", "Runs the hub again after you hop or teleport", function(on)
    pcall(function() if writefile then writefile(REEXEC_FILE, on and "1" or "0") end end)
    if on then queueReexecute() end
end)
addToggle(f_st, "AntiAFK", "Anti AFK", "Stops the idle kick")
addToggle(f_st, "Notifs", "Notifications", "Shows the script's pop-ups")
addSection(f_st, "Tools")
addButton(f_st, "Panic", "Turns every feature off", function() panic() end)
addButton(f_st, "Copy Debug Info", "Send me this if something doesn't work", debugReport)
addButton(f_st, "Hide Menu", "Right Shift also toggles it", function() Main.Visible = false end)
addButton(f_st, "Rejoin Server", nil, function()
    pcall(saveSettings)
    TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
end)
addButton(f_st, "Server Hop", "Joins a different server", function() pcall(saveSettings) hop() end)
addButton(f_st, "Unload UI", "Stops everything and closes the menu", function() unload() end)
addSection(f_st, "Your executor")
local supBox = addInfo(f_st, "Support", supportText())
task.spawn(function()
    while not UNLOADED do
        task.wait(5)
        bindNet()
        pcall(function() supBox:SetDesc(supportText()) end)
    end
end)

-- live counters in the header
task.spawn(function()
    while not UNLOADED do
        StatLbl.Text = string.format("Eval %s  |  Best %s  |  %dW %dL %dD",
            tostring(stats.eval or "-"), tostring(stats.best or "-"), stats.w, stats.l, stats.d)
        task.wait(0.5)
    end
end)

if S.StatsHUD then setHUD(true) end
if S.AutoReexec then task.spawn(queueReexecute) end

switchTab("Engine")
if not M.App or not M.Bot then
    notify("nzjk hub", "Engine features need getgc or require. Queue, rewards and codes still work.", "Warning")
end
notify("nzjk hub", "Loaded in " .. tostring(S.Mode) .. " mode. Right Shift hides the menu.", "Success")
]=]
genv.NZJK_SRC_ROCHESS = SRC
local fn, err = loadstring(SRC)
if not fn then warn("nzjk hub failed to load: " .. tostring(err)) return end
fn()


