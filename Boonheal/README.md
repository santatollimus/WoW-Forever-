# Boonheal

**Version:** 0.1.12 · **WoW Forever interface:** 16001

A Druid-only companion for healing and Moonfire cues. 

## How it works

Watches your friendly target, or you when you have none (or are fighting something),
and the enemy you are fighting for Moonfire.
In color and glowing = time to cast it.
Gray = not now: already on them, not hurt enough, or not enough mana for a heal.
Moonfire's border softly pulses yellow for the last 3 seconds before it falls off.
Rejuvenation's (and Regrowth's) border pulses green the same way, if they are still hurt enough.
Healing Touch's border pulses blue in the last 5% before its health alert.
Clicking an icon casts the spell. Ctrl-drag out of combat to move.
Icons appear as you learn each spell; new ranks and longer durations are picked up by themselves.

Health and buffs are partly hidden from addons in combat. Boonheal hands health straight
to the game to draw, and times your spells from your own casts when the game hides them.

## Installation

Close WoW and place `Boonheal/` in `Interface/AddOns/`, then restart. Preserve BoonhealDB when updating.

## Commands

| Command | Function |
| --- | --- |
| `/bh` or `/boonheal` | Help |
| `/bh rejuv 85`, `/bh regrowth 70` | Set HoT health threshold |
| `/bh touch 50`, `/bh swiftmend 40` | Set healing health threshold |
| `/bh moonfire 0` | Enemy health threshold |
| `/bh size 34` | Icon size |
| `/bh always` | Toggle always-show |
| `/bh status` | Diagnostics |
| `/bh reset` | Restore defaults |

[Development history](CHANGELOG.md) · [PowerAuras license](PowerAuras-LICENSE.txt)
