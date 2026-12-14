-- =============================================================================
-- Minimal Icon Engine (shared by all palette-swapped glyph-set variants)
-- Variant modules (minimal_icons_aurora, _ember, ...) supply only a palette
-- and light-mode adaptations; tables/resolvers/highlights live here once.
-- =============================================================================

local function build(opts)
  local M = {}
  M.theme_name = opts.theme_name
  M.palette = opts.palette
  local P = M.palette

  M.extension_overrides = {
    -- Web / frontend
    js   = { icon = "", color = P.yellow,  name = "JavaScript" },
    mjs  = { icon = "", color = P.yellow,  name = "JavaScript" },
    cjs  = { icon = "", color = P.yellow,  name = "JavaScript" },
    ts   = { icon = "", color = P.blue,    name = "TypeScript" },
    mts  = { icon = "", color = P.blue,    name = "TypeScript" },
    cts  = { icon = "", color = P.blue,    name = "TypeScript" },
    tsx  = { icon = "", color = P.blue,    name = "Tsx" },
    jsx  = { icon = "", color = P.yellow,  name = "Jsx" },
    html = { icon = "", color = P.orange,  name = "Html" },
    htm  = { icon = "", color = P.orange,  name = "Html" },
    css  = { icon = "", color = P.blue,    name = "Css" },
    scss = { icon = "", color = P.magenta, name = "Scss" },
    sass = { icon = "", color = P.magenta, name = "Sass" },
    less = { icon = "", color = P.cyan,    name = "Less" },
    vue  = { icon = "", color = P.green,   name = "Vue" },
    svelte = { icon = "", color = P.orange, name = "Svelte" },
    astro = { icon = "", color = P.orange, name = "Astro" },

    -- Languages
    py   = { icon = "", color = P.yellow,  name = "Python" },
    pyi  = { icon = "", color = P.cyan,    name = "Python" },
    ipynb = { icon = "", color = P.orange, name = "Jupyter" },
    go   = { icon = "", color = P.cyan,    name = "Go" },
    mod  = { icon = "", color = P.blue,    name = "GoMod" },
    sum  = { icon = "", color = P.purple,  name = "GoSum" },
    rs   = { icon = "", color = P.orange,  name = "Rust" },
    lua  = { icon = "", color = P.blue,    name = "Lua" },
    c    = { icon = "", color = P.blue,    name = "C" },
    h    = { icon = "", color = P.purple,  name = "H" },
    cpp  = { icon = "", color = P.blue,    name = "Cpp" },
    hpp  = { icon = "", color = P.purple,  name = "Hpp" },
    cc   = { icon = "", color = P.blue,    name = "Cpp" },
    cs   = { icon = "", color = P.purple,  name = "CSharp" },
    java = { icon = "", color = P.orange,  name = "Java" },
    kt   = { icon = "", color = P.purple,  name = "Kotlin" },
    kts  = { icon = "", color = P.purple,  name = "KotlinScript" },
    swift = { icon = "", color = P.orange, name = "Swift" },
    dart = { icon = "", color = P.cyan,    name = "Dart" },
    rb   = { icon = "", color = P.red,     name = "Ruby" },
    php  = { icon = "", color = P.purple,  name = "Php" },
    ex   = { icon = "", color = P.purple,  name = "Elixir" },
    exs  = { icon = "", color = P.purple,  name = "Elixir" },
    hs   = { icon = "", color = P.purple,  name = "Haskell" },
    ml   = { icon = "", color = P.orange,  name = "OCaml" },
    jl   = { icon = "", color = P.purple,  name = "Julia" },
    r    = { icon = "󰟔", color = P.blue,    name = "R" },
    zig  = { icon = "", color = P.yellow,  name = "Zig" },
    nim  = { icon = "", color = P.yellow,  name = "Nim" },
    nix  = { icon = "", color = P.cyan,    name = "Nix" },
    gleam = { icon = "󰦥", color = P.magenta, name = "Gleam" },
    v    = { icon = "", color = P.blue,    name = "Vlang" },
    elm  = { icon = "", color = P.cyan,    name = "Elm" },
    sol  = { icon = "", color = P.blue,    name = "Solidity" },

    -- Config & data
    json = { icon = "", color = P.yellow, name = "Json" },
    jsonc = { icon = "", color = P.yellow, name = "Jsonc" },
    json5 = { icon = "", color = P.yellow, name = "Json5" },
    yaml = { icon = "", color = P.red,    name = "Yaml" },
    yml  = { icon = "", color = P.red,    name = "Yml" },
    toml = { icon = "", color = P.orange, name = "Toml" },
    xml  = { icon = "", color = P.cyan,   name = "Xml" },
    sql  = { icon = "", color = P.green,  name = "Sql" },
    env  = { icon = "", color = P.yellow, name = "Env" },
    ini  = { icon = "", color = P.white,  name = "Ini" },
    conf = { icon = "", color = P.white,  name = "Conf" },
    cfg  = { icon = "", color = P.white,  name = "Cfg" },
    lock = { icon = "", color = P.white,  name = "Lock" },
    log  = { icon = "", color = P.orange, name = "Log" },
    csv  = { icon = "", color = P.green,  name = "Csv" },
    db   = { icon = "", color = P.green,  name = "Db" },

    -- Docs & text
    md   = { icon = "", color = P.blue,    name = "Markdown" },
    markdown = { icon = "", color = P.blue, name = "Markdown" },
    mdx  = { icon = "", color = P.purple,  name = "Mdx" },
    txt  = { icon = "", color = P.white,   name = "Txt" },
    pdf  = { icon = "", color = P.red,     name = "Pdf" },

    -- Media & archives
    png = { icon = "", color = P.magenta, name = "Png" },
    jpg = { icon = "", color = P.magenta, name = "Jpg" },
    jpeg = { icon = "", color = P.magenta, name = "Jpeg" },
    webp = { icon = "", color = P.magenta, name = "Webp" },
    gif = { icon = "", color = P.red,     name = "Gif" },
    svg = { icon = "", color = P.yellow,  name = "Svg" },
    ico = { icon = "", color = P.yellow,  name = "Ico" },
    ttf = { icon = "", color = P.magenta, name = "Ttf" },
    otf = { icon = "", color = P.magenta, name = "Otf" },
    zip = { icon = "", color = P.orange,  name = "Zip" },
    tar = { icon = "", color = P.orange,  name = "Tar" },
    gz  = { icon = "", color = P.orange,  name = "Gz" },

    -- Shell & scripts
    sh  = { icon = "", color = P.green,    name = "Sh" },
    bash = { icon = "", color = P.green,   name = "Bash" },
    zsh = { icon = "", color = P.lime,     name = "Zsh" },
    fish = { icon = "", color = P.cyan,    name = "Fish" },
    ps1 = { icon = "", color = P.blue,     name = "Ps1" },
    bat = { icon = "", color = P.yellow,   name = "Bat" },
    cmd = { icon = "", color = P.yellow,   name = "Cmd" },
  }

  M.filename_overrides = {
    [".gitignore"] = { icon = "", color = P.orange, name = "GitIgnore" },
    [".gitattributes"] = { icon = "", color = P.orange, name = "GitAttributes" },
    [".editorconfig"] = { icon = "", color = P.white, name = "EditorConfig" },
    [".env"] = { icon = "", color = P.yellow, name = "Env" },
    [".env.local"] = { icon = "", color = P.yellow, name = "EnvLocal" },
    ["package.json"] = { icon = "", color = P.red, name = "PackageJson" },
    ["package-lock.json"] = { icon = "", color = P.orange, name = "PackageLockJson" },
    ["yarn.lock"] = { icon = "", color = P.blue, name = "YarnLock" },
    ["pnpm-lock.yaml"] = { icon = "", color = P.yellow, name = "PnpmLock" },
    ["bun.lock"] = { icon = "", color = P.orange, name = "BunLock" },
    ["tsconfig.json"] = { icon = "", color = P.blue, name = "TSConfig" },
    ["jsconfig.json"] = { icon = "", color = P.yellow, name = "JSConfig" },
    ["go.mod"] = { icon = "", color = P.blue, name = "GoMod" },
    ["go.sum"] = { icon = "", color = P.purple, name = "GoSum" },
    ["Cargo.toml"] = { icon = "", color = P.orange, name = "CargoToml" },
    ["cargo.toml"] = { icon = "", color = P.orange, name = "CargoToml" },
    ["Cargo.lock"] = { icon = "", color = P.orange, name = "CargoLock" },
    ["pyproject.toml"] = { icon = "", color = P.yellow, name = "PyprojectToml" },
    ["requirements.txt"] = { icon = "", color = P.cyan, name = "RequirementsTxt" },
    ["Dockerfile"] = { icon = "", color = P.cyan, name = "Dockerfile" },
    ["docker-compose.yml"] = { icon = "", color = P.cyan, name = "DockerCompose" },
    ["docker-compose.yaml"] = { icon = "", color = P.cyan, name = "DockerCompose" },
    ["Makefile"] = { icon = "", color = P.yellow, name = "Makefile" },
    ["makefile"] = { icon = "", color = P.yellow, name = "Makefile" },
    ["CMakeLists.txt"] = { icon = "", color = P.blue, name = "CMakeLists" },
    ["README.md"] = { icon = "", color = P.blue, name = "Readme" },
    ["readme.md"] = { icon = "", color = P.blue, name = "Readme" },
    ["README"] = { icon = "", color = P.blue, name = "Readme" },
    ["LICENSE"] = { icon = "", color = P.yellow, name = "License" },
    ["license"] = { icon = "", color = P.yellow, name = "License" },
    ["CHANGELOG.md"] = { icon = "", color = P.green, name = "ChangelogMd" },
  }

  M.folder_specs = {
    src = { closed = "", open = "", hl = "MinimalFolderBlue" },
    source = { closed = "", open = "", hl = "MinimalFolderBlue" },
    sources = { closed = "", open = "", hl = "MinimalFolderBlue" },
    app = { closed = "", open = "", hl = "MinimalFolderBlue" },
    apps = { closed = "", open = "", hl = "MinimalFolderBlue" },
    core = { closed = "", open = "", hl = "MinimalFolderBlue" },
    cmd = { closed = "", open = "", hl = "MinimalFolderBlue" },
    pkg = { closed = "", open = "", hl = "MinimalFolderBlue" },
    internal = { closed = "", open = "", hl = "MinimalFolderBlue" },
    packages = { closed = "", open = "", hl = "MinimalFolderBlue" },

    components = { closed = "", open = "", hl = "MinimalFolderCyan" },
    component = { closed = "", open = "", hl = "MinimalFolderCyan" },
    ui = { closed = "", open = "", hl = "MinimalFolderCyan" },
    views = { closed = "", open = "", hl = "MinimalFolderCyan" },
    view = { closed = "", open = "", hl = "MinimalFolderCyan" },
    layouts = { closed = "", open = "", hl = "MinimalFolderCyan" },
    layout = { closed = "", open = "", hl = "MinimalFolderCyan" },
    widgets = { closed = "", open = "", hl = "MinimalFolderCyan" },

    db = { closed = "", open = "", hl = "MinimalFolderGreen" },
    database = { closed = "", open = "", hl = "MinimalFolderGreen" },
    databases = { closed = "", open = "", hl = "MinimalFolderGreen" },
    prisma = { closed = "", open = "", hl = "MinimalFolderGreen" },
    migrations = { closed = "", open = "", hl = "MinimalFolderGreen" },
    schema = { closed = "", open = "", hl = "MinimalFolderGreen" },
    models = { closed = "", open = "", hl = "MinimalFolderGreen" },
    model = { closed = "", open = "", hl = "MinimalFolderGreen" },
    data = { closed = "", open = "", hl = "MinimalFolderGreen" },

    pages = { closed = "", open = "", hl = "MinimalFolderIndigo" },
    page = { closed = "", open = "", hl = "MinimalFolderIndigo" },
    routes = { closed = "", open = "", hl = "MinimalFolderIndigo" },
    route = { closed = "", open = "", hl = "MinimalFolderIndigo" },
    docs = { closed = "", open = "", hl = "MinimalFolderIndigo" },
    doc = { closed = "", open = "", hl = "MinimalFolderIndigo" },
    docker = { closed = "", open = "", hl = "MinimalFolderCyan" },
    k8s = { closed = "", open = "", hl = "MinimalFolderCyan" },
    kubernetes = { closed = "", open = "", hl = "MinimalFolderCyan" },

    api = { closed = "", open = "", hl = "MinimalFolderOrange" },
    apis = { closed = "", open = "", hl = "MinimalFolderOrange" },
    server = { closed = "", open = "", hl = "MinimalFolderOrange" },
    backend = { closed = "", open = "", hl = "MinimalFolderOrange" },
    controllers = { closed = "", open = "", hl = "MinimalFolderOrange" },
    controller = { closed = "", open = "", hl = "MinimalFolderOrange" },
    handlers = { closed = "", open = "", hl = "MinimalFolderOrange" },
    handler = { closed = "", open = "", hl = "MinimalFolderOrange" },
    [".git"] = { closed = "", open = "", hl = "MinimalFolderOrange" },
    [".github"] = { closed = "", open = "", hl = "MinimalFolderPurple" },

    hooks = { closed = "", open = "", hl = "MinimalFolderPurple" },
    hook = { closed = "", open = "", hl = "MinimalFolderPurple" },
    utils = { closed = "", open = "", hl = "MinimalFolderPurple" },
    util = { closed = "", open = "", hl = "MinimalFolderPurple" },
    helpers = { closed = "", open = "", hl = "MinimalFolderPurple" },
    lib = { closed = "", open = "", hl = "MinimalFolderPurple" },
    libs = { closed = "", open = "", hl = "MinimalFolderPurple" },
    services = { closed = "", open = "", hl = "MinimalFolderPurple" },
    service = { closed = "", open = "", hl = "MinimalFolderPurple" },
    middleware = { closed = "", open = "", hl = "MinimalFolderPurple" },
    store = { closed = "", open = "", hl = "MinimalFolderPurple" },
    state = { closed = "", open = "", hl = "MinimalFolderPurple" },
    types = { closed = "", open = "", hl = "MinimalFolderPurple" },
    interfaces = { closed = "", open = "", hl = "MinimalFolderPurple" },
    modules = { closed = "", open = "", hl = "MinimalFolderPurple" },
    plugins = { closed = "", open = "", hl = "MinimalFolderPurple" },
    scripts = { closed = "", open = "", hl = "MinimalFolderGreen" },
    script = { closed = "", open = "", hl = "MinimalFolderGreen" },
    bin = { closed = "", open = "", hl = "MinimalFolderPurple" },
    [".vscode"] = { closed = "", open = "", hl = "MinimalFolderBlue" },

    test = { closed = "", open = "", hl = "MinimalFolderGreen" },
    tests = { closed = "", open = "", hl = "MinimalFolderGreen" },
    ["__tests__"] = { closed = "", open = "", hl = "MinimalFolderGreen" },
    spec = { closed = "", open = "", hl = "MinimalFolderGreen" },
    specs = { closed = "", open = "", hl = "MinimalFolderGreen" },
    e2e = { closed = "", open = "", hl = "MinimalFolderGreen" },
    cypress = { closed = "", open = "", hl = "MinimalFolderGreen" },
    playwright = { closed = "", open = "", hl = "MinimalFolderGreen" },
    ["__mocks__"] = { closed = "", open = "", hl = "MinimalFolderLime" },
    mocks = { closed = "", open = "", hl = "MinimalFolderLime" },
    fixtures = { closed = "", open = "", hl = "MinimalFolderLime" },
    node_modules = { closed = "", open = "", hl = "MinimalFolderWhite" },

    assets = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    images = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    img = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    icons = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    media = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    fonts = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    styles = { closed = "", open = "", hl = "MinimalFolderBlue" },
    style = { closed = "", open = "", hl = "MinimalFolderBlue" },
    css = { closed = "", open = "", hl = "MinimalFolderBlue" },
    scss = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    themes = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    theme = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    colors = { closed = "", open = "", hl = "MinimalFolderMagenta" },
    desktop = { closed = "", open = "", hl = "MinimalFolderMagenta" },

    config = { closed = "", open = "", hl = "MinimalFolderYellow" },
    configs = { closed = "", open = "", hl = "MinimalFolderYellow" },
    conf = { closed = "", open = "", hl = "MinimalFolderYellow" },
    settings = { closed = "", open = "", hl = "MinimalFolderYellow" },
    public = { closed = "", open = "", hl = "MinimalFolderYellow" },
    static = { closed = "", open = "", hl = "MinimalFolderYellow" },
    dist = { closed = "", open = "", hl = "MinimalFolderWhite" },
    build = { closed = "", open = "", hl = "MinimalFolderWhite" },
    out = { closed = "", open = "", hl = "MinimalFolderWhite" },
    output = { closed = "", open = "", hl = "MinimalFolderWhite" },
    target = { closed = "", open = "", hl = "MinimalFolderWhite" },
    logs = { closed = "", open = "", hl = "MinimalFolderOrange" },
    log = { closed = "", open = "", hl = "MinimalFolderOrange" },
    vendor = { closed = "", open = "", hl = "MinimalFolderWhite" },
    [".venv"] = { closed = "", open = "", hl = "MinimalFolderWhite" },
    venv = { closed = "", open = "", hl = "MinimalFolderWhite" },
    [".cache"] = { closed = "", open = "", hl = "MinimalFolderWhite" },
    tmp = { closed = "", open = "", hl = "MinimalFolderWhite" },
    temp = { closed = "", open = "", hl = "MinimalFolderWhite" },

    auth = { closed = "", open = "", hl = "MinimalFolderRed" },
    security = { closed = "", open = "", hl = "MinimalFolderRed" },
    keys = { closed = "", open = "", hl = "MinimalFolderRed" },
    certs = { closed = "", open = "", hl = "MinimalFolderRed" },
  }

  local FOLDER_NAME_PATTERNS = {
    { pat = "test", closed = "", open = "", hl = "MinimalFolderGreen" },
    { pat = "spec", closed = "", open = "", hl = "MinimalFolderGreen" },
    { pat = "mock", closed = "", open = "", hl = "MinimalFolderLime" },
    { pat = "handler", closed = "", open = "", hl = "MinimalFolderOrange" },
    { pat = "control", closed = "", open = "", hl = "MinimalFolderOrange" },
    { pat = "rout", closed = "", open = "", hl = "MinimalFolderIndigo" },
    { pat = "service", closed = "", open = "", hl = "MinimalFolderPurple" },
    { pat = "hook", closed = "", open = "", hl = "MinimalFolderPurple" },
    { pat = "util", closed = "", open = "", hl = "MinimalFolderPurple" },
    { pat = "helper", closed = "", open = "", hl = "MinimalFolderPurple" },
    { pat = "config", closed = "", open = "", hl = "MinimalFolderYellow" },
    { pat = "setting", closed = "", open = "", hl = "MinimalFolderYellow" },
    { pat = "component", closed = "", open = "", hl = "MinimalFolderCyan" },
    { pat = "model", closed = "", open = "", hl = "MinimalFolderGreen" },
    { pat = "schema", closed = "", open = "", hl = "MinimalFolderGreen" },
    { pat = "migrat", closed = "", open = "", hl = "MinimalFolderGreen" },
    { pat = "style", closed = "", open = "", hl = "MinimalFolderBlue" },
    { pat = "theme", closed = "", open = "", hl = "MinimalFolderMagenta" },
    { pat = "asset", closed = "", open = "", hl = "MinimalFolderMagenta" },
    { pat = "image", closed = "", open = "", hl = "MinimalFolderMagenta" },
    { pat = "font", closed = "", open = "", hl = "MinimalFolderMagenta" },
    { pat = "doc", closed = "", open = "", hl = "MinimalFolderIndigo" },
    { pat = "script", closed = "", open = "", hl = "MinimalFolderGreen" },
    { pat = "auth", closed = "", open = "", hl = "MinimalFolderRed" },
    { pat = "docker", closed = "", open = "", hl = "MinimalFolderCyan" },
  }

  local FILE_NAME_ROLES = {
    { pat = "^test_", icon = "", fixed_color = P.green },
    { pat = "_test%.", icon = "", fixed_color = P.green },
    { pat = "%.test%.", icon = "", fixed_color = P.green },
    { pat = "%.spec%.", icon = "", fixed_color = P.green },
    { pat = "^spec_", icon = "", fixed_color = P.green },
    { pat = "%.d%.ts$", icon = "", fixed_color = P.purple },
    { pat = "^%.env", icon = "", fixed_color = P.yellow },
    { pat = "^dockerfile", icon = "", fixed_color = P.cyan },
    { pat = "compose%.ya?ml$", icon = "", fixed_color = P.cyan },
    { pat = "^readme", icon = "", fixed_color = P.blue },
    { pat = "^license", icon = "", fixed_color = P.yellow },
    { pat = "^changelog", icon = "", fixed_color = P.green },
    { pat = "^contributing", icon = "", fixed_color = P.green },
    { pat = "^security", icon = "", fixed_color = P.red },
    { pat = "%.config%.", icon = "", use_lang_color = true },
    { pat = "^config%.", icon = "", use_lang_color = true },
    { pat = "_config%.", icon = "", use_lang_color = true },
    { pat = "^settings?%.", icon = "", use_lang_color = true },
    { pat = "^vite%.config", icon = "", fixed_color = P.purple },
    { pat = "^tailwind%.config", icon = "", fixed_color = P.green },
    { pat = "^eslint", icon = "", fixed_color = P.purple },
    { pat = "^%.?prettier", icon = "", fixed_color = P.green },
    { pat = "router", icon = "", use_lang_color = true },
    { pat = "routes?", icon = "", use_lang_color = true },
    { pat = "handler", icon = "", use_lang_color = true },
    { pat = "controller", icon = "", use_lang_color = true },
    { pat = "service", icon = "", use_lang_color = true },
    { pat = "worker", icon = "", use_lang_color = true },
    { pat = "middleware", icon = "", use_lang_color = true },
    { pat = "schema", icon = "", use_lang_color = true },
    { pat = "model", icon = "", use_lang_color = true },
    { pat = "migrat", icon = "", use_lang_color = true },
    { pat = "hook", icon = "", use_lang_color = true },
    { pat = "util", icon = "", use_lang_color = true },
    { pat = "helper", icon = "", use_lang_color = true },
    { pat = "auth", icon = "", use_lang_color = true },
    { pat = "secret", icon = "", fixed_color = P.red },
  }

  local HL_COLOR_GROUPS = {
    MinimalFolderSlate = P.white,
    MinimalFolderSlateOpen = P.white,
    MinimalFolderMuted = P.white,
    MinimalFolderStarlight = P.white,
    MinimalFolderBlue = P.blue,
    MinimalFolderCyan = P.cyan,
    MinimalFolderGreen = P.green,
    MinimalFolderLime = P.lime,
    MinimalFolderYellow = P.yellow,
    MinimalFolderOrange = P.orange,
    MinimalFolderRed = P.red,
    MinimalFolderMagenta = P.magenta,
    MinimalFolderPurple = P.purple,
    MinimalFolderIndigo = P.indigo,
    MinimalFolderWhite = P.white,
  }

  -- Mono reads as plain folders; others keep hollow->filled pair but vivid uses filled->open filled.
  local _folder_glyph_patch = nil
  if opts.theme_name == "mono" then
    _folder_glyph_patch = function(spec_closed, spec_open)
      return "\239\132\148", "\239\132\149"
    end
  elseif opts.theme_name == "vivid" then
    _folder_glyph_patch = function(spec_closed, spec_open)
      return "\239\132\145", "\239\132\149"
    end
  end

  local LIGHT_PALETTE_MAP = {}
  for slot, hex in pairs(opts.light or {}) do
    local base_hex = P[slot]
    if base_hex then LIGHT_PALETTE_MAP[base_hex:lower()] = hex end
  end

  local dynamic_color_hl = {}
  local adapt_hex_for_bg
  local function get_hl_for_hex(hex)
    local c = (type(hex) == "string" and hex:match("^#%x%x%x%x%x%x$")) and hex:lower() or P.white:lower()
    local grp = dynamic_color_hl[c]
    local fg = adapt_hex_for_bg(c)
    if not grp then
      grp = "VividIconHex_" .. c:sub(2)
      dynamic_color_hl[c] = grp
      vim.api.nvim_set_hl(0, grp, { fg = fg })
    else
      local cur = vim.api.nvim_get_hl(0, { name = grp })
      if not cur or not cur.fg then
        vim.api.nvim_set_hl(0, grp, { fg = fg })
      end
    end
    return grp
  end

  local function hex_to_rgb(hex)
    if type(hex) ~= "string" then return nil end
    local clean = hex:gsub("^#", "")
    if #clean ~= 6 then return nil end
    local r = tonumber(clean:sub(1, 2), 16)
    local g = tonumber(clean:sub(3, 4), 16)
    local b = tonumber(clean:sub(5, 6), 16)
    if not r or not g or not b then return nil end
    return r, g, b
  end

  adapt_hex_for_bg = function(hex)
    if type(hex) ~= "string" then return hex end
    local clean = hex:lower()
    if vim.o.background ~= "light" then
      return clean
    end
    if LIGHT_PALETTE_MAP[clean] then
      return LIGHT_PALETTE_MAP[clean]
    end
    local r, g, b = hex_to_rgb(clean)
    if not r then return clean end
    return string.format("#%02x%02x%02x", math.floor(r * 0.58), math.floor(g * 0.58), math.floor(b * 0.58))
  end

  function M.apply_highlights()
    local is_light = (vim.o.background == "light")
    for group, fg in pairs(HL_COLOR_GROUPS) do
      vim.api.nvim_set_hl(0, group, { fg = adapt_hex_for_bg(fg) })
    end
    for hex, grp in pairs(dynamic_color_hl) do
      vim.api.nvim_set_hl(0, grp, { fg = adapt_hex_for_bg(hex) })
    end

    if is_light then
      local ok_dev, devicons = pcall(require, "nvim-web-devicons")
      if ok_dev and devicons.get_icons then
        for _, meta in pairs(devicons.get_icons() or {}) do
          if type(meta) == "table" and meta.name and meta.color then
            vim.api.nvim_set_hl(0, "DevIcon" .. meta.name, { fg = adapt_hex_for_bg(meta.color) })
          end
        end
      end
    end

    vim.api.nvim_set_hl(0, "NvimTreeFolderIcon", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeClosedFolderIcon", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeOpenedFolderIcon", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeEmptyFolderIcon", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeSymlinkFolderIcon", { fg = adapt_hex_for_bg(P.cyan) })
    vim.api.nvim_set_hl(0, "NvimTreeFolderArrowClosed", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeFolderArrowOpen", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeIndentMarker", { fg = is_light and "#6b7280" or "#4b5263" })

    vim.api.nvim_set_hl(0, "NvimTreeFileIcon", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "DevIconDefault", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeGitDirtyIcon", { fg = adapt_hex_for_bg(P.yellow) })
    vim.api.nvim_set_hl(0, "NvimTreeGitStagedIcon", { fg = adapt_hex_for_bg(P.green) })
    vim.api.nvim_set_hl(0, "NvimTreeGitNewIcon", { fg = adapt_hex_for_bg(P.green) })
    vim.api.nvim_set_hl(0, "NvimTreeGitDeletedIcon", { fg = adapt_hex_for_bg(P.red) })
    vim.api.nvim_set_hl(0, "NvimTreeGitRenamedIcon", { fg = adapt_hex_for_bg(P.purple) })
    vim.api.nvim_set_hl(0, "NvimTreeGitIgnoredIcon", { fg = adapt_hex_for_bg(P.white) })
    vim.api.nvim_set_hl(0, "NvimTreeGitDirty", { fg = adapt_hex_for_bg(P.yellow), bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeGitStaged", { fg = adapt_hex_for_bg(P.green), bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeGitNew", { fg = adapt_hex_for_bg(P.green), bold = true })
    vim.api.nvim_set_hl(0, "NvimTreeGitDeleted", { fg = adapt_hex_for_bg(P.red) })
    vim.api.nvim_set_hl(0, "NvimTreeGitRenamed", { fg = adapt_hex_for_bg(P.purple) })
  end

  function M.setup_devicons()
    local ok_dev, devicons = pcall(require, "nvim-web-devicons")
    if not ok_dev then return end

    local existing_icons = devicons.get_icons()
    local harmonized = {}
    for key, meta in pairs(existing_icons or {}) do
      if type(meta) == "table" and meta.icon and meta.name then
        harmonized[key] = {
          icon = meta.icon,
          color = meta.color,
          name = meta.name,
        }
      end
    end
    for ext, meta in pairs(M.extension_overrides) do
      harmonized[ext] = meta
    end

    devicons.setup({
      default = true,
      color_icons = true,
      override = harmonized,
      override_by_extension = M.extension_overrides,
      override_by_filename = M.filename_overrides,
      default_icon = { icon = "", color = P.white, name = "Default" },
    })
    pcall(devicons.set_default_icon, "", P.white, 75)
    M.apply_highlights()
  end

  function M.resolve_file_icon(fname, ext, filetype)
    -- Cache for devicon lookups (key: "fname|ext|filetype")
    if not M._icon_cache then M._icon_cache = {} end
    local cache_key = (fname or "") .. "|" .. (ext or "") .. "|" .. (filetype or "")
    if M._icon_cache[cache_key] then
      return M._icon_cache[cache_key].icon, M._icon_cache[cache_key].hl
    end

    local ok_dev, d = pcall(require, "nvim-web-devicons")
    local name_str = fname or ""
    local ext_str = ext or ""
    if ext_str == "" and name_str:find("%.") then
      ext_str = name_str:match("%.([^%.]+)$") or ""
    end
    local lower_name = name_str:lower()
    local lower_ext = ext_str:lower()

    local exact = M.filename_overrides[name_str] or M.filename_overrides[lower_name]
    if exact then
      local icon, hl = exact.icon, get_hl_for_hex(exact.color)
      M._icon_cache[cache_key] = { icon = icon, hl = hl }
      return icon, hl
    end

    local lang_meta = M.extension_overrides[lower_ext]
    local dev_icon, dev_hl, dev_color
    if ok_dev then
      dev_icon, dev_color = d.get_icon_color(name_str, ext_str, { default = false })
      if not dev_icon and filetype and filetype ~= "" then
        dev_icon, dev_color = d.get_icon_color_by_filetype(filetype, { default = false })
      end
      dev_icon, dev_hl = d.get_icon(name_str, ext_str, { default = false })
      if not dev_icon and filetype and filetype ~= "" then
        dev_icon, dev_hl = d.get_icon_by_filetype(filetype, { default = false })
      end
    end
    local lang_hex = (lang_meta and lang_meta.color) or (dev_color and dev_color) or P.white

    if lower_name ~= "" then
      for _, rule in ipairs(FILE_NAME_ROLES) do
        if lower_name:find(rule.pat) then
          local color_hex = rule.fixed_color or lang_hex
          local icon, hl = rule.icon, get_hl_for_hex(color_hex)
          M._icon_cache[cache_key] = { icon = icon, hl = hl }
          return icon, hl
        end
      end
    end

    if lang_meta then
      local icon, hl = lang_meta.icon, get_hl_for_hex(lang_meta.color)
      M._icon_cache[cache_key] = { icon = icon, hl = hl }
      return icon, hl
    end
    if dev_icon and dev_hl then
      M._icon_cache[cache_key] = { icon = dev_icon, hl = dev_hl }
      return dev_icon, dev_hl
    end
    local icon, hl = "", get_hl_for_hex(P.white)
    M._icon_cache[cache_key] = { icon = icon, hl = hl }
    return icon, hl
  end

  function M.resolve_folder_icon(folder_name, is_open, is_empty)
    local cache_key = "folder|" .. (folder_name or "") .. "|" .. tostring(is_open) .. "|" .. tostring(is_empty)
    if M._icon_cache and M._icon_cache[cache_key] then
      return M._icon_cache[cache_key].icon, M._icon_cache[cache_key].hl
    end

    local key = (folder_name or ""):lower()
    local spec = M.folder_specs[key]
    if not spec and key ~= "" then
      for _, rule in ipairs(FOLDER_NAME_PATTERNS) do
        if key:find(rule.pat, 1, true) then
          spec = rule
          break
        end
      end
    end
    local icon, hl
    if spec then
      if _folder_glyph_patch then
        local fc, fo = _folder_glyph_patch(spec.closed, spec.open)
        icon, hl = (is_open and fo or fc), spec.hl
      else
        icon, hl = (is_open and spec.open or spec.closed), spec.hl
      end
    else
      local gc, go = "", ""
      if _folder_glyph_patch then gc, go = _folder_glyph_patch(gc, go) end
      if is_open then icon, hl = go, "MinimalFolderWhite"
      elseif is_empty then icon, hl = gc, "MinimalFolderWhite"
      else icon, hl = gc, "MinimalFolderWhite" end
    end
    if not M._icon_cache then M._icon_cache = {} end
    M._icon_cache[cache_key] = { icon = icon, hl = hl }
    return icon, hl
  end

  function M.create_decorator(api)
    if not api or not api.Decorator then return nil end
    local VividIconDecorator = api.Decorator:extend()

    function VividIconDecorator:new()
      self.enabled = true
      self.highlight_range = "none"
      self.icon_placement = "none"
    end

    function VividIconDecorator:icon_node(node)
      if not node then return nil end
      if node.type == "directory" then
        local is_empty = (node.has_children == false) and (#(node.nodes or {}) == 0)
        local icon_str, hl_grp = M.resolve_folder_icon(node.name, node.open, is_empty)
        return { str = icon_str, hl = { hl_grp } }
      elseif node.type == "file" then
        local icon_str, hl_grp = M.resolve_file_icon(node.name, node.extension, nil)
        return { str = icon_str, hl = { hl_grp } }
      end
      return nil
    end

    return VividIconDecorator
  end


  return M
end

return { build = build }
