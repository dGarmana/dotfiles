-- Cachy colors

CACHYLGREEN = "rgba(82dcccff)"
CACHYMGREEN = "rgba(00aa84ff)"
CACHYDGREEN = "rgba(007d6fff)"
CACHYLBLUE  = "rgba(01ccffff)"
CACHYMBLUE  = "rgba(182545ff)"
CACHYDBLUE  = "rgba(111826ff)"
CACHYWHITE  = "rgba(ffffffff)"
CACHYGREY   = "rgba(ddddddff)"
CACHYGRAY   = "rgba(798bb2ff)"

-- Material You colours from Caelestia (regenerated on every wallpaper/scheme change).
-- Falls back to the Cachy palette if the file is missing (first boot, Caelestia not run yet).
local ok, m = pcall(dofile, os.getenv("HOME") .. "/.local/state/caelestia/theme/hypr-colors.lua")
if not ok or type(m) ~= "table" then
    m = { primary = "82dccc", tertiary = "007d6f", outline = "798bb2", shadow = "000000" }
end
local function c(hex, a) return "rgba(" .. hex .. (a or "ff") .. ")" end
MY_ACTIVE1  = c(m.primary)
MY_ACTIVE2  = c(m.tertiary)
MY_INACTIVE = c(m.outline, "aa")
MY_SHADOW   = c(m.shadow, "66")
