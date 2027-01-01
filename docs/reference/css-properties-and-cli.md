# CSS Properties, Theme Tokens, Icons, and CLI Reference

Exhaustive reference for every CSS property parsed by `src/core/css_parser.zig`, built-in theme palettes (`kiranaui.theme`), SVG icons (`kiranaui.icons`), and the `kiranaui` scaffolder CLI.

## Supported CSS Properties (`src/core/css_parser.zig`)

Pixel lengths accept `12px` or unitless `12`. Functional values (`var(--token, fallback)`, `rgba(...)`, `linear-gradient(...)`, `repeat(...)`) are parsed with balanced-parenthesis tokenization.

### Display, Positioning, and Layering

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `display` | `flex`, `grid`, `block`, `none` | `none` excludes node from layout, painting, and hit-testing. |
| `position` | `relative`, `absolute`, `fixed` | `absolute` and `fixed` position relative to viewport/parent overlay layer. |
| `top`, `right`, `bottom`, `left` | `<px>` | Offsets for absolutely positioned nodes. |
| `z-index` | `<int>` | Positive values paint in Pass 2 sorted ascending (max 32 overlay roots). |
| `overflow`, `overflow-y` | `visible`, `hidden`, `scroll`, `auto` | `scroll`/`auto` enable clipping and vertical scrolling. |

### Flexbox and CSS Grid

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `flex-direction` | `row`, `column` | Main flex axis. |
| `flex-wrap` | `nowrap`, `wrap` | Multi-line wrapping when exceeding available width. |
| `justify-content` | `start`, `center`, `end`, `flex-end`, `space-between`, `space-around` | Main-axis distribution. |
| `align-items` | `start`, `center`, `end`, `flex-end`, `stretch` | Cross-axis alignment of children. |
| `align-self` | `auto`, `start`, `flex-start`, `center`, `end`, `flex-end`, `stretch` | Per-child cross-axis override. |
| `flex`, `flex-grow` | `<float>` | Flex growth factor. |
| `flex-shrink` | `<float>` | Flex shrink factor. |
| `grid-template-columns`, `grid-columns` | `<int>`, `repeat(N, 1fr)`, or space-separated tokens | Equal-width column count. |
| `gap` | `<px>` | Gap between flex or grid items. |

### Sizing and Box Model

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `width`, `height` | `<px>` or `<pct>%` | Fixed logical pixels or parent-relative percentage. |
| `min-width`, `min-height`, `max-width`, `max-height` | `<px>` | Layout size constraints. |
| `padding` | `1`, `2`, or `4` `<px>` values | Also `padding-top`, `padding-right`, `padding-bottom`, `padding-left`. |
| `margin` | `1`, `2`, or `4` `<px>` values | Also `margin-top`, `margin-right`, `margin-bottom`, `margin-left`. |

### Visuals, Borders, Shadows, and Typography

| Property | Accepted Values | Notes |
| :--- | :--- | :--- |
| `background`, `background-color` | `#rgb`, `#rrggbb`, `#rrggbbaa`, `rgb(...)`, `rgba(...)`, named colors, `var(...)`, `linear-gradient(c1, c2)` | Supports `rgba(...)` and `var(...)` inside `linear-gradient(...)`. |
| `color`, `accent-color`, `placeholder-color` | Any CSS color or `var(...)` | `color` also drives SVG `currentColor`. |
| `border`, `border-bottom`, `border-right` | `<width>px solid <color>` | Supports `var(...)` and `rgba(...)`. |
| `border-width`, `border-color`, `border-radius` | `<px>` / color / `<px>` | Anti-aliased SDF rounded corners (`99px` for pills). |
| `box-shadow` | `<offset-x> <offset-y> <blur> <color>` | Soft elevated drop shadow. |
| `opacity` | `0.0` .. `1.0` | Clamped to `[0.0, 1.0]`. |
| `font-size` | `8px` .. `96px` | Clamped to `[8.0, 96.0]` logical pixels. |
| `font-weight` | `normal`, `bold`, or numeric (`>= 600` selects bold) | Selects regular vs. bold font face. |
| `font-family` | Registered font family name | Matches names loaded via `app.load_font()`. |
| `text-align` | `left`, `center`, `right` | Horizontal alignment. |
| `white-space` | `nowrap`, `normal`, `wrap` | `normal`/`wrap` enables multi-line wrapping. |
| `text-overflow` | `clip`, `ellipsis` | Truncates single-line overflow with `...`. |

### Pseudo-State Methods

- `.style(css)` — base default style.
- `.hover_style(css)` — merged while hovered.
- `.active_style(css)` — merged while pressed.
- `.focus_style(css)` — merged while holding keyboard focus.

## Built-In Theme Tokens (`kiranaui.theme`)

