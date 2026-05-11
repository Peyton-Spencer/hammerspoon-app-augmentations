local augmentations = require("app_augmentations")

augmentations.start()

_G.appAugmentations = augmentations
_G.tidalCommandK = augmentations.apps.tidal

hs.alert.show("App augmentations loaded")
