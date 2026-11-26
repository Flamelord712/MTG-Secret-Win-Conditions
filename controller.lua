-- Commander Secret Win Conditions | controller v1.0.0
-- Paste onto one generic TTS object. Central shared buttons; private player UI.
-- GitHub repository must be public for raw.githubusercontent.com access.
local DATABASE_URL = 'https://raw.githubusercontent.com/Flamelord712/MTG-Secret-Win-Conditions/main/conditions.json'
local VERSION = '1.0.0'
local POOL, CACHE, SNAPSHOT = {}, nil, nil
local STATE = { mode='random', players={}, offered={}, reserved={}, game=false, turn=0, startCount=0 }
local loadPending = false
local windows = {}

local function tell(c, msg)
    if c and c ~= '' then printToColor('[Secret Wins] '..msg, c, {0.9,0.77,0.48}) else print('[Secret Wins] '..msg) end
end
local function messageAll(msg) broadcastToAll('[Secret Wins] '..msg, {0.9,0.77,0.48}) end
local function isHost(player)
    return player and (player.host or player.admin)
end
local function pid(color)
    local p = Player[color]
    if not p or not p.seated then return nil end
    local sid = tostring(p.steam_id or '')
    if sid == '' or sid == '0' then return 'seat:'..color end
    return sid
end
local function validate(data)
    if type(data)~='table' or type(data.conditions)~='table' then return nil end
    local ids, valid = {}, {}
    for _,v in ipairs(data.conditions) do
        if type(v)~='table' or type(v.id)~='number' or type(v.name)~='string'
          or type(v.description)~='string' or type(v.tracking)~='string'
          or ids[v.id] or #v.name>150 or #v.description>600 then return nil end
        ids[v.id]=true
        if v.enabled ~= false then table.insert(valid, v) end
    end
    if #valid < 3 then return nil end
    return valid
