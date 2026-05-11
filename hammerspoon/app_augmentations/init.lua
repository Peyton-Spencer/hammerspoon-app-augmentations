local M = {}

M.apps = {
  tidal = require("app_augmentations.tidal"),
}

local function mergeConfig(target, source)
  if type(target) ~= "table" or type(source) ~= "table" then
    return
  end

  for key, value in pairs(source) do
    if type(value) == "table" and type(target[key]) == "table" then
      mergeConfig(target[key], value)
    else
      target[key] = value
    end
  end
end

function M.configure(config)
  config = config or {}

  for appName, appConfig in pairs(config) do
    local app = M.apps[appName]
    if app and app.config then
      mergeConfig(app.config, appConfig)
    end
  end

  return M
end

function M.start(config)
  M.configure(config)

  for _, app in pairs(M.apps) do
    if app.start then
      app.start()
    end
  end

  return M
end

function M.stop()
  for _, app in pairs(M.apps) do
    if app.stop then
      app.stop()
    end
  end

  return M
end

return M
