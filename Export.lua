--[[-------------------------------------------------------------------
    Export.lua

    Turns SFR_Data into a plain-text document you can copy out of the
    game. This is the only way the chronicle leaves one Wine prefix, and
    the only thing the Adventurer's Journal will ever read, so the format
    below is a contract -- not an implementation detail.

    FORMAT
    ------
    Line 1 is "SFR-EXPORT<tab><version>". A reader that does not know the
    version must refuse the file rather than guess at it.

    Then a header block of "key<tab>value" lines, then one section per
    kind of record:

        [level]
        <column names, tab separated>
        <row, tab separated>
        ...

    Tab separated, one record per line. Tab is safe because a tab cannot
    be typed into WoW's chat box, so no stored string can contain one --
    that is a property of how the data gets in, not a convention we hope
    holds. Newlines are safe for the same reason.

    Every section carries its own column-name line, so a reader matches
    columns by name and adding a field later does not break an older
    parser. Two adjacent tabs mean the field was absent.

    One table per kind, because a level row and a reset row do not share
    columns. Runs are their own table, and the CURRENT run is a row in it
    with an empty resetTime -- so "the open run" is not a special case for
    the reader, just the one that has not ended.

    Loads after Runs.lua (it reads what Runs archives) and before
    Commands.lua (which calls it).
-------------------------------------------------------------------]]--

local ADDON, SFR = ...

local Say = SFR.Say

-- Bumped only when a reader written for the old number would MISREAD the
-- new one -- not when a column is added. Separate from SFR_Data.schema,
-- which versions the saved table, not this document.
local FORMAT_VERSION = 1

local SEP = "\t"

----------------------------------------------------------------------
-- Line building
----------------------------------------------------------------------

-- One tab-separated line from any number of values.
--
-- table.concat throws on nil, and nil is exactly what an absent field
-- looks like, so every value is normalised first. select("#", ...)
-- rather than #t, because the argument list genuinely has holes and the
-- length operator is undefined on those.
local function Row(...)
    local n = select("#", ...)
    local cells = {}
    for i = 1, n do
        local v = select(i, ...)
        cells[i] = (v == nil) and "" or tostring(v)
    end
    return table.concat(cells, SEP)
end

----------------------------------------------------------------------
-- Sections
----------------------------------------------------------------------

-- Each of these appends its lines to `out`, which is a plain array of
-- strings joined once at the end. Building the document with `..` in a
-- loop would rebuild the whole string on every entry.

local function WriteHeader(out)
    table.insert(out, Row("SFR-EXPORT", FORMAT_VERSION))

    -- key/value rather than a column table, because this block describes
    -- the document rather than listing records. An account-wide export
    -- later is several of these blocks, not a different format.
    table.insert(out, Row("character", UnitName("player")))
    table.insert(out, Row("realm", GetRealmName()))
    table.insert(out, Row("exportedAt", time()))
    table.insert(out, Row("schema", SFR_Data.schema))
    -- GetAddOnMetadata moved into C_AddOns on newer clients and was removed
    -- as a global. Ask for whichever exists; an absent version is an empty
    -- cell, not an error.
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    table.insert(out, Row("addonVersion", meta and meta(ADDON, "Version")))

    -- Where the record honestly starts. Levels below this were played but
    -- never observed, and a reader needs to know that rather than
    -- concluding the character sprang into being at this level.
    local b = SFR_Data.historyBegins or {}
    table.insert(out, Row("historyBeginsLevel", b.level))
    table.insert(out, Row("historyBeginsTime", b.time))
end

local function WriteLevels(out)
    table.insert(out, "")
    table.insert(out, "[level]")

    table.insert(out, Row("level", "time", "zone", "build", "expansion", "project", "played", "rules", "evidence",
        "shotTrigger", "shotStatus", "shotCompletedAt"))

    for _, v in ipairs(SFR_Data.history) do
        if v.kind == "level" then
            local s = v.screenshot
            table.insert(out, Row(v.level, v.time, v.zone, v.build, v.expansion, v.project, v.played, v.rules, v.evidence, 
            s and s.trigger or nil, s and s.status or nil, s and s.completedAt or nil))
        end
    end
end

local function WriteGaps(out)
    table.insert(out, "")
    table.insert(out, "[gap]")

    table.insert(out, Row("level", "time", "zone", "build", "expansion", "project", "played", "rules", "evidence",
        "from", "to"))

    for _, v in ipairs(SFR_Data.history) do
        if v.kind == "gap" then
            -- detail can be absent on older entries; the guard keeps the
            -- reads below from throwing and leaves the cells empty.
            local d = v.detail or {}
            table.insert(out, Row(v.level, v.time, v.zone, v.build, v.expansion, v.project, v.played, v.rules, v.evidence,
                d.from, d.to))
        end
    end
