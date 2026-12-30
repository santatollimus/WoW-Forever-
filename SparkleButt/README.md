<div align="center">

# SparkleButt 🐉

### Six surprisingly capable magical traveling companions.

**Quest navigation · Six companion looks · Live 3D wardrobe · SparkleRadar · Combat Panel · SparkleBag · SparkleWand · Custom waypoints · Snack Heart**

*An accessibility-minded companion addon built for WoW Forever, powered by StarfallTrail navigation.*

**Current build:** v0.6.57 (Combat Panel + Radar deduplication test) · **WoW Forever interface:** 16001

</div>

---

## Meet your new co-pilot

SparkleButt is a small animated magical companion that stays with your character, helps guide you along quest routes, and makes it easier to identify the creatures around you without clicking through every target. Choose from dragon whelps, or a Sprite Darter. Your companion even comes down for a snack.

### What your companion can do

| 🧭 **Find your way** | 🐉 **Stay by your side** |
|:---|:---|
| **Auto** follows StarfallTrail navigation and settles beside you when you arrive. **Chase** actively follows a route. | **Pet** keeps SparkleButt nearby. He animates between positions instead of abruptly teleporting. |
| 🔎 **SparkleRadar** | 🎯 **Target range** |
| Sweep your mouse over players and creatures to print readable, color-coded information in chat—no click needed. | SparkleButt's **range aura** glows green when your target is in range, amber when it is a few steps away, and red when it is too far. No numbers, every navigation mode, and the quest glow is untouched. |
| 📍 **Go wherever you want** | 🟡 **Quest hints** |
| **Alt + left-click** anywhere on your world map to set a custom destination. SparkleButt leads you there, then returns to your quest route. | A yellow quest indicator flags mouseover creatures with **readable, unfinished** quest objectives. |
| 💚 **A bit of personality** | ✨ **A smooth little flyer** |
| Click the **hollow pink heart above the wardrobe button** or use `/sb snack` to give SparkleButt a treat. The heart fills during the snack animation, then becomes hollow again. | SparkleButt flies between guiding and Pet positions rather than abruptly teleporting. |
| 🪙 **SparkleBag** | 💜 **SparkleWand** |
| Open your bank and press the silver SparkleBag control **once** to deposit matching items from your backpack and equipped bags. | Enable the **plum-purple SparkleWand control** for right-click wand shooting on hostile mouseover targets. Turn it off to restore ordinary right-click behavior. |
| 💬 **Player interactions** | ⚔️ **Combat Panel** |
| Right-click a player name printed by SparkleRadar to open the game’s native player menu. Full-name whispers are supported. | Optional, movable health-bar rows for engaged enemies exposed by the game client; highlights your current target. |

### Meet the companion wardrobe

**Six appearances, one familiar companion system.** Open the full wardrobe with `/sb wardrobe`, where you can select a look and see a **live, front-facing 3D model preview** with a matching glow effect. Your selected look is saved for future sessions.

| Companion | Appearance and aura |
|:---|:---|
| 🟢 **Emerald Whelp** | The original little green dragon and green glow |
| 🔴 **Crimson Whelp** | Red dragon with a vivid red glow |
| 🔵 **Azure Whelp** | Blue dragon with a stronger, cool azure glow |
| ⚫ **Dark Whelp** | Dark dragon with warm orange glow |
| 🟤 **Bronze Whelp** | Bronze-colored dragon with light golden glow |
| 🌸 **Sprite Darter** | Colorful faerie dragon with pink glow |

The small **color-changing wardrobe button above Auto** cycles through these looks in that exact order and returns to Emerald after Sprite Darter. Its indicator colors are deliberately separate from the glow colors. The wardrobe preview is a helpful approximation; real-world lighting may differ from the preview window.

**Wardrobe status:** All six model choices and the 3D preview were tested visually in WoW Forever in v0.6.45.

> **Rare & elite alerts:** Special alerts are implemented, but the rare-spawn alert has not yet been verified in a live encounter.

## Eleven compact controls

