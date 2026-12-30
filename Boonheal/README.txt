BoonHelp 0.5.3 (was Boonheal) - druid healing cues. Type /bh to open the settings window.

WHAT IT DOES
Boonheal watches your friendly target, or you when you have no friendly target, and tells you
which heal to cast next. Moonfire is watched on the enemy you are fighting.

Icon bar (Rejuvenation, Regrowth, Healing Touch, Swiftmend, Moonfire)
  In color and glowing = cast it now. Gray = not now (already on them, not hurt enough,
  or not enough mana). A softly pulsing border is a heads-up: a heal over time is about to
  run out, or a heal is about to be needed. Click an icon to cast it; Ctrl-drag to move.
  Icons appear as you learn each spell; new ranks are picked up by themselves.

Heal auras (shown on you, in the middle of the screen)
  Smoky spirit fire in each heal's color, so you can heal without watching the bar:
  purple swirl = Rejuvenation, green spiral = Regrowth, blue glow = Healing Touch.
  A softer version is the heads-up.

Hurt brackets
  Red smoke rises up both screen edges while YOUR health is below your own line, even while
  you heal someone else. It flares when you are hit and fades once you are healed.

SETTINGS (/bh)
  Alert line for each spell, icon bar on/off, always show, icon size, heal auras on/off,
  your hurt line, and for each aura: preview, size, position, opacity and color.
  Typed commands still work; /bh help lists them.

NOTES
  Health and buffs are partly hidden from addons in combat. Boonheal hands health straight to
  the game to draw, and times your spells from your own casts when the game hides them.
  Druids only. Built for WoW Forever (interface 16001).
  The backup heal-over-time check is adapted from PowerAuras (MIT, see PowerAuras-LICENSE.txt).

