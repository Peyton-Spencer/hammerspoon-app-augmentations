# Hammerspoon Config

This directory is the Hammerspoon config payload for the repo.

The included TIDAL module registers `Cmd+K` globally, handles it only while
TIDAL is the frontmost app, passes it through elsewhere, then focuses TIDAL's
visible search field and selects the current query so the next typed search
replaces it.

## Files

- `init.lua`: minimal Hammerspoon entrypoint.
- `app_augmentations/init.lua`: module registry and shared start/stop helpers.
- `app_augmentations/tidal.lua`: TIDAL hotkey and search focus logic.

## Install

Copy this directory's contents into `~/.hammerspoon/`, then reload Hammerspoon.

If you already have a `~/.hammerspoon/init.lua`, add this instead of replacing
the file:

```lua
local augmentations = require("app_augmentations")
augmentations.start()
```

## Permissions

Hammerspoon needs:

- Accessibility
- Input Monitoring, if the physical hotkey does not fire or macOS prompts for it

Open:

`System Settings > Privacy & Security`

Then enable Hammerspoon in the relevant sections.

## Debugging

Open the Hammerspoon console and run:

```lua
appAugmentations.apps.tidal.status()
appAugmentations.apps.tidal.dumpAXTree(6)
```

TIDAL's Electron accessibility tree is shallow in Hammerspoon, so the default
path uses the front window frame to click the search field. If TIDAL changes the
top bar layout, tune these values in `init.lua`:

```lua
local augmentations = require("app_augmentations")

augmentations.start({
  tidal = {
    windowSearchClick = {
      topOffset = 67,
      rightOffsetRatio = 0.185,
    },
  },
})
```
