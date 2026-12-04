-- Enemy HP Display v1.0.1 (no icon shift variant) for DRAGON QUEST MONSTERS: The Withered World (PC / Steam)
-- UE4SS Lua mod. Shows a native-style HP gauge (HP cur/max) under the floating name of every
-- enemy that can be scouted, so you can see exactly when it is low enough to scout.
--
-- How it works: the battle UI already tracks each enemy's HP fraction in a hidden gauge.
-- Max HP and scoutability come from the game's own enemy table (DT_BattleEnemy):
-- enemies with scout_factor = 0 (arena, story/event, unscoutable bosses) get no gauge.
--
-- Keys (in game):  F6 toggle | Page Up/Down move up/down | Home/End move left/right
--                  Shift+Page Up/Down taller/shorter | Shift+Home/End narrower/wider
-- Position/size are saved to <game>\DragonQuestMonsters4\Binaries\Win64\ue4ss\EnemyHPDisplay_gauge.txt
-- EnemyHPDisplay for DRAGON QUEST MONSTERS: The Withered World
-- Shows "Name  current/max" on the floating enemy name tag in battle, only for scoutable enemies.
-- F6 toggles the display on/off.

local CONFIG = {
    ALIGN_ICONS_RIGHT = false, -- move the rank ribbon + size icon so they end at the gauge's right edge
    ICON_OFFSET_X = 0,         -- extra px for that alignment (negative = further left)
    NUMBERS_IN_NAME = false,   -- true = also append "cur/max" to the floating name
    UPDATE_MS = 200,           -- refresh interval
    SEPARATOR = "  ",          -- between name and HP
    DEBUG = false,             -- true = log unmatched names / errors to UE4SS.log
    BAR_OFFSET_X = 14,         -- pixels to shift the HP gauge right of centre (Home / End)
    BAR_OFFSET_Y = -8,         -- pixels to shift the HP gauge below the name (Page Up / Page Down)
    BAR_SCALE_X = 0.8,         -- gauge width scale  (Shift+Home / Shift+End)
    BAR_SCALE_Y = 0.8,         -- gauge height scale (Shift+Page Up / Shift+Page Down)
                               -- all four are saved to bar_offset.txt as "Y X SCALE_X SCALE_Y"
}

local DT_ENEMY    = "/Game/DataTable/Parameter/Battle/Enemy/DT_BattleEnemy.DT_BattleEnemy"
local DT_KIND     = "/Game/DataTable/Parameter/Monster/MonsterKind/DT_MonsterKind.DT_MonsterKind"
local DT_LOCNAME  = "/Game/DataTable/Localization/PartOfSpeech/DT_MonsterKindName.DT_MonsterKindName"

