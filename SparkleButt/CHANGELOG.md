# SparkleButt changelog

Historical development notes are preserved below in their original order. Earlier test-build instructions are historical, not current installation requirements.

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
