# KiranaUI CLI Scaffolder (`new` & `generate`)

Inspired by Angular CLI (`ng new`, `ng g`), KiranaUI includes a **100% pure-Kirana, template-driven CLI scaffolder** (`cli/main.krn`) with zero Node or Python dependencies.

It provides clean, modular project templates and schematic generators **without restricting your layout**—if you customize paths in `kirana.json`, every generator automatically respects your custom directories.

## 1. Create a New Project (`new`)

```powershell
# Tier 1: Single-file starter + kirana.json
kirana run cli/main.krn -- new quick_tool --template minimal

# Tier 2 (Default): Standard modular app (config, models, services, stores, components, views)
kirana run cli/main.krn -- new my_app

# Tier 3: Pro frameless studio shell (Activity Rail, Shortcuts, PageRouter, CommandPalette)
kirana run cli/main.krn -- new photo_desk --template studio
```

## 2. Generate Modular Building Blocks (`g` / `generate`)

Run inside any KiranaUI project (or pass `--dir <project_root>`):

| Command | Alias | Generated Files |
| :--- | :--- | :--- |
| `generate view settings` | `g v settings` | `src/views/settings_view.krn` |
| `generate component metric_card` | `g c metric_card` | `src/components/metric_card.krn` |
| `generate service export` | `g s export` | `src/services/export_service.krn` + `tests/export_service_test.krn` |
| `generate store filters` | `g st filters` | `src/stores/filters_store.krn` |
| `generate model project` | `g m project` | `src/models/project.krn` |

## 3. Non-Restrictive Custom Layouts via `kirana.json`

Want `app/pages` instead of `src/views`? Override any path in `kirana.json` and `kiranaui g` adapts automatically:

```json
{
  "paths": { "src": "app", "tests": "spec", "out": "dist" },
  "schematics": {
    "views": "app/pages",
    "components": "app/ui",
    "services": "app/services",
    "stores": "app/state",
    "models": "app/models"
  }
}
```

## 4. Compile Standalone `kiranaui-cli.exe`

```powershell
$env:KIRANA_LIB_DIRS = "cli;cli/commands"
kirana build cli/main.krn -o dist/kiranaui-cli.exe
.\dist\kiranaui-cli.exe new hello_studio --template studio
```
