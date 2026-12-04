-- HPFinder: discovery helper for the DQM Withered World health-bar mod.
-- F7 = scan pawns/characters, F8 = scan monster/battle objects. Output: ue4ss/Mods/HPFinder/hp_scan.txt
local OUT = "ue4ss/Mods/HPFinder/hp_scan.txt"
local KEYWORDS = { "hp", "health", "life", "hitpoint", "maxhp", "mp", "status", "param" }
local CLASS_HINTS = { "monster", "battle", "enemy", "unit", "status", "param", "character" }

local lines = {}
local function out(s) lines[#lines + 1] = s end
local function flush(title)
    local f = io.open(OUT, "a")
    local text = "\n===== " .. title .. " @ " .. os.date("%H:%M:%S") .. " =====\n" .. table.concat(lines, "\n") .. "\n"
    if f then f:write(text); f:close() else print(text) end
    print(string.format("[HPFinder] %s: wrote %d lines to %s\n", title, #lines, OUT))
    lines = {}
end

local function lower(s) return string.lower(tostring(s)) end
local function matches(name, list)
    local n = lower(name)
    for _, k in ipairs(list) do if string.find(n, k, 1, true) then return true end end
    return false
end

local function valueToString(v)
    local t = type(v)
    if t == "number" or t == "boolean" or t == "string" then return tostring(v) end
    local ok, s = pcall(function() return v:ToString() end)
    if ok and s then return s end
    ok, s = pcall(function() return v:GetFullName() end)
    if ok and s then return s end
    return "<" .. t .. ">"
end

-- Walk a UStruct/UClass and its supers, calling fn(propName, propType, prop)
local function eachProp(struct, fn)
    local depth = 0
    while struct and struct:IsValid() and depth < 12 do
        pcall(function()
            struct:ForEachProperty(function(p)
                local name = p:GetFName():ToString()
                local ptype = p:GetClass():GetFName():ToString()
                fn(name, ptype, p)
            end)
        end)
        local ok, sup = pcall(function() return struct:GetSuperStruct() end)
        if not ok then break end
        struct = sup
        depth = depth + 1
    end
end

local NUMERIC = { IntProperty = 1, Int16Property = 1, Int64Property = 1, UInt16Property = 1, UInt32Property = 1,
    FloatProperty = 1, DoubleProperty = 1, ByteProperty = 1 }

local function dumpObject(obj, indent, depthLeft)
    eachProp(obj:GetClass(), function(name, ptype, p)
        local interesting = matches(name, KEYWORDS)
        if NUMERIC[ptype] and interesting then
            local ok, v = pcall(function() return obj[name] end)
            out(string.format("%s%s (%s) = %s", indent, name, ptype, ok and valueToString(v) or "?"))
        elseif ptype == "StructProperty" and depthLeft > 0 then
            -- look one level into structs (HP often lives in a status struct)
            local ok, sv = pcall(function() return obj[name] end)
            if ok and sv then
                local okS, st = pcall(function() return p:GetStruct() end)
                if okS and st then
                    local found = {}
                    eachProp(st, function(n2, t2)
                        if NUMERIC[t2] and matches(n2, KEYWORDS) then
                            local ok2, v2 = pcall(function() return sv[n2] end)
                            found[#found + 1] = string.format("%s  .%s (%s) = %s", indent, n2, t2, ok2 and valueToString(v2) or "?")
                        end
                    end)
                    if #found > 0 then
                        out(string.format("%s%s (struct %s):", indent, name, st:GetFName():ToString()))
                        for _, l in ipairs(found) do out(l) end
                    end
                end
            end
        elseif ptype == "ObjectProperty" and interesting then
            local ok, v = pcall(function() return obj[name] end)
            out(string.format("%s%s (Object) -> %s", indent, name, ok and valueToString(v) or "?"))
        end
    end)
end

local function scanPawns()
    local count = 0
    for _, cls in ipairs({ "Pawn" }) do
        local all = FindAllOf(cls)
        if all then
            for _, a in ipairs(all) do
                if a:IsValid() and count < 200 then
                    count = count + 1
                    out(string.format("[%d] %s", count, a:GetFullName()))
                    pcall(function()
                        local loc = a:K2_GetActorLocation()
                        out(string.format("    location = %.0f, %.0f, %.0f", loc.X, loc.Y, loc.Z))
                    end)
                    dumpObject(a, "    ", 1)
                end
            end
        end
    end
    out("pawns found: " .. count)
    flush("F7 pawn scan")
end

local function scanHints()
    local count = 0
    local classes = {}
    ForEachUObject(function(obj)
        if count >= 400 then return end
        local ok, full = pcall(function() return obj:GetFullName() end)
        if not ok or not full then return end
        if string.find(full, "Default__", 1, true) then return end
        local clsName = full:match("^(%S+)") or ""
        if clsName == "Class" or clsName == "BlueprintGeneratedClass" or clsName == "Function"
            or clsName:find("Property") or clsName == "Package" or clsName == "ScriptStruct" then return end
        if matches(clsName, CLASS_HINTS) or matches(full:match("%S+$") or "", { "monster", "battle", "enemy" }) then
            count = count + 1
            classes[clsName] = (classes[clsName] or 0) + 1
            out(string.format("[%d] %s", count, full))
            pcall(function() dumpObject(obj, "    ", 1) end)
        end
    end)
    out("---- class counts ----")
    for k, v in pairs(classes) do out(string.format("%5d  %s", v, k)) end
    flush("F8 monster/battle object scan")
end

RegisterKeyBind(Key.F7, function() ExecuteInGameThread(function() pcall(scanPawns) end) end)
RegisterKeyBind(Key.F8, function() ExecuteInGameThread(function() pcall(scanHints) end) end)

-- ===== F9: value search =====
-- Finds every numeric field (incl. inside structs and arrays of structs) on game objects
-- whose value equals one of TARGETS. Edit ue4ss/Mods/HPFinder/targets.txt (numbers separated by spaces/commas).
local function readTargets()
    local t, list = {}, {}
    local f = io.open("ue4ss/Mods/HPFinder/targets.txt", "r")
    if f then
        local txt = f:read("*a"); f:close()
        for n in txt:gmatch("%-?%d+") do local v = tonumber(n); if not t[v] then t[v] = true; list[#list+1] = v end end
    end
    return t, list
end

local propCache = {}   -- class full name -> list of {name, kind, struct/inner}
local function buildProps(cls)
    local key = cls:GetFullName()
    if propCache[key] then return propCache[key] end
    local list = {}
    eachProp(cls, function(name, ptype, p)
        if NUMERIC[ptype] then
            list[#list+1] = { name = name, kind = "num", ptype = ptype }
        elseif ptype == "StructProperty" then
            local ok, st = pcall(function() return p:GetStruct() end)
            if ok and st then list[#list+1] = { name = name, kind = "struct", st = st } end
        elseif ptype == "ArrayProperty" then
            local ok, inner = pcall(function() return p:GetInner() end)
            if ok and inner then
                local iname = inner:GetClass():GetFName():ToString()
                if iname == "StructProperty" then
                    local ok2, st = pcall(function() return inner:GetStruct() end)
                    if ok2 and st then list[#list+1] = { name = name, kind = "arrstruct", st = st } end
                elseif NUMERIC[iname] then
                    list[#list+1] = { name = name, kind = "arrnum" }
                end
            end
        end
    end)
    propCache[key] = list
    return list
end

local structCache = {}
local function structNums(st)
    local key = st:GetFullName()
    if structCache[key] then return structCache[key] end
    local list = {}
    eachProp(st, function(n, t, p)
        if NUMERIC[t] then list[#list+1] = { name = n, nested = nil }
        elseif t == "StructProperty" then
            local ok, s2 = pcall(function() return p:GetStruct() end)
            if ok and s2 then list[#list+1] = { name = n, nested = s2 } end
        end
    end)
    structCache[key] = list
    return list
end

local function checkStruct(sv, st, path, targets, depth)
    for _, f in ipairs(structNums(st)) do
        local ok, v = pcall(function() return sv[f.name] end)
        if ok and v ~= nil then
            if f.nested then
                if depth < 3 then checkStruct(v, f.nested, path .. "." .. f.name, targets, depth + 1) end
            elseif type(v) == "number" and targets[math.floor(v + 0.5)] and v == math.floor(v) then
                out(string.format("  %s.%s = %s", path, f.name, tostring(v)))
            end
        end
    end
end

local function valueSearch()
    local targets, tlist = readTargets()
    if #tlist == 0 then out("targets.txt missing or empty"); flush("F9 value search"); return end
    out("targets: " .. table.concat(tlist, ", "))
    local scanned, hitsBefore = 0, 0
    ForEachUObject(function(obj)
        local ok, full = pcall(function() return obj:GetFullName() end)
        if not ok or not full or full:find("Default__", 1, true) then return end
        local okc, cls = pcall(function() return obj:GetClass() end)
        if not okc or not cls then return end
        local cfull = cls:GetFullName()
        -- only the game's own C++ classes (/Script/Blossom) and its blueprints (/Game/)
        if not (cfull:find("/Script/Blossom", 1, true) or cfull:find("/Game/", 1, true)) then return end
        if cfull:find("WidgetAnimation") or cfull:find("MovieScene") then return end
        scanned = scanned + 1
        local before = #lines
        for _, p in ipairs(buildProps(cls)) do
            local okv, v = pcall(function() return obj[p.name] end)
            if okv and v ~= nil then
                if p.kind == "num" then
                    if type(v) == "number" and v == math.floor(v) and targets[v] then
                        out(string.format("  .%s (%s) = %s", p.name, p.ptype, tostring(v)))
                    end
                elseif p.kind == "struct" then
                    checkStruct(v, p.st, "." .. p.name, targets, 0)
                elseif p.kind == "arrstruct" or p.kind == "arrnum" then
                    pcall(function()
                        v:ForEach(function(i, elem)
                            if i > 64 then return true end
                            local e = elem:get()
                            if p.kind == "arrnum" then
                                if type(e) == "number" and targets[e] then out(string.format("  .%s[%d] = %s", p.name, i, tostring(e))) end
                            else
                                checkStruct(e, p.st, string.format(".%s[%d]", p.name, i), targets, 0)
                            end
                        end)
                    end)
                end
            end
        end
        if #lines > before then
            table.insert(lines, before + 1, full)
        end
    end)
    out(string.format("objects scanned: %d", scanned))
    flush("F9 value search")
end

-- F10: count live objects per game class (to see what exists during battle)
local function classCensus()
    local counts = {}
    ForEachUObject(function(obj)
        local ok, full = pcall(function() return obj:GetFullName() end)
        if not ok or not full or full:find("Default__", 1, true) then return end
        local okc, cls = pcall(function() return obj:GetClass():GetFullName() end)
        if okc and cls and cls:find("/Script/Blossom", 1, true) then
            counts[cls] = (counts[cls] or 0) + 1
        end
    end)
    local keys = {}
    for k in pairs(counts) do keys[#keys+1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do out(string.format("%5d  %s", counts[k], k)) end
    flush("F10 Blossom class census")
end

RegisterKeyBind(Key.F9, function() ExecuteInGameThread(function() local ok, e = pcall(valueSearch); if not ok then print("[HPFinder] F9 error: " .. tostring(e) .. "\n") end end) end)
RegisterKeyBind(Key.F10, function() ExecuteInGameThread(function() local ok, e = pcall(classCensus); if not ok then print("[HPFinder] F10 error: " .. tostring(e) .. "\n") end end) end)


-- ===== F11: dump the game's own reflected classes/structs/functions =====
local function typeOf(p)
    local ok, t = pcall(function() return p:GetClass():GetFName():ToString() end)
    t = ok and t or "?"
    if t == "StructProperty" then
        local ok2, st = pcall(function() return p:GetStruct():GetFName():ToString() end)
        if ok2 then t = "struct " .. st end
    elseif t == "ObjectProperty" then
        local ok2, c = pcall(function() return p:GetPropertyClass():GetFName():ToString() end)
        if ok2 then t = "obj " .. c end
    end
    return t
end

local function reflectionDump()
    local path = "ue4ss/Mods/HPFinder/blossom_reflection.txt"
    local f = io.open(path, "w")
    if not f then print("[HPFinder] cannot open " .. path .. "\n"); return end
    local nClasses, nFuncs = 0, 0
    ForEachUObject(function(obj)
        local ok, full = pcall(function() return obj:GetFullName() end)
        if not ok or not full then return end
        local kind = full:match("^(%S+)")
        if (kind ~= "Class" and kind ~= "ScriptStruct" and kind ~= "Enum") or not full:find(" /Script/Blossom.", 1, true) then return end
        nClasses = nClasses + 1
        local name = full:match("/Script/Blossom%.(.+)$") or full
        local super = ""
        pcall(function() local sp = obj:GetSuperStruct(); if sp and sp:IsValid() then super = " : " .. sp:GetFName():ToString() end end)
        f:write(string.format("\n%s %s%s\n", kind, name, super))
        if kind == "Enum" then return end
        pcall(function()
            obj:ForEachProperty(function(p)
                f:write(string.format("    %s %s\n", typeOf(p), p:GetFName():ToString()))
            end)
        end)
        if kind == "Class" then
            pcall(function()
                obj:ForEachFunction(function(fn)
                    nFuncs = nFuncs + 1
                    local params = {}
                    pcall(function()
                        fn:ForEachProperty(function(p)
                            params[#params + 1] = typeOf(p) .. " " .. p:GetFName():ToString()
                        end)
                    end)
                    f:write(string.format("    fn %s(%s)\n", fn:GetFName():ToString(), table.concat(params, ", ")))
                end)
            end)
        end
    end)
    f:close()
    print(string.format("[HPFinder] F11 reflection dump: %d types, %d functions -> %s\n", nClasses, nFuncs, path))
end
RegisterKeyBind(Key.F11, function() ExecuteInGameThread(function() local ok, e = pcall(reflectionDump); if not ok then print("[HPFinder] F11 error: " .. tostring(e) .. "\n") end end) end)


-- ===== F12: probe the battle status widgets (ally HP text + enemy HP gauge) =====
local function txt(tb)
    local ok, t = pcall(function() return tb:GetText():ToString() end)
    return ok and t or "?"
end

local function describeImage(img, indent)
    if not img or not img:IsValid() then out(indent .. "image: <invalid>"); return end
    out(indent .. "image: " .. img:GetFullName())
    pcall(function()
        local vis = img:GetVisibility()
        out(indent .. "  visibility = " .. tostring(vis))
    end)
    pcall(function()
        local rt = img.RenderTransform
        out(string.format("%s  render scale = %.3f, %.3f  translation = %.1f, %.1f", indent, rt.Scale.X, rt.Scale.Y, rt.Translation.X, rt.Translation.Y))
    end)
    pcall(function()
        local sz = img:GetDesiredSize()
        out(string.format("%s  desired size = %.1f x %.1f", indent, sz.X, sz.Y))
    end)
    -- material on the brush, and its scalar parameters
    pcall(function()
        local brush = img.Brush
        local res = brush.ResourceObject
        if res and res:IsValid() then
            out(indent .. "  brush resource = " .. res:GetFullName())
            pcall(function()
                res.ScalarParameterValues:ForEach(function(i, e)
                    local v = e:get()
                    out(string.format("%s    scalar %s = %s", indent, v.ParameterInfo.Name:ToString(), tostring(v.ParameterValue)))
                end)
            end)
        end
    end)
end

local function probeBattleUI()
    local function each(cls, fn)
        local all = FindAllOf(cls)
        if not all then out("no " .. cls .. " instances"); return end
        for i, w in ipairs(all) do if w:IsValid() then fn(i, w) end end
    end
    each("BattleUIStatusWidgetAlly", function(i, w)
        out(string.format("ALLY[%d] %s", i, w:GetFullName()))
        pcall(function() out("  visibility = " .. tostring(w:GetVisibility())) end)
        pcall(function()
            local hp = w._gauge_set._hp_gauge
            out("  hp label = " .. txt(hp._text_gauge_label) .. " | hp value text = " .. txt(hp._text_gauge_value))
            describeImage(hp._image_gauge, "  ")
            local mp = w._gauge_set._mp_gauge
            out("  mp value text = " .. txt(mp._text_gauge_value))
        end)
    end)
    each("BattleUIStatusWidgetEnemy", function(i, w)
        out(string.format("ENEMY[%d] %s", i, w:GetFullName()))
        pcall(function() out("  visibility = " .. tostring(w:GetVisibility())) end)
        out("  name = " .. txt(w._name_text))
        pcall(function() describeImage(w._hp_gauge._image_gauge, "  ") end)
    end)
    -- data tables that hold enemy parameters (for max HP)
    local all = FindAllOf("DataTable")
    if all then
        for _, dt in ipairs(all) do
            local ok, rs = pcall(function() return dt.RowStruct:GetFName():ToString() end)
            out("DATATABLE " .. dt:GetFullName() .. "  rows=" .. tostring(rs))
        end
    end
    local seen = 0
    ForEachUObject(function(obj)
        if seen > 300 then return end
        local ok, full = pcall(function() return obj:GetFullName() end)
        if not ok or not full or full:find("Default__", 1, true) then return end
        local cls = full:match("^(%S+)") or ""
        if cls ~= "Class" and cls ~= "ScriptStruct" and not cls:find("Property") and not cls:find("Function")
            and (cls:find("Parameter") or cls:find("Table") or cls:find("RawData") or full:find("Param", 1, true) and cls:find("Data")) then
            seen = seen + 1
            out("PARAMOBJ " .. full)
        end
    end)
    flush("F12 battle UI probe")
end
RegisterKeyBind(Key.F12, function() ExecuteInGameThread(function() local ok, e = pcall(probeBattleUI); if not ok then print("[HPFinder] F12 error: " .. tostring(e) .. "\n") end end) end)


-- ===== Shift+F7: find & load the enemy parameter DataTable =====
local function describeTable(dt)
    local rs = "?"
    pcall(function() rs = dt.RowStruct:GetFName():ToString() end)
    out("FOUND " .. dt:GetFullName() .. "  rows=" .. rs)
end

local function tryLoad(path)
    local ok, obj = pcall(function() return LoadAsset(path) end)
    if ok and obj and obj:IsValid() then describeTable(obj); return obj end
    ok, obj = pcall(function() return StaticFindObject(path) end)
    if ok and obj and obj:IsValid() then describeTable(obj); return obj end
    return nil
end

local function findEnemyTable()
    -- 1) asset registry
    local regOk = pcall(function()
        local helpers = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers")
        out("AssetRegistryHelpers CDO: " .. tostring(helpers and helpers:IsValid()))
        local reg = helpers:GetAssetRegistry()
        out("registry: " .. tostring(reg))
        local results = {}
        local ok, r = pcall(function() return reg:GetAssetsByPath(FName("/Game/DataTable/Parameter"), results, true, false) end)
        out("GetAssetsByPath call ok=" .. tostring(ok) .. " ret=" .. tostring(r))
        local n = 0
        local function handle(ad)
            n = n + 1
            local pkg = "?"
            pcall(function() pkg = ad.PackageName:ToString() end)
            if n <= 400 then out("  ASSET " .. pkg) end
        end
        if type(results) == "table" then
            for k, v in pairs(results) do
                if type(v) == "userdata" then pcall(function() v:ForEach(function(i, e) handle(e:get()) end) end) end
                pcall(function() handle(v) end)
            end
        end
        out("assets listed: " .. n)
    end)
    out("registry attempt finished ok=" .. tostring(regOk))
    -- 2) guesses
    local folders = { "Battle", "Monster", "Enemy", "BattleEnemy", "Battle/Enemy", "Parameter", "" }
    local names = { "DT_BattleEnemyParameter", "DT_BattleEnemy", "DT_BattleEnemyParameterRawData", "BattleEnemyParameter",
        "DT_EnemyParameter", "DT_BattleEnemyParam", "BattleEnemyParameterRawData" }
    local hits = 0
    for _, fo in ipairs(folders) do
        for _, n in ipairs(names) do
            local base = "/Game/DataTable/Parameter/" .. (fo ~= "" and (fo .. "/") or "") .. n
            if tryLoad(base .. "." .. n) then hits = hits + 1 end
        end
    end
    out("guess hits: " .. hits)
    flush("Shift+F7 enemy table search")
end
RegisterKeyBind(Key.F7, { ModifierKey.SHIFT }, function() ExecuteInGameThread(function() local ok, e = pcall(findEnemyTable); if not ok then print("[HPFinder] Shift+F7 error: " .. tostring(e) .. "\n") end end) end)


-- ===== Shift+F8: dump DT_BattleEnemy to CSV =====
local ENEMY_DT = "/Game/DataTable/Parameter/Battle/Enemy/DT_BattleEnemy.DT_BattleEnemy"
local COLS = { "ID", "Identifier", "monster_id", "Level", "hp", "mp", "scout_factor", "getting_up_factor", "fellow", "is_strong", "overwrite_size", "exp", "gold" }
local function dumpEnemyTable()
    local dt = StaticFindObject(ENEMY_DT)
    if not dt or not dt:IsValid() then dt = LoadAsset(ENEMY_DT) end
    if not dt or not dt:IsValid() then print("[HPFinder] DT_BattleEnemy not found\n"); return end
    local f = io.open("ue4ss/Mods/HPFinder/DT_BattleEnemy.csv", "w")
    f:write("RowName," .. table.concat(COLS, ",") .. "\n")
    local n = 0
    local function cell(row, c)
        local ok, v = pcall(function() return row[c] end)
        if not ok or v == nil then return "" end
        if type(v) ~= "number" and type(v) ~= "boolean" and type(v) ~= "string" then
            local ok2, s2 = pcall(function() return v:ToString() end)
            v = ok2 and s2 or "?"
        end
        v = tostring(v):gsub(",", ";")
        return v
    end
    local ok, err = pcall(function()
        dt:ForEachRow(function(rowName, row)
            n = n + 1
            local cells = { tostring(rowName) }
            for _, c in ipairs(COLS) do cells[#cells + 1] = cell(row, c) end
            f:write(table.concat(cells, ",") .. "\n")
        end)
    end)
    f:close()
    print(string.format("[HPFinder] Shift+F8: %d rows (ForEachRow ok=%s %s)\n", n, tostring(ok), tostring(err or "")))
end
RegisterKeyBind(Key.F8, { ModifierKey.SHIFT }, function() ExecuteInGameThread(function() local ok, e = pcall(dumpEnemyTable); if not ok then print("[HPFinder] Shift+F8 error: " .. tostring(e) .. "\n") end end) end)


-- ===== Shift+F9: list every DataTable path under /Game/DataTable, then dump MonsterKind + MonsterModel =====
local function fnameStr(v)
    if v == nil then return nil end
    local ok, r = pcall(function() return v:ToString() end)
    if ok and r then return r end
    return nil
end

local function listTables()
    local f = io.open("ue4ss/Mods/HPFinder/datatable_paths.txt", "w")
    local helpers = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers")
    local reg = helpers:GetAssetRegistry()
    local results = {}
    reg:GetAssetsByPath(FName("/Game/DataTable"), results, true, false)
    local n, firstDebug = 0, true
    local function handle(ad)
        if firstDebug then
            firstDebug = false
            f:write("# debug type=" .. type(ad) .. " tostring=" .. tostring(ad) .. "\n")
        end
        local obj = fnameStr(ad.ObjectPath) or fnameStr(ad.PackageName) or fnameStr(ad.AssetName)
        if not obj then
            local ok, g = pcall(function() return ad:get() end)
            if ok and g then obj = fnameStr(g.PackageName) or fnameStr(g.AssetName) end
        end
        n = n + 1
        f:write(tostring(obj) .. "\n")
    end
    for k, v in pairs(results) do
        local okArr = pcall(function() v:ForEach(function(i, e) handle(e:get()) end) end)
        if not okArr then pcall(function() handle(v) end) end
    end
    f:write("# total " .. n .. "\n")
    f:close()
    print("[HPFinder] Shift+F9: listed " .. n .. " assets\n")
end

local function dumpTable(path, cols, outName)
    local dt = StaticFindObject(path)
    if not dt or not dt:IsValid() then pcall(function() dt = LoadAsset(path) end) end
    if not dt or not dt:IsValid() then print("[HPFinder] table not found: " .. path .. "\n"); return false end
    local f = io.open("ue4ss/Mods/HPFinder/" .. outName, "w")
    f:write("RowName," .. table.concat(cols, ",") .. "\n")
    local n = 0
    dt:ForEachRow(function(rowName, row)
        n = n + 1
        local cells = { tostring(rowName) }
        for _, c in ipairs(cols) do
            local ok, v = pcall(function() return row[c] end)
            if not ok or v == nil then v = "" elseif type(v) == "userdata" then v = fnameStr(v) or "?" end
            cells[#cells + 1] = tostring(v):gsub(",", ";")
        end
        f:write(table.concat(cells, ",") .. "\n")
    end)
    f:close()
    print("[HPFinder] dumped " .. n .. " rows of " .. path .. "\n")
    return true
end

local function findAndDumpMonsterTables()
    pcall(listTables)
    local kindCols = { "ID", "Name", "name_for_display", "rank", "model_id", "limit_hp" }
    local modelCols = { "ID", "base_model_id", "model_name", "battle_enemy_status_ui_pos_offset_z" }
    -- read paths from the listing to find exact table names
    local paths = {}
    local f = io.open("ue4ss/Mods/HPFinder/datatable_paths.txt", "r")
    if f then for line in f:lines() do paths[#paths + 1] = line end f:close() end
    local function pick(pattern)
        for _, p in ipairs(paths) do if p:find(pattern) then return p end end
    end
    local function toObjPath(p)
        if not p or p:find("%.") then return p end
        local leaf = p:match("([^/]+)$"); return p .. "." .. leaf
    end
    local kind = toObjPath(pick("DT_MonsterKind$") or pick("DT_MonsterKind[^/]*$"))
    local model = toObjPath(pick("DT_MonsterModel$") or pick("DT_MonsterModel[^/]*$"))
    print("[HPFinder] kind table: " .. tostring(kind) .. " | model table: " .. tostring(model) .. "\n")
    if not kind then kind = "/Game/DataTable/Parameter/Monster/DT_MonsterKind.DT_MonsterKind" end
    if not model then model = "/Game/DataTable/Parameter/Monster/DT_MonsterModel.DT_MonsterModel" end
    pcall(dumpTable, kind, kindCols, "DT_MonsterKind.csv")
    pcall(dumpTable, model, modelCols, "DT_MonsterModel.csv")
end
RegisterKeyBind(Key.F9, { ModifierKey.SHIFT }, function() ExecuteInGameThread(function() local ok, e = pcall(findAndDumpMonsterTables); if not ok then print("[HPFinder] Shift+F9 error: " .. tostring(e) .. "\n") end end) end)


-- ===== Shift+F10: generic dump (all columns) of tables listed in dump_tables.txt =====
local function genericDump()
    local f = io.open("ue4ss/Mods/HPFinder/dump_tables.txt", "r")
    if not f then print("[HPFinder] dump_tables.txt missing\n"); return end
    for line in f:lines() do
        local path = line:gsub("%s+$", "")
        if path ~= "" then
            if not path:find("%.") then path = path .. "." .. path:match("([^/]+)$") end
            local dt = StaticFindObject(path)
            if not (dt and dt:IsValid()) then pcall(function() dt = LoadAsset(path) end) end
            if dt and dt:IsValid() then
                local cols = {}
                pcall(function()
                    eachProp(dt.RowStruct, function(name) cols[#cols + 1] = name end)
                end)
                local outName = (path:match("^/Game/(.-)%.") or path):gsub("/", "__") .. ".csv"
                local o = io.open("ue4ss/Mods/HPFinder/" .. outName, "w")
                o:write("RowName," .. table.concat(cols, ",") .. "\n")
                local n = 0
                dt:ForEachRow(function(rn, row)
                    n = n + 1
                    if n > 3000 then return end
                    local cells = { tostring(rn) }
                    for _, c in ipairs(cols) do
                        local ok, v = pcall(function() return row[c] end)
                        if not ok or v == nil then v = "" elseif type(v) == "userdata" then v = fnameStr(v) or "?" end
                        cells[#cells + 1] = tostring(v):gsub("[,\r\n]", ";")
                    end
                    o:write(table.concat(cells, ",") .. "\n")
                end)
                o:close()
                print(string.format("[HPFinder] dumped %s (%d rows, %d cols)\n", path, n, #cols))
            else
                print("[HPFinder] not found: " .. path .. "\n")
            end
        end
    end
    f:close()
end
RegisterKeyBind(Key.F10, { ModifierKey.SHIFT }, function() ExecuteInGameThread(function() local ok, e = pcall(genericDump); if not ok then print("[HPFinder] Shift+F10 error: " .. tostring(e) .. "\n") end end) end)

print("[HPFinder] loaded. F7 = pawn scan, F8 = monster/battle scan, F9 = value search, F10 = class census, F11 = reflection dump, F12 = battle UI probe, Shift+F7 = enemy table search, Shift+F8 = dump enemy table, Shift+F9 = monster tables\n")