| Control | What it does |
|:---|:---|
| ❤️ **Snack Heart** | Above the wardrobe: click the hollow heart to feed your companion; it fills briefly during the animation |
| 🌈 **Wardrobe** | Cycle all six companion looks; button color shows your current selection. Use `/sb wardrobe` for the full 3D preview menu |
| 🔵 **Auto** | Navigate automatically; return to Pet position at the destination |
| 🟢 **Chase** | Follow the current navigation route |
| 🟡 **Pet** | Stay next to your character |
| 📏 **Target Range** | Turn the **range aura** on or off |
| 🟠 **SparkleRadar** | Switch mouseover identification on or off independently |
| ⚫ **Off** | Turn off both SparkleButt and SparkleRadar |
| 💜 **SparkleWand** | Plum-purple toggle; enables or disables right-click wand shooting for wand-equipped classes |
| 🟥 **Panel** | Gray square when off, dark red when on; enables combat-only enemy health rows |
| ⚪ **SparkleBag** | While your personal bank is open, deposit inventory items whose item types were already in your bank |

## Your adventure, your destination: custom waypoints 📍

Questing is only part of the journey. Want to visit a town, stop at a merchant, or explore somewhere off the planned route? **Open the world map, hold Alt, and left-click your destination.** SparkleButt temporarily follows your custom waypoint instead of the active quest route.

When you arrive, the custom waypoint clears and **normal quest navigation resumes**. Want to change your mind along the way? Type `/sb clear` to cancel the waypoint and return to quest navigation.

You can also enter a location manually with `/sb waypoint MAPID X Y` (map ID and percentage coordinates). The feature requires the included **StarfallTrail integration changes**; the unmodified StarfallTrail addon alone does not provide this custom-waypoint bridge.

## SparkleBag: one-click bank deposits 🪙

Open your **personal bank** and click the **silver SparkleBag control**, immediately below **Off** in SparkleButt’s selector. SparkleBag checks your bank, then automatically tries to deposit matching items from your **backpack and bags 1–4**, one stack at a time, from a single button press.

**Only item types already stored in the bank when you press the button qualify.** Unmatched inventory items stay in your bags. SparkleBag uses existing bank stacks or available bank slots as the game permits, and stops quietly when no more eligible transfers remain. It also stops if the bank closes or an item fails to leave inventory.

**Test status:** Multiple matching stacks were successfully deposited with one click in WoW Forever using v0.6.37. This is a newly tested feature; please report unusual banking behavior. SparkleBag does not automatically run merely because you open the bank.

## SparkleWand: right-click wand shooting 💜

The **plum-purple control immediately below SparkleBag** toggles SparkleWand independently from SparkleButt’s navigation modes. When enabled and a wand is equipped, **right-clicking a hostile mouseover target initiates the wand’s Shoot attack** instead of the normal melee right-click. It is intended for wand-using **Mages, Priests, and Warlocks**. A dim plum button indicates the feature is off; your on/off choice is saved between sessions.

**Combat behavior:** In-game testing of v0.6.46 confirmed that SparkleWand works, including the spell-interruption scenario that motivated its development. The addon uses secure bindings, so **changing the toggle during combat may not take effect until combat ends**. The actual wand attack still depends on game mechanics, range, and having a usable wand equipped.

**Important:** Disable or remove **AutoWand** (and other addons that override right-click / `BUTTON2`) before using SparkleWand. They can conflict with the same right-click binding.

## Snack Heart: a treat in one click ❤️

The **small hollow pink heart above the wardrobe color button** triggers the existing companion snack animation. Click once to give SparkleButt a treat and enjoy the accompanying hearts and chat reactions. The heart fills while the animation plays, then returns to a hollow outline so you can feed him again. Your companion needs to be enabled for snacks. The original `/sb snack` command still works.

## Combat Panel: engaged enemies at a glance ⚔️

**New in v0.6.51–v0.6.57.** Click the small **Panel** square in SparkleButt’s selector to enable a compact, combat-only display of enemy names, levels (when available), and health bars. **Gray = off; dark red = on.** The panel is **off by default** and its enabled state is saved. It has no permanent background tray during normal use.

- **Nameplate-first collection:** the panel uses visible nameplate units to represent distinct enemies. v0.6.57 prioritizes those units to avoid duplicate rows caused by overlapping target and party-target references.
- **Conservative fallback:** when no qualifying nameplates are visible, it can show a single eligible target or party/raid target rather than risking duplicated enemies.
- **Current-target highlight:** a gold border identifies your selected target when the client exposes enough information to match it.
- **Display only:** rows do not target enemies or perform combat actions. Health bars use native WoW status bars to handle protected health values.
- **Movable and persistent:** use `/sb panel` to show positioning mode, drag the panel, then type `/sb panel` again. Its location persists across sessions.

**Diagnostics:** `/sb panel status` prints the panel's enabled/combat/positioning state and available enemy count. `/sb panel test` toggles **three synthetic enemy rows** for layout testing without combat. Turn test mode off again before normal use.

