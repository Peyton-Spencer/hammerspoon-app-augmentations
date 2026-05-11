local M = {}

M.config = {
  bundleID = "com.tidal.desktop",
  hotkey = {
    key = "k",
    cmd = true,
    alt = false,
    ctrl = false,
    shift = false,
  },
  maxDepth = 12,
  debug = false,
  passThroughWhenInactive = true,
  clearOnFocus = false,
  selectAllOnFocus = true,
  windowSearchClick = {
    enabled = true,
    topOffset = 67,
    rightOffset = 355,
    minRightOffset = 170,
    rightOffsetRatio = 0.185,
  },

  -- Optional fallback. Set to { x = 100, y = 120 } after measuring the Search
  -- field/button position if TIDAL's Electron UI does not expose AX elements.
  fallbackClick = nil,
}

local hotkey = nil

local function log(message)
  if M.config.debug then
    print("[tidal-command-k] " .. message)
  end
end

local function readAttr(element, name)
  local ok, value = pcall(function()
    return element:attributeValue(name)
  end)
  if ok then
    return value
  end
  return nil
end

local function perform(element, action)
  local ok, result = pcall(function()
    return element:performAction(action)
  end)
  return ok and result
end

local function centerPointFromElement(element)
  local frame = readAttr(element, "AXFrame")
  if frame and frame.x and frame.y and frame.w and frame.h then
    return {
      x = frame.x + (frame.w / 2),
      y = frame.y + (frame.h / 2),
    }
  end

  local position = readAttr(element, "AXPosition")
  local size = readAttr(element, "AXSize")
  if position and size and position.x and position.y and size.w and size.h then
    return {
      x = position.x + (size.w / 2),
      y = position.y + (size.h / 2),
    }
  end

  return nil
end

local function clickElementCenter(element)
  local point = centerPointFromElement(element)
  if not point then
    return false
  end

  hs.eventtap.leftClick(point)
  return true
end

local function setAttr(element, name, value)
  local ok, result = pcall(function()
    return element:setAttributeValue(name, value)
  end)
  return ok and result
end

