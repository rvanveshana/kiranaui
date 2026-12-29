"""Modern CSS-styled interactive counter demo in Python using KiranaUI (identical C-ABI engine)."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "bindings" / "python"))

from kiranaui import App, POINTER_DOWN, POINTER_UP


def main() -> None:
    headless = "--headless" in sys.argv
    with App("KiranaUI Counter (Python)", width=480, height=320) as app:
        app.set_var("--bg", "#0a0a0c").set_var("--card", "#18181b").set_var("--accent", "#dc2626")

        root = app.box(
            "display: flex; flex-direction: column; justify-content: center; "
            "align-items: center; gap: 16px; padding: 24px; background: var(--bg);"
        )
        card = app.box(
            "display: flex; flex-direction: column; align-items: center; gap: 14px; "
            "padding: 24px; width: 320px; background: var(--card); border: 1px solid #27272a; "
            "border-radius: 14px; box-shadow: 0px 8px 20px rgba(0, 0, 0, 0.45);"
        )
        label = app.text("Count: 0", "font-size: 24px; font-weight: bold; color: #f4f4f5;")
        btn = app.button(
            "+ Increment",
            "width: 180px; height: 44px; background: var(--accent); border-radius: 10px; color: #ffffff; font-weight: bold;",
        ).hover_style("background: #ef4444;")

        state = {"count": 0}

        def on_increment(_ev: int, _node: int) -> None:
            state["count"] += 1
            label.text(f"Count: {state['count']}")

        btn.on_click(on_increment)
        card.add(label, btn)
        root.add(card)
        app.mount(root)

        if headless:
            pixels = app.render_rgba()
            bx, by, _, _ = btn.rect
            app.dispatch_pointer(bx + 20, by + 20, POINTER_DOWN)
            app.dispatch_pointer(bx + 20, by + 20, POINTER_UP)
            print(f"KiranaUI v{app.version} | rendered={len(pixels)}B | {label.get_text()} | bg_r={pixels[0]}")
        else:
            app.run()


if __name__ == "__main__":
    main()
