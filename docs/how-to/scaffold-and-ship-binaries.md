# How to Scaffold Projects and Ship Native Binaries

Scaffold modular desktop apps with `kiranaui new`, generate views/components/stores/services with `kiranaui g`, bundle icons and fonts, and compile standalone native executables.

KiranaUI includes a pure-Kirana scaffolder (`lib/kiranaui/scaffolder/` + `cli/main.krn`) and zero-config native library discovery (`lib/kiranaui/loader.krn`) so compiled binaries launch with zero CLI arguments.

## Scaffold a New Project (`new`)

Choose from three project tiers depending on app complexity:

```powershell
# Tier 1: Single-file starter (main.krn + kirana.json + .gitignore)
kirana run cli/main.krn -- new quick_tool --template minimal

# Tier 2 (Default): Modular desktop app (config, models, services, stores, components, views)
kirana run cli/main.krn -- new my_app --template app

# Tier 3: Frameless Studio shell (Activity Rail, Shortcuts, PageRouter, CommandPalette)
kirana run cli/main.krn -- new photo_desk --template studio --dir ./projects
```

You can also compile the CLI itself into a standalone binary:

```powershell
kirana build cli/main.krn -o dist/kiranaui-cli.exe
./dist/kiranaui-cli.exe new photo_desk --template studio
```

## Generate Schematics (`g` / `generate`)

Run schematic generators inside your project root (or pass `--dir <project>`):

```powershell
kirana run cli/main.krn -- g view settings --dir ./my_app
kirana run cli/main.krn -- g component metric_card --dir ./my_app
kirana run cli/main.krn -- g service export --dir ./my_app
kirana run cli/main.krn -- g store filters --dir ./my_app
kirana run cli/main.krn -- g model project --dir ./my_app
```

Each generator converts names cleanly to `snake_case` filenames and `PascalCase` class/symbol names via `template_engine.krn`:

| Kind | Alias | Generated File(s) |
| :--- | :---: | :--- |
| `view` | `v` | `<views>/<snake>_view.krn` |
| `component` | `c` | `<components>/<snake>.krn` |
| `service` | `s` | `<services>/<snake>_service.krn` + `<tests>/<snake>_service_test.krn` |
| `store` | `st` | `<stores>/<snake>_store.krn` |
| `model` | `m` | `<models>/<snake>.krn` |

### Customize Schematic Directories in `kirana.json`

`project_meta.resolve_project_paths()` reads `paths` and `schematics` from `kirana.json` dynamically:

```json
{
  "name": "my_app",
  "version": "0.1.0",
  "entry": "src/main.krn",
  "language": "en",
  "paths": {
    "src": "app",
    "deps": ".kirana/deps",
    "devDeps": ".kirana/dev_deps",
    "tests": "spec",
    "out": "dist"
  },
  "build": {
    "binName": "MyApp"
  },
  "schematics": {
    "views": "app/pages",
    "components": "app/ui",
    "services": "app/services",
    "stores": "app/state",
    "models": "app/models"
  }
}
```

## Bundle Window Icons, Fonts, and Static Assets

File Explorer/Desktop icons, Taskbar/window icons, and in-app headers are configured independently so apps have full control over branding:

- **Windows `.exe` file icon (Explorer / Desktop / Shortcuts):** Set `"icon": "assets/icons/app.ico"` (or `.png`) inside `"build"` in `kirana.json` (or pass `--icon <path>` to `kirana build`).
- **Taskbar & Alt+Tab window icon:** Call `app.set_icon(path)` with any `.ico`, `.png`, `.jpg`, `.bmp`, or `.gif` file (KiranaUI natively decodes both PNG-compressed and 32-bit BGRA `.ico` entries as well as standard raster formats).
- **Custom in-app header logo:** Render any `app.image(...).load_image(path)` (including `.ico` or `.png`) or `Icon(app, ...)` inside your own header box.

```kirana
with App("My Desktop App", 1140, 760, "dark") as app:
    app.set_icon("assets/icons/app.ico")   # accepts .ico, .png, .jpg, .bmp, .gif
    app.load_font("Inter", "assets/fonts/Inter-Regular.ttf", false)
    app.load_font("Inter", "assets/fonts/Inter-Bold.ttf", true)
    app.set_default_font("Inter")
    ...
```

## Compile and Package a Standalone Native Executable

1. Build the ReleaseSafe KiranaUI native shared library:

```powershell
zig build -Doptimize=ReleaseSafe -Dcpu=baseline
```

2. AOT-compile your KiranaLang application directly beside `kiranaui.dll` (or `libkiranaui.so` / `libkiranaui.dylib`):

```powershell
kirana build examples/studio_app/main.krn -o zig-out/bin/studio_app.exe
```

3. Ship a single clean distribution folder (~2–4 MB total):

```text
MyApp/
├── studio_app.exe     # AOT-compiled KiranaLang binary (~1.5 MB)
├── kiranaui.dll       # Pure-Zig native UI engine (~1.7 MB; .so / .dylib on Linux/macOS)
└── assets/            # Optional icons, fonts, and images
```

4. Launch with zero CLI arguments:

```powershell
.\zig-out\bin\studio_app.exe
```

### How Native Library Discovery Works (`kiranaui.loader`)

When `App("My App", ...)` starts, `open_kiranaui_library()` searches in this exact order:

1. Explicit `lib_path` argument passed to `App(...)` (either as the 5th argument or legacy 1st `.dll`/`.so`/`.dylib` argument).
2. `KIRANAUI_LIB` environment variable (when set and non-empty).
3. Built-in `kirana.ffi.open("kiranaui")` auto-discovery (checks next to the executable, `zig-out/bin/`, `zig-out/lib/`, `dist/`, `.kirana/deps/`, and system library paths).

If loading fails, `open_kiranaui_library()` raises a descriptive string error telling you which path failed or reminding you to build with `zig build -Doptimize=ReleaseSafe` or set `KIRANAUI_LIB`.

### Build the WebAssembly Target

To compile the core rendering engine to WebAssembly:

```powershell
zig build wasm
```

This emits `zig-out/bin/kiranaui.wasm` using the same pure-Zig layout, CSS, SDF, and font core.

## Related Documentation

- Complete CLI flag and schematic reference: [CSS Properties and CLI Reference](../reference/css-properties-and-cli.md).
- Engine binary architecture and C99 ABI boundary: [Architecture and Rendering Pipeline](../topics/architecture-and-rendering.md).
