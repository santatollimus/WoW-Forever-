# Murphy's LFG

**Version:** 0.1.0-alpha.9 · **WoW Forever interface:** 16001

Additional filters for WoW Forever's native Group Browser. Uses the game's existing group listing data rather than performing automated searches or polling.

## Use

1. Close WoW, replace the `MurphysLFG/` addon folder in `Interface/AddOns/`, and restart.
2. Open the native Group Browser with **I**.
3. Enable **Additional filters**, then configure the level and role filters.
4. Use Advanced details to inspect data keys. Disable Additional filters to restore the original tree provider.

Type `/mlfg` to attach to the native Group Browser and report availability.

## Alpha implementation notes

Tree nodes are traversed via GetRootNode/GetNodes/GetData and rebuilt using CreateTreeDataProvider. Unknown leaves fail open; Advanced details reports keys. Live client validation is required; the replacement tree may affect selection or native updates.