local enabled = true
-- Saved OUTSIDE the Mods folder on purpose: writing a file inside the mod folder triggers UE4SS's
-- auto-reload of this very mod mid-update, which stalled the mod and crashed the game.
local OFFSET_FILE = "ue4ss/EnemyHPDisplay_gauge.txt"  -- native gauge position/scale
do
    local f = io.open(OFFSET_FILE, "r")
    if f then
        local line = f:read("*l") or ""; f:close()
        local v = {}
        for n in line:gmatch("%-?[%d%.]+") do v[#v + 1] = tonumber(n) end
        if v[1] then CONFIG.BAR_OFFSET_Y = v[1] end
        if v[2] then CONFIG.BAR_OFFSET_X = v[2] end
        if v[3] then CONFIG.BAR_SCALE_X = v[3] end
        if v[4] then CONFIG.BAR_SCALE_Y = v[4] end
    end
end
local data = nil
local lastPrefix = nil          -- area prefix (e.g. "カレキ") of the last confirmed enemy row
local widgetState = {}          -- per widget: { orig = name, row = chosen row, confirmed = bool }
local warned = {}

local function log(s) print("[EnemyHPDisplay] " .. s .. "\n") end

local function str(v)
    if v == nil then return nil end
    if type(v) == "string" then return v end
    local ok, r = pcall(function() return v:ToString() end)
    if ok then return r end
    return nil
end

local function loadTable(path)
    local dt = StaticFindObject(path)
    if not (dt and dt:IsValid()) then
        local ok, r = pcall(function() return LoadAsset(path) end)
        if ok then dt = r end
    end
    if dt and dt:IsValid() then return dt end
    return nil
end

local function buildData()
    local d = { byName = {}, rowsByKind = {}, rows = 0, names = 0 }
    local en = loadTable(DT_ENEMY)
    if not en then log("DT_BattleEnemy not found"); return nil end
    en:ForEachRow(function(rn, row)
        local kind = str(row.monster_id)
        local hp = tonumber(row.hp) or 0
        if kind and kind ~= "" and hp > 0 then
            d.rowsByKind[kind] = d.rowsByKind[kind] or {}
            table.insert(d.rowsByKind[kind], {
                id = str(row.ID) or tostring(rn), hp = hp,
                scout = tonumber(row.scout_factor) or 0, level = tonumber(row.Level) or 0,
            })
            d.rows = d.rows + 1
        end
    end)
    -- MonsterKind rows: row name -> Japanese kind ID (= DT_BattleEnemy.monster_id)
    local kindByRow = {}
    local kt = loadTable(DT_KIND)
    if kt then
        kt:ForEachRow(function(rn, row)
            local id = str(row.ID)
            if id and id ~= "" then
                kindByRow[str(rn) or tostring(rn)] = id
                d.byName[string.lower(id)] = id
            end
        end)
    else
        log("table not found: " .. DT_KIND)
    end
    -- Localized names (same row order): every language's singular/list form -> kind ID
    local NAME_COLS = { "eng_sgl_list", "eng_sgl_m", "eng_sgl_f", "eng_sgl_n",
        "fre_sgl_list", "fre_sgl_m", "ita_sgl_list", "ita_sgl_m", "ger_sgl_list", "ger_sgl_m",
        "spa_sgl_list", "spa_sgl_m", "zh_tw_sgl", "zh_cn_sgl", "kor_sgl" }
    local lt = loadTable(DT_LOCNAME)
    if lt then
        lt:ForEachRow(function(rn, row)
            local id = kindByRow[str(rn) or tostring(rn)]
            if id then
                for _, c in ipairs(NAME_COLS) do
                    local okv, v = pcall(function() return row[c] end)
                    local nm = okv and str(v) or nil
                    if nm and nm ~= "" then
                        nm = nm:gsub("%[[^%]]*%]", ""):gsub("^%s+", ""):gsub("%s+$", "")
                        nm = string.lower(nm):gsub("^the ", "")
                        if nm ~= "" and not d.byName[nm] then d.byName[nm] = id; d.names = d.names + 1 end
                    end
                end
            end
        end)
    else
        log("table not found: " .. DT_LOCNAME)
    end
    log(string.format("loaded %d enemy rows, %d monster names", d.rows, d.names))
    return d
end

local function gaugeValue(w)
    local val
    pcall(function()
        local mid = w._hp_gauge._image_gauge.Brush.ResourceObject
        mid.ScalarParameterValues:ForEach(function(i, e)
            local v = e:get()
            if v.ParameterInfo.Name:ToString() == "Gauge_Value" then val = v.ParameterValue end
        end)
    end)
    return val
end

local function consistent(g, hp)
    local x = g * hp
    return math.abs(x - math.floor(x + 0.5)) < 0.02
end

local function hasPrefix(r, p) return p and r.id:sub(1, #p) == p end

local function pickRow(kind, g, st)
    local all = data.rowsByKind[kind]
    if not all then return nil, "no enemy rows" end
    local cands = {}
    for _, r in ipairs(all) do if r.scout > 0 then cands[#cands + 1] = r end end
    if #cands == 0 then return nil, "unscoutable" end
    if st.confirmed and st.row and st.kind == kind then return st.row end
    local damaged = g and g > 0 and g < 0.9999
    local best
    if damaged then
        for _, r in ipairs(cands) do
            if consistent(g, r.hp) then
                if not best or (hasPrefix(r, lastPrefix) and not hasPrefix(best, lastPrefix)) then best = r end
            end
        end
    end
    if not best and lastPrefix then
        for _, r in ipairs(cands) do if hasPrefix(r, lastPrefix) then best = r; break end end
    end
    best = best or cands[1]
    if damaged and consistent(g, best.hp) then
        st.confirmed = true
        lastPrefix = best.id:match("^([^_]+)_") or lastPrefix
    end
    st.row, st.kind = best, kind
    return best
end

local function stripHP(name)
    return (name:gsub("%s+%d+/%d+$", ""))
end

local function visible(w)
    local ok, v = pcall(function() return w:GetVisibility() end)
    if not ok then return false end
    v = tonumber(v) or 0
    return v ~= 1 and v ~= 2   -- 1 = Collapsed, 2 = Hidden
end


-- Native-style HP gauge: a real copy of the game's ally gauge widget (W_Battle_StatusGauge_C:
-- green bar, "HP" label, number on the right), added under the enemy's floating name tag.
-- Layout (F5 probe): name tag Overlay is centred at x=224 of the enemy panel, y 128..188.
local GAUGE_CLASS = "/Game/2D/UI/Battle/Status/Parts_BattleStatus/W_Battle_StatusGauge.W_Battle_StatusGauge_C"
local GAUGE_W, GAUGE_H = 442.0, 88.0
local NAME_CENTER_X, NAME_BOTTOM_Y = 224.0, 188.0
local gaugeClass, wbl, pc

local function findOurGauge(panel)
    local found
    pcall(function()
        for i = 0, panel:GetChildrenCount() - 1 do
            local c = panel:GetChildAt(i)
            if c and c:IsValid() and c:GetClass():GetFName():ToString() == "W_Battle_StatusGauge_C" then found = c end
        end
    end)
    return found
end

local function getGauge(w, create)
    local panel = w._hp_gauge:GetParent()
    local gg = findOurGauge(panel)   -- reuse across mod reloads instead of stacking copies
    if gg or not create then return gg end
    gaugeClass = (gaugeClass and gaugeClass:IsValid()) and gaugeClass or StaticFindObject(GAUGE_CLASS)
    wbl = (wbl and wbl:IsValid()) and wbl or StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    pc = (pc and pc:IsValid()) and pc or FindFirstOf("PlayerController")
    if not (gaugeClass and gaugeClass:IsValid() and wbl and pc) then return nil end
    gg = wbl:Create(w, gaugeClass, pc)
    if not (gg and gg:IsValid()) then return nil end
    local slot = panel:AddChildToCanvas(gg)
    slot:SetAutoSize(false)
    slot:SetSize({ X = GAUGE_W, Y = GAUGE_H })
    slot:SetAlignment({ X = 0.5, Y = 0.0 })
    pcall(function() slot:SetZOrder(w._name_text:GetParent():GetParent().Slot:GetZOrder() + 1) end)
    pcall(function() gg._text_gauge_label:SetText(FText("HP")) end)
    return gg
end


-- Shift the rank ribbon + size icon so the size icon's right edge lines up with the gauge's right edge.
-- Render translation only (layout untouched); undone when the gauge is hidden.
-- v1.0.1: measured from the widgets' real on-screen geometry each update (self-correcting), instead of
-- assuming the game's layout numbers, which were wrong for some monsters/icon sizes.
local slateLib
local function setIconShift(w, dx)
    for _, icon in ipairs({ w._rank_icon, w._size_icon }) do
        pcall(function()
            if icon and icon:IsValid() then
                local tr = icon.RenderTransform.Translation
                if math.abs(tr.X - dx) > 0.01 then icon:SetRenderTranslation({ X = dx, Y = tr.Y }) end
            end
        end)
    end
end

local function absRight(widget)
    local geo = widget:GetCachedGeometry()
    local size = slateLib:GetLocalSize(geo)
    if size.X <= 0 then return nil end
    return slateLib:LocalToAbsolute(geo, { X = size.X, Y = 0.0 }).X
end

local function absPerLocal(widget)
    local geo = widget:GetCachedGeometry()
    local a = slateLib:LocalToAbsolute(geo, { X = 0.0, Y = 0.0 }).X
    local b = slateLib:LocalToAbsolute(geo, { X = 100.0, Y = 0.0 }).X
    local r = (b - a) / 100.0
    if r <= 0 then return nil end
    return r
end

local function alignIcons(w, gaugeWidget)
    if not CONFIG.ALIGN_ICONS_RIGHT then setIconShift(w, 0.0); return end
    slateLib = (slateLib and slateLib:IsValid()) and slateLib or StaticFindObject("/Script/UMG.Default__SlateBlueprintLibrary")
    local icon = w._size_icon
    local gaugeRight, iconRight = absRight(gaugeWidget), absRight(icon)
    local scale = absPerLocal(icon:GetParent())
    if not (gaugeRight and iconRight and scale) then return end   -- not laid out yet; try next update
    local errLocal = (gaugeRight - iconRight) / scale + CONFIG.ICON_OFFSET_X
    if math.abs(errLocal) > 0.5 then
        setIconShift(w, icon.RenderTransform.Translation.X + errLocal)
    end
end

local function hideGauge(w)
    pcall(function() local gg = getGauge(w, false); if gg then gg:SetVisibility(1) end end)
    setIconShift(w, 0.0)
end

local function updateGauge(w, tb, cur, max, g)
    -- keep the game's own hidden enemy gauge hidden (older versions of this mod showed it)
    pcall(function() if w._hp_gauge:GetVisibility() ~= 1 then w._hp_gauge:SetVisibility(1) end end)
    local gg = getGauge(w, true)
    if not gg then return end
    if gg:GetVisibility() ~= 4 then gg:SetVisibility(4) end
    local slot = gg.Slot
    local p = slot:GetPosition()
    local px, py = NAME_CENTER_X + CONFIG.BAR_OFFSET_X, NAME_BOTTOM_Y + CONFIG.BAR_OFFSET_Y
    if math.abs(p.X - px) > 0.01 or math.abs(p.Y - py) > 0.01 then slot:SetPosition({ X = px, Y = py }) end
    local sc = gg.RenderTransform.Scale
    if math.abs(sc.X - CONFIG.BAR_SCALE_X) > 0.002 or math.abs(sc.Y - CONFIG.BAR_SCALE_Y) > 0.002 then
        gg:SetRenderTransformPivot({ X = 0.5, Y = 0.0 })
        gg:SetRenderScale({ X = CONFIG.BAR_SCALE_X, Y = CONFIG.BAR_SCALE_Y })
    end
    pcall(alignIcons, w, gg)
    local val = string.format("%d/%d", cur, max)
    if str(gg._text_gauge_value:GetText()) ~= val then gg._text_gauge_value:SetText(FText(val)) end
    pcall(function()
        local mid = gg._image_gauge:GetDynamicMaterial()
        mid:SetScalarParameterValue(FName("Gauge_Value"), g)
        mid:SetScalarParameterValue(FName("SubGauge_Value"), g)
    end)
    -- number colour follows the enemy name colour (white -> orange -> red as HP drops)
    pcall(function() gg._text_gauge_value:SetColorAndOpacity(tb.ColorAndOpacity) end)
end

local function update()
    if not data then data = buildData(); if not data then return end end
    local all = FindAllOf("W_Battle_EnemyStatus_C")
    if not all then return end
    for _, w in ipairs(all) do
        if w:IsValid() then
            local full = w:GetFullName()
            if full:find("/Engine/Transient", 1, true) and visible(w) then
                local st = widgetState[full] or {}
                widgetState[full] = st
                local tb = w._name_text
                local shown = tb and str(tb:GetText()) or nil
                if shown and shown ~= "" and shown ~= "スライムスライムス" then  -- skip the game's unused placeholder slots
                    local base = stripHP(shown)
                    if base ~= st.orig then  -- a different enemy now uses this widget
                        st.orig, st.row, st.confirmed, st.kind = base, nil, false, nil
                    end
                    if not enabled then
                        if shown ~= base then tb:SetText(FText(base)) end
                        hideGauge(w)
                    else
                        local kind = data.byName[string.lower(base):gsub("^the ", "")]
                        local g = gaugeValue(w)
                        local row, why = nil, "unknown name"
                        if kind then row, why = pickRow(kind, g, st) end
                        if row and g then
                            local cur = math.floor(g * row.hp + 0.5)
                            local want = CONFIG.NUMBERS_IN_NAME and string.format("%s%s%d/%d", base, CONFIG.SEPARATOR, cur, row.hp) or base
                            if shown ~= want then tb:SetText(FText(want)) end
                            local okG, eG = pcall(updateGauge, w, tb, cur, row.hp, g)
                            if not okG and CONFIG.DEBUG and not warned["__gauge"] then warned["__gauge"] = true; log("gauge error: " .. tostring(eG)) end
                        else
                            if shown ~= base then tb:SetText(FText(base)) end
                            hideGauge(w)
                            if CONFIG.DEBUG and not warned[base] and base ~= "スライムスライムス" then
                                warned[base] = true
                                log(string.format("not showing HP for '%s' (%s)", base, why))
                            end
                        end
                    end
                end
            end
        end
    end
end


-- ===== F5: developer layout probe (enemy name tag + ally HP gauge), written to ue4ss/EnemyHPDisplay_layout.txt =====
local function colorStr(tb)
    local s = "?"
    pcall(function()
        local c = tb.ColorAndOpacity.SpecifiedColor
        s = string.format("(%.3f, %.3f, %.3f, %.3f) rule=%s", c.R, c.G, c.B, c.A, tostring(tb.ColorAndOpacity.ColorUseRule))
    end)
    return s
end

local function slotInfo(w)
    local parts = {}
    pcall(function()
        local slot = w.Slot
        if slot and slot:IsValid() then
            parts[#parts + 1] = "slot=" .. slot:GetClass():GetFName():ToString()
            pcall(function() local p = slot:GetPosition(); parts[#parts + 1] = string.format("pos=(%.1f,%.1f)", p.X, p.Y) end)
            pcall(function() local z = slot:GetSize(); parts[#parts + 1] = string.format("size=(%.1f,%.1f)", z.X, z.Y) end)
            pcall(function() local a = slot:GetAnchors(); parts[#parts + 1] = string.format("anchors=(%.2f,%.2f)-(%.2f,%.2f)", a.Minimum.X, a.Minimum.Y, a.Maximum.X, a.Maximum.Y) end)
            pcall(function() local a = slot:GetAlignment(); parts[#parts + 1] = string.format("align=(%.2f,%.2f)", a.X, a.Y) end)
            pcall(function() parts[#parts + 1] = "autosize=" .. tostring(slot:GetAutoSize()) end)
        end
    end)
    pcall(function() local z = w:GetDesiredSize(); parts[#parts + 1] = string.format("desired=(%.1f,%.1f)", z.X, z.Y) end)
    pcall(function() parts[#parts + 1] = "vis=" .. tostring(w:GetVisibility()) end)
    pcall(function() local rt = w.RenderTransform; parts[#parts + 1] = string.format("rt.scale=(%.2f,%.2f) rt.tr=(%.1f,%.1f)", rt.Scale.X, rt.Scale.Y, rt.Translation.X, rt.Translation.Y) end)
    return table.concat(parts, " ")
end

local function dumpTree(w, indent, lines, depth)
    if not w or not w:IsValid() or depth > 12 then return end
    local cls = w:GetClass():GetFName():ToString()
    local line = string.format("%s%s [%s] %s", indent, w:GetFName():ToString(), cls, slotInfo(w))
    if cls == "TextBlock" then
        local t = "?"; pcall(function() t = str(w:GetText()) or "?" end)
        line = line .. string.format(" text='%s' color=%s", t, colorStr(w))
        pcall(function() line = line .. string.format(" font=%s size=%s", w.Font.FontObject:GetFName():ToString(), tostring(w.Font.Size)) end)
    end
    lines[#lines + 1] = line
    -- user widget -> descend into its own tree
    local okR, root = pcall(function() return w.WidgetTree.RootWidget end)
    if okR and root and root:IsValid() and root ~= w then dumpTree(root, indent .. "  ", lines, depth + 1) end
    -- panel -> children
    local okC, n = pcall(function() return w:GetChildrenCount() end)
    if okC and n then
        for i = 0, n - 1 do
            local okc, c = pcall(function() return w:GetChildAt(i) end)
            if okc and c then dumpTree(c, indent .. "  ", lines, depth + 1) end
        end
    end
    -- content widgets (Border, SizeBox, ScaleBox...)
    local okK, k = pcall(function() return w:GetContent() end)
    if okK and k and k:IsValid() and (not okC or not n) then dumpTree(k, indent .. "  ", lines, depth + 1) end
end

local function layoutProbe()
    local lines = {}
    local function each(clsName, maxN)
        local all = FindAllOf(clsName) or {}
        local n = 0
        for _, w in ipairs(all) do
            if w:IsValid() and w:GetFullName():find("/Engine/Transient", 1, true) and n < maxN then
                n = n + 1
                lines[#lines + 1] = "===== " .. w:GetFullName()
                pcall(function() lines[#lines + 1] = "outer chain slot: " .. slotInfo(w) end)
                dumpTree(w, "  ", lines, 0)
            end
        end
    end
    each("W_Battle_EnemyStatus_C", 2)
    each("W_Battle_Status_C", 1)
    -- classes we may want to instantiate
    for _, p in ipairs({
        "/Game/2D/UI/Battle/Status/Parts_BattleStatus/W_Battle_StatusGauge.W_Battle_StatusGauge_C",
        "/Game/2D/UI/Battle/Status/Parts_BattleStatus/W_Direction_StatusGauge.W_Direction_StatusGauge_C",
        "/Game/2D/UI/Battle/CoopBattle/W_CoopBattle_EnemyHPGauge.W_CoopBattle_EnemyHPGauge_C" }) do
        local c = StaticFindObject(p)
        lines[#lines + 1] = "CLASS " .. p .. " -> " .. tostring(c and c:IsValid())
    end
    local f = io.open("ue4ss/EnemyHPDisplay_layout.txt", "w")
    if f then f:write(table.concat(lines, "\n") .. "\n"); f:close() end
    log("F5 layout probe: " .. #lines .. " lines")
end
RegisterKeyBind(Key.F5, function() ExecuteInGameThread(function() local ok, e = pcall(layoutProbe); if not ok then log("F5 error: " .. tostring(e)) end end) end)


local function save()
    local f = io.open(OFFSET_FILE, "w")
    if f then
        f:write(string.format("%s %s %s %s\n", tostring(CONFIG.BAR_OFFSET_Y), tostring(CONFIG.BAR_OFFSET_X),
            tostring(CONFIG.BAR_SCALE_X), tostring(CONFIG.BAR_SCALE_Y)))
        f:close()
    end
    log(string.format("bar: x = %s px, y = %s px, width x%.2f, height x%.2f",
        tostring(CONFIG.BAR_OFFSET_X), tostring(CONFIG.BAR_OFFSET_Y), CONFIG.BAR_SCALE_X, CONFIG.BAR_SCALE_Y))
    ExecuteInGameThread(function() pcall(update) end)
end
local function setOffset(x, y) CONFIG.BAR_OFFSET_X, CONFIG.BAR_OFFSET_Y = x, y; save() end
local function setScale(sx, sy)
    CONFIG.BAR_SCALE_X = math.max(0.25, math.floor(sx * 100 + 0.5) / 100)
    CONFIG.BAR_SCALE_Y = math.max(0.25, math.floor(sy * 100 + 0.5) / 100)
    save()
end
RegisterKeyBind(Key.PAGE_DOWN, function() setOffset(CONFIG.BAR_OFFSET_X, CONFIG.BAR_OFFSET_Y + 2) end)
RegisterKeyBind(Key.PAGE_UP,   function() setOffset(CONFIG.BAR_OFFSET_X, CONFIG.BAR_OFFSET_Y - 2) end)
RegisterKeyBind(Key.END,       function() setOffset(CONFIG.BAR_OFFSET_X + 2, CONFIG.BAR_OFFSET_Y) end)
RegisterKeyBind(Key.HOME,      function() setOffset(CONFIG.BAR_OFFSET_X - 2, CONFIG.BAR_OFFSET_Y) end)
RegisterKeyBind(Key.END,       { ModifierKey.SHIFT }, function() setScale(CONFIG.BAR_SCALE_X + 0.1, CONFIG.BAR_SCALE_Y) end)
RegisterKeyBind(Key.HOME,      { ModifierKey.SHIFT }, function() setScale(CONFIG.BAR_SCALE_X - 0.1, CONFIG.BAR_SCALE_Y) end)
RegisterKeyBind(Key.PAGE_UP,   { ModifierKey.SHIFT }, function() setScale(CONFIG.BAR_SCALE_X, CONFIG.BAR_SCALE_Y + 0.1) end)
RegisterKeyBind(Key.PAGE_DOWN, { ModifierKey.SHIFT }, function() setScale(CONFIG.BAR_SCALE_X, CONFIG.BAR_SCALE_Y - 0.1) end)


RegisterKeyBind(Key.F6, function()
    enabled = not enabled
    log("display " .. (enabled and "ON" or "OFF"))
    ExecuteInGameThread(function() pcall(update) end)
end)

-- Game-thread loop managed by UE4SS: cancelled automatically when the mod is reloaded/unloaded
-- (the old LoopAsync timer survived hot reloads and crashed the game).
local function tick()
    local ok, e = pcall(update)
    if not ok and CONFIG.DEBUG and not warned["__err"] then warned["__err"] = true; log("update error: " .. tostring(e)) end
end
if LoopInGameThreadWithDelay then
    LoopInGameThreadWithDelay(CONFIG.UPDATE_MS, function() tick(); return false end)
else
    log("LoopInGameThreadWithDelay not available; display disabled to avoid crashes")
end

log("loaded. F6 toggles enemy HP display, Page Up/Down = bar up/down, Home/End = bar left/right (x=" .. CONFIG.BAR_OFFSET_X .. ", y=" .. CONFIG.BAR_OFFSET_Y .. ").")