local function textFromAttrs(element)
  local values = {}
  for _, attrName in ipairs({
    "AXTitle",
    "AXDescription",
    "AXHelp",
    "AXPlaceholderValue",
    "AXValue",
    "AXRoleDescription",
  }) do
    local value = readAttr(element, attrName)
    if type(value) == "string" and value ~= "" then
      values[#values + 1] = value
    end
  end
  return string.lower(table.concat(values, " "))
end

local function scoreElement(element)
  local role = readAttr(element, "AXRole") or ""
  local subrole = readAttr(element, "AXSubrole") or ""
  local haystack = textFromAttrs(element)

  local isField = role == "AXTextField" or role == "AXTextArea" or role == "AXComboBox"
  local isSearchish = string.find(haystack, "search", 1, true) ~= nil or
    subrole == "AXSearchField" or
    role == "AXSearchField"

  if isField and isSearchish then
    return 100
  end

  if role == "AXButton" and isSearchish then
    return 60
  end

  if isField then
    return 20
  end

  return 0
end

local function visit(element, depth, best)
  if not element or depth > M.config.maxDepth then
    return best
  end

  local score = scoreElement(element)
  if score > (best.score or 0) then
    best = {
      element = element,
      score = score,
      role = readAttr(element, "AXRole") or "",
      label = textFromAttrs(element),
    }
  end

  local children = readAttr(element, "AXChildren")
  if type(children) == "table" then
    for _, child in ipairs(children) do
      best = visit(child, depth + 1, best)
      if best.score >= 100 then
        return best
      end
    end
  end

  return best
end

local function findElement(element, depth, predicate)
  if not element or depth > M.config.maxDepth then
    return nil
  end

  if predicate(element) then
    return element
  end

  local children = readAttr(element, "AXChildren")
  if type(children) == "table" then
    for _, child in ipairs(children) do
      local match = findElement(child, depth + 1, predicate)
      if match then
        return match
      end
    end
  end

  return nil
end

local function pressClearButton(root)
  local clearButton = findElement(root, 0, function(element)
    local role = readAttr(element, "AXRole") or ""
    return role == "AXButton" and textFromAttrs(element) == "clear"
  end)

  if clearButton then
    log("pressing clear button")
    perform(clearButton, "AXPress")
    if not clickElementCenter(clearButton) then
      log("clear button had no usable frame")
    end
    return true
  end

  return false
end

local function tidalApp()
  return hs.application.get(M.config.bundleID)
end

local function activateTidal()
  local app = tidalApp()
  if not app then
    hs.application.launchOrFocusByBundleID(M.config.bundleID)
    app = tidalApp()
  end

  if app then
    app:activate(true)
  end

  return app
end

local function focusByWindowClick(app)
  local clickConfig = M.config.windowSearchClick
  if not clickConfig or not clickConfig.enabled or not app then
    return false
  end

  local window = app:mainWindow()
  if not window then
    return false
  end

  local frame = window:frame()
  if not frame then
    return false
  end

  local rightOffset = clickConfig.rightOffset or (frame.w * (clickConfig.rightOffsetRatio or 0.185))
  if clickConfig.rightOffsetRatio then
    rightOffset = math.max(clickConfig.minRightOffset or 0, frame.w * clickConfig.rightOffsetRatio)
  end

  local point = {
    x = frame.x + frame.w - rightOffset,
    y = frame.y + (clickConfig.topOffset or 67),
  }

  log("clicking search by window frame at x=" .. tostring(point.x) .. " y=" .. tostring(point.y))
  hs.eventtap.leftClick(point)

  if M.config.selectAllOnFocus then
    hs.timer.doAfter(0.03, function()
      hs.eventtap.keyStroke({ "cmd" }, "a", 0)
    end)
  end

  return true
end

local function focusOrPress(best)
  if not best or not best.element then
    return false
  end

  log("best AX match: score=" .. tostring(best.score) .. " role=" .. best.role .. " label=" .. best.label)

  if best.role == "AXButton" then
    perform(best.element, "AXPress")
    return clickElementCenter(best.element)
  end

  perform(best.element, "AXRaise")
  setAttr(best.element, "AXFocused", true)
  clickElementCenter(best.element)

  if M.config.selectAllOnFocus then
    hs.timer.doAfter(0.03, function()
      hs.eventtap.keyStroke({ "cmd" }, "a", 0)
    end)
  end

  return true
end

local function tryAXFocus()
  local app = tidalApp()
  if not app then
    return false
  end

  local root = hs.axuielement.applicationElement(app)
  if not root then
    return false
  end

  local best = visit(root, 0, { score = 0 })
  if best.score >= 60 then
    local didFocus = focusOrPress(best)
    if M.config.clearOnFocus then
      setAttr(best.element, "AXValue", "")
      pressClearButton(root)
      focusOrPress(best)
    end
    return didFocus
  end

  return false
end

local function fallbackClick()
  local point = M.config.fallbackClick
  if not point then
    return false
  end

  hs.eventtap.leftClick(point)
  return true
end

function M.focusSearch()
  local app = activateTidal()

  hs.timer.doAfter(0.08, function()
    if focusByWindowClick(app or tidalApp()) then
      return
    end

    if tryAXFocus() then
      hs.timer.doAfter(0.15, function()
        tryAXFocus()
      end)
      return
    end

    if fallbackClick() then
      return
    end

    hs.alert.show("Could not find TIDAL search via Accessibility")
  end)
end

local function hotkeyModifiers()
  local modifiers = {}
  local hotkeyConfig = M.config.hotkey

  if hotkeyConfig.cmd then
    modifiers[#modifiers + 1] = "cmd"
  end
  if hotkeyConfig.alt then
    modifiers[#modifiers + 1] = "alt"
  end
  if hotkeyConfig.ctrl then
    modifiers[#modifiers + 1] = "ctrl"
  end
  if hotkeyConfig.shift then
    modifiers[#modifiers + 1] = "shift"
  end

  return modifiers
end

local function isTidalFrontmost()
  local front = hs.application.frontmostApplication()
  return front and front:bundleID() == M.config.bundleID
end

local function passThroughHotkey()
  if not hotkey or not M.config.passThroughWhenInactive then
    return
  end

  hotkey:disable()
  hs.eventtap.keyStroke(hotkeyModifiers(), M.config.hotkey.key, 0)
  hotkey:enable()
end

function M.start()
  if hotkey then
    hotkey:disable()
    hotkey = nil
  end

  hotkey = hs.hotkey.new(hotkeyModifiers(), M.config.hotkey.key, function()
    if isTidalFrontmost() then
      M.focusSearch()
      return
    end

    passThroughHotkey()
  end)

  hotkey:enable()
  log("registered")
  return M
end

function M.stop()
  if hotkey then
    hotkey:disable()
    hotkey = nil
  end

  return M
end

function M.status()
  return {
    bundleID = M.config.bundleID,
    frontmostIsTidal = isTidalFrontmost(),
    hotkeyRegistered = hotkey ~= nil,
    passThroughWhenInactive = M.config.passThroughWhenInactive,
  }
end

function M.dumpAXTree(maxDepth)
  local app = activateTidal()
  if not app then
    print("TIDAL is not running")
    return
  end

  local root = hs.axuielement.applicationElement(app)
  local limit = maxDepth or 6

  local function dump(element, depth)
    if not element or depth > limit then
      return
    end

    local indent = string.rep("  ", depth)
    local role = readAttr(element, "AXRole") or ""
    local subrole = readAttr(element, "AXSubrole") or ""
    local label = textFromAttrs(element)
    print(indent .. role .. " " .. subrole .. " " .. label)

    local children = readAttr(element, "AXChildren")
    if type(children) == "table" then
      for _, child in ipairs(children) do
        dump(child, depth + 1)
      end
    end
  end

  dump(root, 0)
end

return M