**Known limits:** the game only exposes some nearby units. Enemies with no visible nameplate or accessible target token may not appear; combat and health information can be restricted. **A successful deduplication test does not establish complete enemy detection.** SparkleRadar itself may not behave as expected in dungeons; dungeon Radar coverage is not verified for this build. The v0.6.57 ZIP is labeled **TEST** and should be validated in WoW Forever before being called a stable release.

## SparkleRadar, at a glance

Hover over a character or creature and SparkleButt can print its name, level (`Lv`), and available type/class information. Players use familiar WoW class colors; hostile and friendly creatures use reaction coloring. Different creatures with the same name are tracked separately where unit GUIDs are available.

**Quest objective?** A yellow indicator appears before the name when an unfinished objective is readable. **Quest already complete?** No quest indicator.

**Player interaction:** Right-click a player’s name in a SparkleRadar chat message to open WoW Forever’s normal player interaction menu. Choose **Whisper** to address the full displayed player name. Player menus and full-name whispers have been verified in game.

**Creatures:** Creature names are informational rather than clickable menu links. The native creature menu required a currently targeted creature in testing, so the experimental chat-menu feature was removed.

Radar checks visible unit tokens for rare spawns; it cannot detect unseen creatures. Detected rares trigger companion shimmer.

## Prerequisites

Install all three dependencies before using SparkleButt's quest navigation:

- **Questie** — provides quest tracking data for the navigation workflow.
- **QuestieDB** — **required library** for the Questie-based quest data functionality. Install it alongside Questie.
- **StarfallTrail** — provides route navigation for SparkleButt. Download the original from PXPerfect Mike and apply the separately provided SparkleButt integration changes.

## Getting started

1. Install **Questie**, **QuestieDB**, and the **original StarfallTrail** from its creator; apply the separately provided SparkleButt integration changes.
2. Place `SparkleButt` in your WoW Forever `Interface/AddOns` directory.
3. Reload the game (`/reload`) and use the in-game selector or commands below. The **Snack Heart** sits above the wardrobe cycle button; the wardrobe button sits above **Auto**. The selector also includes the plum-purple **SparkleWand** toggle, the gray/dark-red **Panel** square, and the silver **SparkleBag** button. SparkleBag requires an open personal bank.

```text
/sb wardrobe             Open the six-companion 3D preview menu
/sb look azure           Select a look by name (e.g., emerald, crimson, azure)
/sb auto                 Automatic navigation
/sb chase                Follow the current route
/sb pet                  Stay beside the player
/sb petside left         Place Pet on the left
/sb petside right        Place Pet on the right
/sb radar on             Enable mouseover identification
/sb radar off            Disable mouseover identification
/sb panel                Toggle Combat Panel positioning and dragging
/sb panel status         Print Combat Panel diagnostic status
/sb panel test           Toggle three synthetic test rows
/sb range [on|off]       Toggle the range aura (/sb text still works)
/sb range 1-100          Range aura opacity (default is 70)
/sb waypoint MAPID X Y   Set a custom destination by coordinates
/sb clear                Cancel a custom waypoint
/sb snack                Give SparkleButt a snack
/sb off                  Disable dragon and Radar
/sb status               Show current settings
```

## Good to know

- **Wardrobe preview uses an in-game model frame:** colors and light levels can look different from the flying companion in the world.
- **Target range is approximate:** aura colors come from tested range thresholds, **not exact yards**.
- **Mouseover-only Radar:** players and creatures are supported; herb, mining, and chest identification is **not included** in this release. Dungeon behavior still needs verification.
- **SparkleWand:** Disable AutoWand and other conflicting right-click binding addons; combat lockdown defers toggle binding updates until combat ends.
- **Snack Heart:** Requires an active companion, and `/sb snack` remains available.
- **Combat Panel:** Off by default; only exposes enemies reported by available client unit tokens and nameplates. Use `/sb panel test` for layout diagnosis. v0.6.57 is a test build.
- **StarfallTrail is required.** Our integration allows navigation calculations to continue when its visible ground trail is turned off and supplies the custom-waypoint bridge.
- **SparkleBag requires an open personal bank** and available bank capacity; it will not deposit item types absent from the bank at the start of the action.
- **Treasure Nose is shelved:** no autonomous gathering-node tracking is claimed.
- Earlier builds were field-tested for navigation, Radar, player interaction menus, full-name whispers, one-click SparkleBag deposits, all six companion models, the wardrobe preview, the Snack Heart, and SparkleWand right-click attacks. v0.6.57 includes an in-progress Combat Panel with nameplate-first deduplication; complete in-game validation remains outstanding. Rare-spawn alerts also still need verification.

