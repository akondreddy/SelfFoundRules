# Self-Found Rules

A personal self-found ruleset for World of Warcraft Classic, TBC,
Mists of Pandaria Classic and Warcraft Forever.

No permadeath. No gear restrictions. No talent restrictions.
Just the one thing: everything you have, you found yourself.

## Rules

**Blocked:**
- Auction House
- Sending mail, and taking anything out of player-sent mail
- Trading with other players
- Guild bank

**Allowed:**
- NPC and system mail — quest rewards, profession deliveries,
  reputation rewards and Blizzard restorations all arrive this way
- Grouping and dungeons
- Professions
- Talents
- Any gear quality
- Dying

This mirrors the Old School RuneScape Ironman model: you can
play *with* people, you just can't take anything from them.

## Why

WoW has no self-found mode outside Hardcore realms, where it comes
bundled with permadeath. This separates the two.

## Installation

1. Download the latest release
2. Extract into the AddOns folder of whichever client you play. Each
   one has its own, and the addon has to be installed in each
   separately:
   ```
   World of Warcraft/_classic_era_/Interface/AddOns/    # Classic Era
   World of Warcraft/_anniversary_/Interface/AddOns/    # TBC Anniversary
   World of Warcraft/_forever_/Interface/AddOns/        # Warcraft Forever
   World of Warcraft/_classic_/Interface/AddOns/        # MoP Classic
   ```
3. The folder structure should look like:
   ```
   AddOns/SelfFoundRules/SelfFoundRules.toc
   AddOns/SelfFoundRules/*.lua      (Core, Screenshots, Journal, Rules, Mail, Runs, Export, Commands)
   ```
4. Restart WoW or `/reload`

## Commands

| Command | Does |
|---|---|
| `/sfr` | Status — level started, blocks, violations, resets |
| `/sfr log` | Violation log for the current run |
| `/sfr strict` | Toggle auto-close vs warn-only |
| `/sfr pause` | Suspend enforcement (actions still logged) |
| `/sfr screenshots` | Toggle automatic level-up screenshots |
| `/sfr declare <what>` | Log a break the addon didn't catch. Permanent |
| `/sfr reset <message>` | Archive the run and start over. Message required |
| `/sfr resets` | History of archived runs |
| `/sfr history` | The chronicle - every level, with rules in force at the time | 
| `/sfr history <level>` | Every recorded field for that level |
| `/sfr show <n>` | Full detail of archived run #n |
| `/sfr export` | Print the record as a plain-text document |

## How enforcement works

**Strict mode (default):** the Auction House, trade and guild bank
windows close the instant they open, with a warning and a sound.

**Mail is handled differently.** The mailbox always opens, whatever the
mode, because Classic and TBC use NPC mail for quest rewards,
profession deliveries and reputation rewards — closing it outright
would lock those out. Instead, the addon warns when player-sent mail is
sitting in the inbox, and logs a violation only if you take an item or
gold out of it. NPC mail is untouched.

**Backstop:** hooks on `TakeInboxItem`, `TakeInboxMoney`, `AcceptTrade`,
`PlaceAuctionBid`, `StartAuction`, and guild bank withdrawals log an
actual violation if something slips through.

**Limitation:** this is a client-side addon. It cannot stop the server
from processing an action, and disabling the addon removes all of it.
It is designed to prevent accidents and make deliberate breaks visible
and permanent — not to be unbreakable.

## Resets

Resets work like git commits. Each one requires a message and archives
a full snapshot of the run being ended: start level, end level, block
count, and the complete violation log.

```
/sfr reset fresh start after the Deadmines group handed me a drop
```

## Export

`/sfr export` renders the whole record as a tab-separated plain-text
document: a header block identifying the character, then one table per
kind of record — `[level]`, `[gap]`, `[reset]`, `[run]`, `[violation]`.

Each table carries its own column-name line, so a reader matches
columns by name and new fields don't break an older parser. An empty
cell means the field was never recorded, which is deliberately
different from a zero — a run archived before the block breakdown
existed shows empty counters rather than claiming three measurements
that were never taken.

Right now this prints to chat, which truncates it. The record itself
lives in `SavedVariables/SelfFoundRules.lua`, which is the practical
way to get the whole thing out.

## Screenshots

When you level up, the addon asks the game to take a screenshot a
couple of seconds later — long enough for the level-up banner to be on
screen. This is on by default; `/sfr screenshots` turns it off.

Pictures go to your WoW client's normal `Screenshots/` folder, in the
usual format. **Nothing is uploaded anywhere**, and the addon never
reads, renames or moves the files — it can't. It only records that it
asked, and whether the game said the shot succeeded.

That record lives alongside the level entry in your history, so a
future journal tool can match pictures to milestones by timestamp.

## Data

Stored per character in `SFR_Data` via `SavedVariablesPerCharacter`.
Your other characters are unaffected.

## License

MIT