end
local function refreshDb(force)
    if loadPending or STATE.game then return end
    loadPending = true
    WebRequest.get(DATABASE_URL, function(req)
        loadPending = false
        if req.is_error then
            POOL = CACHE and validate(CACHE) or {}
            tell(nil, 'GitHub unavailable; using '..#POOL..' saved objectives.')
            return
        end
        local ok, obj = pcall(JSON.decode, req.text)
        local loaded = ok and validate(obj) or nil
        if not loaded then
            POOL = CACHE and validate(CACHE) or {}
            tell(nil,'Invalid remote database; using '..#POOL..' saved objectives.')
            return
        end
        POOL, CACHE = loaded, obj
        tell(nil, 'Loaded '..#POOL..' objectives from GitHub (database '..tostring(obj.version)..').')
    end)
end

local function seated()
    local result={}
    for _,color in ipairs(getSeatedPlayers()) do
        if pid(color) then table.insert(result,color) end
    end
    return result
end
local function playerFor(color)
    local id=pid(color)
    if id and STATE.players[id] then return STATE.players[id],id end
    return nil,id
end
local function eligible()
    local list, used = {}, {}
    for _,o in pairs(STATE.players) do if o.id then used[o.id]=true end end
    for _,offered in pairs(STATE.offered) do
        for _,id in ipairs(offered) do used[id]=true end
    end
    local count=STATE.startCount
    for _,v in ipairs(SNAPSHOT or POOL) do
        if not used[v.id] and count >= (v.minimumPlayers or 2) and v.id ~= 100 then
            table.insert(list,v)
        end
    end
    return list
end
local function pick(n)
    local pool=eligible()
    if #pool<n then return nil end
    local ids={}
    for i=1,n do
        local j=math.random(#pool)
        table.insert(ids,pool[j].id)
        table.remove(pool,j)
    end
    return ids
end
local function condition(id)
    for _,v in ipairs(SNAPSHOT or POOL) do if v.id==id then return v end end
end
local function xmlEscape(s)
    return tostring(s or ''):gsub('&','&amp;'):gsub('<','&lt;'):gsub('>','&gt;'):gsub('"','&quot;'):gsub("'",'&apos;')
end
local function renderWindows()
    local out={}
    for _,xml in pairs(windows) do table.insert(out,xml) end
    self.UI.setXml('<Panel id="sw_root">'..table.concat(out)..'</Panel>')
end
local function closeWindow(color)
    windows[color]=nil
    renderWindows()
end
local function openWindow(color)
    local p, id=playerFor(color)
    if not id or not STATE.game then tell(color, 'No game has been started.'); return end
    local offer=STATE.offered[id]
    local parts={}
    table.insert(parts,'<Panel id="sw_'..color..'" visibility="'..color..'" width="525" height="570" color="#1c1c21" rectAlignment="MiddleCenter" allowDragging="true">')
    table.insert(parts,'<VerticalLayout padding="18 18 18 18" spacing="9" childForceExpandHeight="false">')
    table.insert(parts,'<Text text="COMMANDER SECRET WIN CONDITIONS" fontSize="22" color="#e4c68b" preferredHeight="38"/>')
    table.insert(parts,'<Text text="Private objective – only you should see this window" fontSize="14" color="#ffffff" preferredHeight="24"/>')
    if offer and not p then
        table.insert(parts,'<Text text="Choose exactly one objective; no rerolls in this mode." fontSize="16" color="#e4c68b" preferredHeight="40"/>')
        for i,k in ipairs(offer) do
            local v=condition(k)
            if v then
                table.insert(parts,'<Text text="'..xmlEscape('#'..k..' - '..v.name..': '..v.description)..'" fontSize="16" color="#ffffff" preferredHeight="82"/>')
                table.insert(parts,'<Button id="sw_pick_'..i..'" onClick="swChoice" text="SELECT '..i..'" fontSize="15" preferredHeight="34"/>')
            end
        end
    elseif p then
        local v=condition(p.id)
        if v then
            table.insert(parts,'<Text text="'..xmlEscape('#'..v.id..' - '..v.name)..'" fontSize="22" color="#e4c68b" preferredHeight="40"/>')
            table.insert(parts,'<Text text="'..xmlEscape(v.description)..'" fontSize="17" color="#ffffff" preferredHeight="110"/>')
            table.insert(parts,'<Text text="Tracking: '..xmlEscape(v.tracking)..' | Target: '..xmlEscape(v.target or 'manual')..'" fontSize="14" color="#dddddd" preferredHeight="30"/>')
            table.insert(parts,'<Text text="Progress: '..tostring(p.progress or 0)..'" fontSize="23" color="#ffffff" preferredHeight="35"/>')
            table.insert(parts,'<HorizontalLayout spacing="8" preferredHeight="37">')
            table.insert(parts,'<Button onClick="swMinus" text="-1"/><Button onClick="swPlus" text="+1"/><Button onClick="swPlusFive" text="+5"/><Button onClick="swResetProgress" text="Reset progress"/>')
            table.insert(parts,'</HorizontalLayout>')
            if STATE.mode=='random' and not p.rerolled and not p.revealed then
                table.insert(parts,'<Button onClick="swReroll" text="REROLL (once)" preferredHeight="36"/>')
            end
            table.insert(parts,'<HorizontalLayout spacing="8" preferredHeight="38">')
            table.insert(parts,'<Button onClick="swReveal" text="REVEAL"/><Button onClick="swClaim" text="CLAIM WIN"/>')
            table.insert(parts,'</HorizontalLayout>')
            table.insert(parts,'<Text text="Player verified: these counters do not automatically validate Magic rules. Victory is allowed from your fifth turn." fontSize="13" color="#bbbbbb" preferredHeight="60"/>')
        end
    else
        table.insert(parts,'<Text text="No objective assigned yet." fontSize="18" color="#ffffff" preferredHeight="80"/>')
    end
    table.insert(parts,'<Button onClick="swClose" text="CLOSE" preferredHeight="34"/>')
    table.insert(parts,'</VerticalLayout></Panel>')
    -- Only the requested player can see their own pane. Other open panes are preserved.
    windows[color]=table.concat(parts)
    renderWindows()
end

local function take(color)
    local p,id=playerFor(color)
    if not id then return end
    if STATE.players[id] or STATE.offered[id] then openWindow(color); return end
    local n=STATE.mode=='choose' and 3 or 1
    local ids=pick(n)
    if not ids then tell(color,'Not enough unique objectives in the pool.'); return end
    if n==3 then STATE.offered[id]=ids
    else STATE.players[id]={id=ids[1],progress=0,rerolled=false,revealed=false,turns=0} end
    openWindow(color)
end
function swChoice(player, value, id)
    local color=player.color
    local key=pid(color)
    if not key or not STATE.game or STATE.mode~='choose' then return end
    local offered=STATE.offered[key]
    if not offered or STATE.players[key] then return end
    local i=tonumber(tostring(id):match('sw_pick_(%d+)'))
    if not i or not offered[i] then return end
    STATE.players[key]={id=offered[i],progress=0,rerolled=true,revealed=false,turns=0}
    STATE.offered[key]=nil
    tell(color,'Objective selected. No rerolls in Choose from 3 mode.')
    openWindow(color)
end
local function adjust(color,n,reset)
    local p=playerFor(color)
    if not p then return end
    p.progress=reset and 0 or math.max(0,(p.progress or 0)+n)
    openWindow(color)
end
function swPlus(p) adjust(p.color,1) end
function swMinus(p) adjust(p.color,-1) end
function swPlusFive(p) adjust(p.color,5) end
function swResetProgress(p) adjust(p.color,0,true) end
function swClose(player) closeWindow(player.color) end
function swReroll(player)
    local color=player.color
    local p=playerFor(color)
    if not p or STATE.mode~='random' or p.rerolled or p.revealed then return end
    local old=p.id
    p.id=nil
    local ids=pick(1)
    p.id=old
    if not ids then tell(color,'No available objective for reroll.'); return end
    p.id=ids[1]; p.progress=0; p.rerolled=true
    tell(color,'Reroll used. Your new objective is private.')
    openWindow(color)
end
function swReveal(player)
    local p=playerFor(player.color)
    if not p then return end
    p.revealed=true
    local v=condition(p.id)
    messageAll(player.steam_name..' revealed objective #'..v.id..' – '..v.name..': '..v.description)
    openWindow(player.color)
end
function swClaim(player)
    local p=playerFor(player.color)
    if not p then return end
    if (p.turns or 0)<5 then tell(player.color,'You must reach your fifth turn before claiming an alternative victory. Use the turn button to track turns.'); return end
    local v=condition(p.id)
    if not v then return end
    p.revealed=true
    messageAll(player.steam_name..' CLAIMS VICTORY with #'..v.id..' – '..v.name..'! Verify: '..v.description)
    openWindow(player.color)
end

local function button(_, color, alt)
    if not pid(color) then return end
    if _ == 'mode' then
        if not isHost(Player[color]) then tell(color,'Host only.'); return end
        if STATE.game then tell(color,'Reset the current game before changing mode.'); return end
        STATE.mode=STATE.mode=='random' and 'choose' or 'random'
        setupButtons()
        messageAll('Assignment mode: '..(STATE.mode=='random' and 'Random (1 reroll)' or 'Choose from 3 (no rerolls)'))
    elseif _ == 'start' then
        if not isHost(Player[color]) then tell(color,'Host only.'); return end
        if STATE.game then tell(color,'Game already started.'); return end
        if #POOL==0 then tell(color,'Conditions have not loaded yet.'); return end
        local colors=seated()
        if #colors<2 then tell(color,'At least 2 seated players required.'); return end
        STATE.game=true; STATE.startCount=#colors; SNAPSHOT=POOL
        STATE.players={}; STATE.offered={}; STATE.turn=0
        for _,c in ipairs(colors) do take(c) end
        messageAll('Secret objectives assigned to '..#colors..' players. Each player can VIEW their private objective.')
        setupButtons()
    elseif _ == 'view' then
        if STATE.game then take(color) else tell(color,'The host must assign objectives first.') end
    elseif _ == 'turn' then
        local p=playerFor(color)
        if not p then tell(color,'Select your objective before advancing your turns.'); return end
        p.turns=(p.turns or 0)+1
        tell(color,'Your turns recorded: '..p.turns..'. Single-turn objective progress must be reset manually.')
    elseif _ == 'refresh' then
        if not isHost(Player[color]) then tell(color,'Host only.'); return end
        if STATE.game then tell(color,'Updates are locked during active games.'); return end
        refreshDb(true)
    elseif _ == 'reset' then
        if not isHost(Player[color]) then tell(color,'Host only.'); return end
        STATE.players={}; STATE.offered={}; STATE.game=false; SNAPSHOT=nil; STATE.startCount=0
        windows={}
        self.UI.setXml('')
        messageAll('Game reset. Assignment mode is unlocked.')
        setupButtons()
    end
end
function swMode(o,c,a) button('mode',c,a) end
function swStart(o,c,a) button('start',c,a) end
function swView(o,c,a) button('view',c,a) end
function swTurn(o,c,a) button('turn',c,a) end
function swRefresh(o,c,a) button('refresh',c,a) end
function swReset(o,c,a) button('reset',c,a) end

function setupButtons()
    self.clearButtons()
    self.createButton({label='SECRET WIN CONDITIONS',click_function='swView',function_owner=self,position={0,0.2,-1.2},width=0,height=0,font_size=175,font_color={0.9,0.76,0.44}})
    local mode=STATE.mode=='random' and 'RANDOM / 1 REROLL' or 'CHOOSE 3 / NO REROLL'
    local buttons={
        {'MODE: '..mode,'swMode',-0.67,-0.65,2700},
        {'ASSIGN','swStart',0.0,-0.10,1100},
        {'VIEW','swView',0.0,0.43,1100},
        {'MY TURN +1','swTurn',0.0,0.95,1100},
        {'REFRESH GITHUB','swRefresh',0.67,-0.1,2000},
        {'RESET GAME','swReset',0.67,0.65,2000},
    }
    for _,b in ipairs(buttons) do
        self.createButton({label=b[1],click_function=b[2],function_owner=self,position={b[3],0.2,b[4]},rotation={0,180,0},width=b[5],height=360,font_size=170,color={0.19,0.19,0.22},font_color={1,1,1},tooltip='Commander secret win conditions'})
    end
end

function onSave()
    return JSON.encode({state=STATE, cache=CACHE, snapshot=SNAPSHOT})
end
function onLoad(saved)
    if saved and saved~='' then
        local ok,data=pcall(JSON.decode,saved)
        if ok and type(data)=='table' then
            STATE=data.state or STATE
            CACHE=data.cache
            SNAPSHOT=data.snapshot and validate({conditions=data.snapshot}) or nil
            if STATE.game and SNAPSHOT then POOL=SNAPSHOT end
        end
    end
    if not STATE.game then
        POOL=CACHE and validate(CACHE) or {}
        refreshDb(false)
    end
    setupButtons()
end