## Credits & collaboration

**Created by Santa Nicholas with Murphy** through iterative design and in-game testing.

**StarfallTrail** is an independent addon by **PXPerfect Mike**. SparkleButt uses it for navigation and provides integration changes for custom waypoints and invisible-route operation. The supplied v0.6.57 test ZIP contains both `SparkleButt/` and a `StarfallTrail/` directory with integration files; when publishing, preserve the original author’s attribution and check distribution permissions. Users can obtain StarfallTrail from its original creator and apply the integration changes.

Feedback, bug reports, and code review are welcome—especially from **PXPerfect Mike**.

---

<div align="center"><strong>Built for adventures, little discoveries, and the occasional snack. 💚</strong></div>

## v0.6.76 test build
- Six themed speech bubbles; existing snack dialogue retained and expanded. `/sb bubble on`, `off`, `test`, or `radar` (simulated shimmer).
- Retired Wisp selections migrate to Crimson.
- Rare portrait cards replaced by companion shimmer; detection, chat and sound retained.
- Quest navigation unchanged. Clean external addon files required; no patches to dependencies.
- Starfall Trail API integration thanks to Pixel Perfect Mike.
- In-game validation pending. Shimmer uses existing SparkleButt glow assets; ABR source was unavailable.

## v0.6.77 test build
- Rare shimmer uses ABR native loot particle model 165434, smooth 0.35-second pulse, 8% expansion and 80% intensity; size adapted to companion. Texture fallback retained if loading fails. No ABR dependency.
- Test: `/sb bubble radar`. Quest bridge and radar detection unchanged.

### 0.6.79 - Party recovery awareness (test)
Natural, class-colored local recovery dialogue; food and drink suggestions outside combat; combined party alerts and recovery acknowledgement. Party announcements are opt-in via `/sb mana party on`. Test commands (`/sb mana test`, `/sb mana test food`, `/sb mana test group`) never send party messages. `/sb mana off` disables recovery awareness; `/sb mana health off` disables food suggestions. Mana threshold inherits ABR when available; food threshold defaults to 55%. Quest navigation is unchanged. Live client chat permissions and aura detection require testing.

### 0.6.80 - Mana alerts read ABR
SparkleButt no longer measures mana. It reads ABR's existing low-mana alert (the blue party outline) and reacts with a themed speech bubble, plus an optional party chat line (`/sb mana party on`, out of combat only). ABR owns the threshold and on/off switch (`/abr mana`); ABR is not modified. If the client restricts the outline's value, SparkleButt shows a themed bubble that the game shows exactly when ABR's outline shows; party chat cannot be sent in that case. `/sb mana status` reports what was read for each party slot. The 0.6.79 food/health suggestions are removed.

### 0.6.81 - Readable mana bubble
Mana bubble text enlarged to 15 pt; bubble 220x52.

### 0.6.82 - Native-style bubbles
All SparkleButt speech bubbles use the game chat-bubble frame, fill and tail, lightly tinted by theme; theme-colored 15 pt text.

### 0.6.83 - Ready to go
After a low-mana alert, SparkleButt announces when that friend is topped off again (bubble, plus party chat if `/sb mana party on`), or "Everyone's topped off. Onward!" when the whole group has recovered. Ready level defaults to 95% (`/sb mana ready 50-100`). Low-mana still comes from ABR. When the client restricts mana values, a "ready to go" bubble appears for a friend who is drinking once they reach the ready level (needs a readable Drink buff; `/sb mana status` reports it). `/sb mana test ready` previews it.

### 0.6.84 - Party chat
Party chat is on by default (`/sb mana party off` to silence) and is sent the same way Questie sends its announcements. Messages no longer get dropped when the speech bubble is busy.

### 0.6.85 - Scope cleanup
Removed drink start/stop chat (out of scope). Mana reading no longer requires a readable power type. `/sb mana probe` reports which mana values the client lets addons read.

### 0.6.86 - Original scope only
Mana feature reduced to: ABR low-mana alert -> themed SparkleButt speech bubble + party chat notification (one friend, or a group line when several are low). Ready/recovery messages, mana reading, drink tracking and the probe are removed. `/sb mana status` shows, per party slot, whether ABR's alert is ON/off or hidden by the client.

### 0.6.87 - Outline triggers chat
ABR's blue outline is the only input: when it lights for a party member, SparkleButt's bubble shows and a party chat message is sent.

