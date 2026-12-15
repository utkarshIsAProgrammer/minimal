-- Minimal Ember Icon Theme (palette data for minimal_icons_engine)
local engine = require("minimal_icons_engine")

return engine.build({
  theme_name = "ember",
  palette = {
    cyan = "#5eead4",
    blue = "#60a5fa",
    green = "#86efac",
    lime = "#fde047",
    yellow = "#fbbf24",
    orange = "#fb923c",
    red = "#f87171",
    magenta = "#f472b6",
    purple = "#c084fc",
    indigo = "#818cf8",
    white = "#fff7ed",
    starlight = "#fff7ed",
    slate = "#fff7ed",
  },
  light = {
    cyan = "#005299",
    blue = "#0052cc",
    green = "#006b44",
    lime = "#558800",
    yellow = "#997a00",
    orange = "#c86600",
    red = "#b30000",
    magenta = "#990099",
    purple = "#6d28d9",
    indigo = "#2222cc",
    white = "#374151",
  },
})
