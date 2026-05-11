# Hammerspoon App Augmentations

Small macOS app augmentations built with [Hammerspoon](https://www.hammerspoon.org/).

The first module adds a `Cmd+K` search hotkey to TIDAL. It registers the hotkey
globally, handles it only when TIDAL is frontmost, and passes the original
hotkey through in other apps. The project is structured so more app-specific
augmentations can live under `hammerspoon/app_augmentations/`.

## Included Augmentations

| App | Hotkey | Behavior |
| --- | --- | --- |
| TIDAL | `Cmd+K` | Focuses the visible search field and selects the current query so typing replaces it. |

## Install

1. Install Hammerspoon.
2. Enable Hammerspoon in `System Settings > Privacy & Security > Accessibility`.
   If the physical hotkey does not fire, also enable Hammerspoon in
   `Input Monitoring`, then restart Hammerspoon.
3. Copy the Hammerspoon files into your config directory:

```sh
./scripts/install
```

4. Reload Hammerspoon.

If you already have a `~/.hammerspoon/init.lua`, add this instead of replacing
your file:

```lua
local augmentations = require("app_augmentations")
augmentations.start()
```

## Configure

Pass per-app config into `augmentations.start()`:

```lua
local augmentations = require("app_augmentations")

augmentations.start({
  tidal = {
    debug = false,
    windowSearchClick = {
      topOffset = 67,
      rightOffsetRatio = 0.185,
    },
  },
})
```

## Add Another App

1. Add a module at `hammerspoon/app_augmentations/<app>.lua`.
2. Export `start()` and `stop()` functions.
3. Register it in `hammerspoon/app_augmentations/init.lua`.

Keep app-specific logic isolated in its own module so each augmentation can be
enabled, configured, or removed independently.

## License

MIT