end

local function WriteResets(out)
    table.insert(out, "")
    table.insert(out, "[reset]")

    table.insert(out, Row("level", "time", "zone", "build", "expansion", "project", "played", "rules", "evidence",
        "message", "run"))

    for _, v in ipairs(SFR_Data.history) do
        if v.kind == "reset" then
            local d = v.detail or {}
            table.insert(out, Row(v.level, v.time, v.zone, v.build, v.expansion, v.project, v.played, v.rules, v.evidence,
                d.message, d.run))
        end
    end
end

local function WriteRuns(out)
    table.insert(out, "")
    table.insert(out, "[run]")

    -- `violations` is a COUNT here; the violations themselves are in
    -- [violation], keyed by the same run number. One fact, one place.
    --
    -- `wasClean` is the only boolean in the format: a literal "true" or
    -- "false", not 1/0 or yes/no.
    table.insert(out, Row("run", "message", "startedLevel", "startedTime",
        "resetLevel", "resetTime", "resetZone",
        "blocks", "blocksClosed", "blocksWarned", "blocksFailed",
        "violations", "wasClean", "historyAt"))

    -- Runs that have ENDED. The index is the run number -- the same value
    -- ArchiveAndReset writes into the reset event's detail.run.
    --
    -- The sub-counters are deliberately NOT defaulted to 0. They are
    -- absent on runs archived before the breakdown existed, and an empty
    -- cell says "not recorded" where a 0 would claim a measurement that
    -- was never taken. (/sfr show prints them as 0; the export should not
    -- repeat that.)
    for i, r in ipairs(SFR_Data.resets) do
        table.insert(out, Row(i, r.message, r.startedLevel, r.startedTime,
            r.resetLevel, r.resetTime, r.resetZone,
            r.blocks, r.blocksClosed, r.blocksWarned, r.blocksFailed,
            #(r.violations or {}), r.wasClean, r.historyAt))
    end

    -- The run still in progress. It is a row here rather than a special
    -- case elsewhere, so a reader handles one shape. The EMPTY resetTime
    -- is what marks it as open -- that is load-bearing.
    --
    -- startedTime is formatted the way the archive formats it, so the
    -- column holds one type. date() with nil would return the CURRENT
    -- time and silently fabricate a start date, hence the guard.
    local s = SFR_Data.started or {}
    table.insert(out, Row(
        #SFR_Data.resets + 1,
        nil,                    -- no message: one is written at reset
        s.level,
        s.time and date("%Y-%m-%d %H:%M", s.time) or nil,
        nil, nil, nil,          -- resetLevel / resetTime / resetZone
        SFR_Data.blocks, SFR_Data.blocksClosed,
        SFR_Data.blocksWarned, SFR_Data.blocksFailed,
        #SFR_Data.violations,
        #SFR_Data.violations == 0,
        #SFR_Data.history))
end

local function WriteViolations(out)
    table.insert(out, "")
    table.insert(out, "[violation]")

    -- `run` is not stored on the entry -- it comes from WHERE the entry
    -- lives, so it is supplied here rather than read off v.
    --
    -- NOTE: `time` here is a formatted string from Stamp(), not the Unix
    -- integer that [level] uses. Same column name, different type.
    table.insert(out, Row("run", "time", "level", "zone", "what", "evidence"))

    -- Archived runs first, so the section reads oldest to newest.
    -- `or {}` because an archive from before the field existed has none,
    -- and ipairs over an empty table is simply zero iterations.
    for i, r in ipairs(SFR_Data.resets) do
        for _, v in ipairs(r.violations or {}) do
            table.insert(out, Row(i, v.time, v.level, v.zone, v.what, v.evidence))
        end
    end

    -- The open run has no archive number yet, so it gets the one it WILL
    -- be given. Whether it is still open is answered by the empty
    -- resetTime in [run], not here.
    local current = #SFR_Data.resets + 1
    for _, v in ipairs(SFR_Data.violations) do
        table.insert(out, Row(current, v.time, v.level, v.zone, v.what, v.evidence))
    end
end

----------------------------------------------------------------------
-- Assembly
----------------------------------------------------------------------

local function BuildExport()
    local out = {}
    WriteHeader(out)
    WriteLevels(out)
    WriteGaps(out)
    WriteResets(out)
    WriteRuns(out)
    WriteViolations(out)
    return table.concat(out, "\n")
end

----------------------------------------------------------------------
-- Exports
----------------------------------------------------------------------

-- Deliberately no UI yet. BuildExport returns a string; print it from a
-- slash command first and read the shape before building a frame to hold
-- it. Format bugs and EditBox bugs are much easier to tell apart when
-- they cannot happen at the same time.
SFR.BuildExport = BuildExport