CHANGES
0.5.3: Rogue energy bar shows just the bar, no number on it.
0.5.2: Rogue energy bar works: energy is often a hidden (secret) number, and it is now passed
straight to the bar and its number instead of being skipped (which left the bar stuck full).
0.5.1: Rogue: /bh icons hides the spell icons and keeps only the combo points and energy bar
(Shift + drag the energy bar to move it). /bh icons again brings them back.
0.5.0: Boonheal becomes BoonHelp and adds a rogue helper (BoonHelpRogue.lua, rogues only; the
druid side is unchanged and keeps all its settings - the folder is still "Boonheal" on purpose).
Rogue: a bar of your rogue spells that grows as you learn them (Sinister Strike, Eviscerate,
Backstab, Slice and Dice, Kick, Gouge, Cheap Shot, Garrote, Ambush, Kidney Shot, Evasion, Sprint,
Vanish, Stealth). Click to cast. 5 combo point pips and an energy bar above it. Gold/green glow:
Eviscerate/Kidney Shot at 3+ combo points (/bh finisher N), Slice and Dice missing or under 3s,
Kick/Gouge when the target casts, openers while stealthed, Evasion/Vanish under 35% health.
Shown in combat, with an enemy target or stealthed (/bh always for all the time).
Shift + drag an icon to move. /bh for all options.
0.4.8: Forest look for the /bh window: gunmetal grey, neon green edges and titles, forest green lines.
On by default; untick "Forest look" at the bottom of /bh for the old grey.
0.4.7: HoT heads-ups can be turned off on their own. In /bh: "Heads-ups for HoTs (Rejuv, Regrowth)",
on by default. Off = no heads-up for Rejuvenation or Regrowth (icons or auras); Healing Touch and
Moonfire keep theirs. Also /bh headsup hots.
0.4.6: Pre-alerts can be hidden. In /bh: "Heads-up borders" (icon bar) and "Heads-up auras" (heal auras),
both on by default. Also /bh headsup icons and /bh headsup auras.
0.4.5: Works in and out of combat: the icon bar and heal auras stay on all the time (Always show is now
on, also for existing settings). Untick Always show in /bh to go back to combat only.
0.4.4: Red brackets get "Closer to center" (0% at the edges, 100% meeting in the middle) instead of
left/right. Opacity goes up to 300%: 100% is the normal look, more makes the smoke brighter.
0.4.3: Color for each aura and the red brackets: click the swatch in /bh to open the game's color
picker (square, brightness, hex). Default color puts it back.
0.4.2: Opacity slider for each aura and the red brackets (5-100%).
0.4.1: Every aura (Rejuvenation, Regrowth, Healing Touch, red brackets) has its own size and position:
pick it in the Preview menu and its sliders follow. Sliders step by one when you click beside the
knob and keep stepping while you hold; drag the knob to slide.
0.4.0: Hurt brackets: red smoky torches rise up both screen edges while YOUR health is below your own
line (50% by default), even while you heal someone else. They flare when you are hit and fade once
you are healed. In the /bh window (on/off, line, preview) or /bh hurt 50, /bh hurt.
0.3.5: /bh window: Preview drop-down to play any aura (each heal, its heads-up version, or all
three taking turns), and a Save and close button.
0.3.4: Healing Touch loses its light rays: soft body glow and rising blue smoke only.
0.3.3: Rejuvenation has no ring any more, just its purple smoky swirl.
0.3.2: Cleaner auras: Rejuvenation's front arc is its own image that fades out at the tips (no hard
edge, no floor glow), and fewer, smaller, softer glows keep their color on bright ground. New FxArc
image, so restart the game once.
0.3.1: Rejuvenation keeps only the front half of its ring (the swirl still floats above). New Aura size
slider in /bh (25-300%), also /bh aurasize 150. Center auras also resets the size.
0.3.0: /bh opens a settings window with every option: alert % per spell, icon bar on/off, always
show, icon size, heal auras on/off and position, center, status and reset. /bh help lists the typed
commands, which still work.
0.2.9: Heal auras rebuilt as the draft's smoky spirit fire: soft glows that swirl (Rejuvenation), spiral
up (Regrowth) or rise with a body glow and light rays (Healing Touch). New FxGlow/FxRing/FxRay images,
so restart the game once.
0.2.8: Heal auras always show on you, whoever you heal; they no longer follow nameplates. Friendly
nameplate settings changed by 0.2.3-0.2.7 are put back. The sliders still move them.
0.2.7: Heal auras shrink with distance and camera zoom, like things in the world. Distance is exact
for party members and estimated from the nameplate's own distance scaling for anyone else.
/bh status shows the estimate.
0.2.6: /bh auras test and the move sliders show the effects on your friendly target, not always on you.
0.2.5: Friendly nameplates are switched on whenever you are out of combat. Before, it only happened
while the icon bar was showing, so friendly player nameplates could stay off.
0.2.4: Heal auras also switch on the separate friendly player/NPC nameplate settings where the client
has them, and search all nameplates for your target. /bh status shows where the auras are attached.
0.2.3: Heal auras land on your friendly target: friendly nameplates are switched on out of combat
(invisible, so nothing new shows) because the auras follow them. /bh auras off restores the setting.
0.2.2: Heal auras move with X and Y sliders (/bh auras move) instead of dragging; the effects play
while the sliders are open.
0.2.1: Heal auras can be moved: drag them during /bh auras test (now 15 seconds). The offset applies on
your target and around you. /bh auras reset puts them back.
0.2.0: Heal auras. PowerAuras-style effects on the person you heal: purple swirl at the feet
(Rejuvenation), green spiral (Regrowth), blue burst (Healing Touch), softer when it is only a heads-up,
gray when out of range. They follow your friendly target's nameplate, or sit around you at screen
center for yourself. /bh auras, /bh auras test, /bh bar hides the icon bar.
0.1.24: Moonfire stays gray when you lack the mana for it, like the heals.
0.1.23: Rejuvenation's heads-up border is purple too, matching its alert.
0.1.22: New default alerts, tuned in play: Rejuvenation 99%, Regrowth 83%, Healing Touch 77%. Numbers you
already set are kept; /bh reset applies these.
0.1.21: Moonfire moved to the far right of the bar.
0.1.20: Rejuvenation lights up purple instead of red. Its green heads-up before it runs out is unchanged.
0.1.19: Regrowth glows green, and its border gives a heads-up 5% before its alert when it is missing, like
Healing Touch. It still also warns before it falls off.
0.1.18: Regrowth alerts together with Healing Touch when it is missing, even if its own health % is set
lower. While Regrowth is on them, only Healing Touch lights up.
0.1.17: Regrowth follows the heal over time itself: its border always pulses before it runs out on your
friendly target (or yourself), whatever their health.
0.1.16: Regrowth warns before it runs out whenever the person is below Rejuvenation's health % (85 by
default). Its own 70% was too low to ever show the warning once it had healed you.
0.1.15: Moonfire moved to the middle of the bar.
0.1.14: Targeting an enemy in Moonfire range no longer brings the bar up out of combat. With /bh always
on, Moonfire still lights up before the pull.
0.1.13: Out of combat the bar stays hidden unless it is time to cast something. A running heal over time
or simply targeting a friend no longer brings it up. /bh always still keeps it on screen.
0.1.12: Healing Touch heads-up, 5% before its alert. Moonfire keeps alerting while you heal: low mana,
a nearly dead enemy, or targeting yourself or a friend no longer silence it.
0.1.11: Only the heads-up border of Rejuvenation and Regrowth is leaf green; the alert once the
spell is gone is red again, as before.
0.1.9: Rejuvenation and Regrowth pulse their border before running out, if the person is below
that spell's health %.
0.1.8: Healing Touch pulses blue, so it stands out from the other heals.
0.1.7: The yellow heads-up pulses at the same speed as every other glow.
0.1.6: The yellow heads-up is now two slow, soft breaths instead of a rapid flash.
0.1.5: Moonfire lights up before a fight too, once an enemy it can hit is in range. It stays gray
when the target is out of range.
0.1.4: Moonfire lights up when you enter a fight without it, instead of remembering the last
enemy. Its border flashes yellow just before it falls off.
0.1.3: Icons are gray unless it is time to cast. Removed the numbers, the green state and the
amber warning. Moonfire stays tracked when a pull hides the enemy's ID.
0.1.2: Rejuvenation no longer relights while it is on you. Added Moonfire.
0.1.1: Every spell lights up with the same glow. Out of combat, the bar now appears whenever
you need healing or your own heal over time is running.
0.1.0: First version.