Functions: `get_theme_tokens(mode="dark") -> dict`, `apply_theme(app, mode="dark")`, `apply_custom_theme(app, overrides: dict)`. Unrecognized modes fall back to `"dark"`.

| Token | `"dark"` | `"light"` | `"studio"` | `"emerald"` |
| :--- | :---: | :---: | :---: | :---: |
| `--bg` | `#0b0f19` | `#f8fafc` | `#0c0d10` | `#071310` |
| `--surface` | `#131a2a` | `#ffffff` | `#14161b` | `#0d1f1a` |
| `--surface-2` | `#1c2538` | `#f1f5f9` | `#1c1f26` | `#132c25` |
| `--surface-hover` | `#243049` | `#e2e8f0` | `#252933` | `#1b3d34` |
| `--border` | `#26324a` | `#cbd5e1` | `#262a34` | `#1f473c` |
| `--text` | `#f1f5f9` | `#0f172a` | `#eef1f6` | `#ecfdf5` |
| `--text-muted` | `#94a3b8` | `#64748b` | `#8b92a1` | `#6ee7b7` |
| `--accent` | `#6366f1` | `#4f46e5` | `#14b8a6` | `#10b981` |
| `--accent-hover` | `#818cf8` | `#6366f1` | `#2dd4bf` | `#34d399` |
| `--accent-active` | `#4f46e5` | `#4338ca` | `#0d9488` | `#059669` |
| `--success` | `#10b981` | `#059669` | `#14b8a6` | `#22c55e` |
| `--success-soft` | `#064e3b` | `#d1fae5` | `#0b2c2a` | `#064e3b` |
| `--danger` | `#ef4444` | `#dc2626` | `#f43f5e` | `#f43f5e` |
| `--danger-soft` | `#450a0a` | `#fee2e2` | `#3a101b` | `#4c0519` |
| `--danger-hover` | `#f87171` | `#ef4444` | `#fb7185` | `#fb7185` |
| `--warning` | `#f59e0b` | `#d97706` | `#f59e0b` | `#f59e0b` |
| `--warning-soft` | `#451a03` | `#fef3c7` | `#382508` | `#451a03` |
| `--info` | `#38bdf8` | `#0284c7` | `#8b5cf6` | `#06b6d4` |
| `--info-soft` | `#082f49` | `#e0f2fe` | `#24163e` | `#083344` |
| `--input-bg` | `#0f1523` | `#ffffff` | `#101217` | `#091915` |

## Built-In SVG Icon Names (`kiranaui.icons.get_icon`)

`home`, `sliders`, `layers`, `table`, `bell`, `type`, `check`, `plus`, `minus`, `trash`, `search`, `sun`, `moon`, `chevron_down`, `chevron_right`, `chevron_left`, `info`, `alert`, `x`, `star`, `zap`, `user`, `minimize`, `maximize`, `restore`, `palette`, `bar_chart`, `play`, `pause`, `volume`, `film`, `more`, `settings`, `sort`, `grid`, `columns` (`compare`), `sparkles` (`ai`), `folder` (`folder_open`), `undo`, `redo`, `globe`, `download`, `zoom_in`, `zoom_out`, `split`, `eye`, `image`, `refresh`, `filter`.

Raw `<svg viewBox="...">...</svg>` strings pass through unchanged.

## KiranaUI Scaffolder CLI (`cli/main.krn`)

### Commands & Flags

```text
kiranaui new <app_name> [--template minimal|app|studio] [--dir <base>] [--templates <dir>]
kiranaui g | generate <view|component|service|store|model> <name> [--dir <project>] [--templates <dir>]
kiranaui --help | -h
```

| Flag | Default | Description |
| :--- | :--- | :--- |
| `--template` | `"app"` | Project tier for `new`: `"minimal"`, `"app"`, or `"studio"`. |
| `--dir` | `"."` | Parent directory for `new`, or target project root for `generate`. |
| `--templates` | auto-discovered | Explicit templates directory override (auto-checks `lib/kiranaui/scaffolder/templates`, `../lib/kiranaui/scaffolder/templates`, `templates`). |

### Scaffolder Library API (`kiranaui.scaffolder.*`)

- `new_cmd.run_new_project(templates_root, app_name, template="app", base_dir=".") -> str`
- `generate_cmd.run_generate(templates_root, kind, item_name, project_dir=".") -> list` (accepts `view`/`v`, `component`/`c`, `service`/`s`, `store`/`st`, `model`/`m`; raises `str` on unknown kind)
- `project_meta.resolve_project_paths(project_dir) -> dict` (reads `kirana.json` `paths` and `schematics`)
- `template_engine`: `to_snake(raw) -> str`, `to_pascal(raw) -> str`, `render_template(tmpl, vars) -> str`, `ensure_dir(path)`, `write_rendered(templates_root, tmpl_rel, dst_path, vars)`
