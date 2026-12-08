---Reads `.vscode/settings.json` of a project, so Neovim can do what VS Code does there.
local M = {}

---Turns JSON with comments and trailing commas (as VS Code allows it) into plain JSON.
---@param text string
---@return string
local function jsonc_to_json(text)
  local out = {}
  local i = 1
  while i <= #text do
    local char = text:sub(i, i)
    local two_chars = text:sub(i, i + 1)
    if char == '"' then
      local string_end = i + 1
      while string_end <= #text and text:sub(string_end, string_end) ~= '"' do
        string_end = string_end + (text:sub(string_end, string_end) == "\\" and 2 or 1)
      end
      table.insert(out, text:sub(i, string_end))
      i = string_end + 1
    elseif two_chars == "//" then
      i = text:find("\n", i, true) or #text + 1
    elseif two_chars == "/*" then
      local _, comment_end = text:find("*/", i + 2, true)
      i = (comment_end or #text) + 1
    else
      if char == "}" or char == "]" then
        while out[#out] and out[#out]:match "^%s$" do
          table.remove(out)
        end
        if out[#out] == "," then table.remove(out) end
      end
      table.insert(out, char)
      i = i + 1
    end
  end
  return table.concat(out)
end

---@param root string project folder
---@return table? settings nil when the project has no readable settings file
function M.read(root)
  local path = vim.fs.joinpath(root, ".vscode", "settings.json")
  if vim.fn.filereadable(path) == 0 then return nil end
  local file, open_error = io.open(path, "r")
  if not file then
    vim.notify("Could not open " .. path .. ": " .. tostring(open_error), vim.log.levels.ERROR)
    return nil
  end
  local text = file:read "*a"
  file:close()
  local ok, settings = pcall(vim.json.decode, jsonc_to_json(text))
  if not ok then
    vim.notify("Could not parse " .. path .. ": " .. tostring(settings), vim.log.levels.ERROR)
    return nil
  end
  return settings
end

---Command of the default Linux terminal profile (`terminal.integrated.defaultProfile.linux`).
---@param settings table
---@return string[]? command nil when the settings define no such profile
function M.default_terminal_command(settings)
  local name = settings["terminal.integrated.defaultProfile.linux"]
  if not name then return nil end
  -- A name without a definition is one of the shells VS Code finds by itself, e.g. "zsh".
  local profile = (settings["terminal.integrated.profiles.linux"] or {})[name]
  if not profile then return nil end
  if type(profile.path) ~= "string" then
    vim.notify("VS Code terminal profile '" .. name .. "' has no single path, using the default shell", vim.log.levels.WARN)
    return nil
  end
  return vim.list_extend({ profile.path }, profile.args or {})
end

return M