### 0.6.88 - Speech to party
When in a party, every line SparkleButt says in his bubble (snack, rare find, commentary, mana when readable) is also posted to party chat as "[SparkleButt] ...". Test commands never post. `/sb bubble party off` turns it off. The ABR-outline mana bubble cannot post: its visibility comes from ABR's outline, which the client hides from addon code.

### 0.6.89 - Party chat removed
All party chat posting removed. SparkleButt speaks only in his bubble (and local chat for mana). The mana bubble follows ABR's low-mana outline.

### 0.6.90 - Radar faction
SparkleRadar lines end with [Alliance] (blue) or [Horde] (red) for players and faction NPCs. Neutral units are unchanged.

### 0.6.91 - Manual mode
`/sb manual`, or click the Auto dot to flip Auto <-> Manual. Manual starts as Pet. Alt+click the world map (or `/sb waypoint MAPID X Y`) and SparkleButt flies to that waypoint, then stays in Pet mode beside you instead of moving on to the next quest. The next Alt+click sends him again. Auto is unchanged. The Auto dot tooltip shows which one is active.

### 0.6.92 - Alt+click on map markers
Alt+click now sets a waypoint even when clicking on a map marker (quest pins, flight points, town icons), not only on blank map.

### 0.6.93 - Lead back to your corpse
In Auto and Manual, after you release your spirit SparkleButt sets a waypoint on your corpse and leads your ghost back to it. While still dead on the ground he waits beside you as before. On resurrection the corpse waypoint is cleared: Auto returns to your quests; Manual restores the waypoint you had set before dying if he had not reached it, otherwise he stays beside you. Chase and Pet are unchanged.

### 0.6.94 - Load fix
Fixes "function has more than 60 upvalues" (0.6.93 failed to load). Manual/corpse-guide state now lives in one table and the corpse logic in its own functions; behavior is the same as 0.6.93.

### 0.6.95 - Corpse guide removed
The corpse guide from 0.6.93 is removed: when you die, SparkleButt waits beside you until you are alive again, as before. Manual mode, Alt+click on map markers and the 0.6.94 load fix are kept.

### 0.6.96 - No "? yd"
The target range label no longer shows "? yd": it is hidden for dead targets (corpses) and whenever range cannot be measured.

## 0.6.97
Selective nameplate presentation moved to ABR alpha.54. /sb nameplates forwards to ABR. Install both updates together.

## 0.6.98
- Added Druid hostile spell and action-slot range probes with client-provided spell range metadata; reuses existing item/interact bands. Exact validated range still takes precedence, Warrior and Mage behaviors preserved. /sb rangecheck reports Druid probes; /sb sample reports the active band or unavailability. No saved setting changes.

## 0.7.1
- Range is now shown by SparkleButt's own aura changing color instead of text: green in range, amber a few steps away, red too far. Same aura, same size. It works in Auto, Manual, Chase and Pet; the old text only appeared while he was beside you.
- The quest glow still works: the aura brightens as you face your quest, and the sparkles and arrival burst keep the companion's color. Without an enemy target the aura looks as it always did.
- The range dot and `/sb range` switch it on or off. If your range text was off, this starts off.

## 0.7.2
- `/sb range 1-100` sets the opacity of the range aura. Only applies while an enemy is targeted.

## 0.7.3
- Range aura opacity now defaults to 70. A value you already set is kept.

## 0.8.0
- `/sb ar` gives the parked SparkleButt a real place in the world: look away and he leaves your view, walk and he comes along. On by default; `/sb ar off` turns it off and is remembered. The game does not report camera tilt, so this follows left and right, not up and down. Applies while he is beside you (Pet, Manual waiting, Auto after arrival), not while he leads a route or during combat commentary.
- No map pins. WoW does not expose the camera angle, so it is estimated from your facing and mouse movement, and learns your mouse sensitivity from right-dragging. Places where the game hides your facing (instances) use his usual screen spot.
- `/sb ar level` (look at the horizon first), `/sb ar tilt 1.0`, `/sb ar flip`, `/sb ar live`, `/sb ar status`, `/sb ar forget`.
- Camera constants and projection follow Starfall Trail by PxPerfectMike (MIT).

## 0.8.1
- Water (low-mana) alerts now follow Sparkle Commentary: turn commentary off and he stops asking people to drink. Snack lines still show as before.

## 0.8.2
- Fixed a Lua error in SparkleRadar when hovering players: the tooltip unit can be a secret value now, and it is skipped instead of compared.
