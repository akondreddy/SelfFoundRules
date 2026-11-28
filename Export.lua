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
    -- TODO: character, realm, exported-at, and anything else that
    -- identifies WHOSE record this is. UnitName("player") and
    -- GetRealmName(). Design it so an account-wide export later is
    -- several of these blocks rather than a different format.
    --
    -- TODO: historyBegins -- the level the record honestly starts at.
    -- A reader needs it to know that earlier levels were played but
    -- never observed.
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
    -- TODO: one row per entry in SFR_Data.resets -- these are the runs
    -- that have ENDED. Carry the counters (blocks, blocksClosed,
    -- blocksWarned, blocksFailed), startedLevel, startedTime,
    -- resetLevel, resetTime, resetZone, wasClean, historyAt.
    --
    -- Then one final row for the run still in progress, built from
    -- SFR_Data.started and the live counters, with resetTime empty.
    --
    -- Note the sub-counters are absent on runs archived before they
    -- existed. An empty cell says "not recorded"; a 0 would claim a
    -- measurement that was never taken.
end

local function WriteViolations(out)
    -- TODO: violations live in two places -- SFR_Data.violations for the
    -- current run, and inside each SFR_Data.resets[i].violations for the
    -- archived ones. Flatten both into one table with a column saying
    -- which run each belongs to.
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
