const std = @import("std");
const ui = @import("kiranaui_core");

test "css color parser supports hex, rgb, rgba, and named colors" {
    const c1 = ui.color.Color.parseCss("#ef4444").?;
    try std.testing.expectEqual(@as(u8, 0xef), c1.r);
    try std.testing.expectEqual(@as(u8, 0x44), c1.g);
    try std.testing.expectEqual(@as(u8, 0x44), c1.b);
    try std.testing.expectEqual(@as(u8, 255), c1.a);

    const c2 = ui.color.Color.parseCss("#0f8").?;
    try std.testing.expectEqual(@as(u8, 0x00), c2.r);
    try std.testing.expectEqual(@as(u8, 0xff), c2.g);
    try std.testing.expectEqual(@as(u8, 0x88), c2.b);

    const c3 = ui.color.Color.parseCss("rgba(10, 20, 30, 0.5)").?;
    try std.testing.expectEqual(@as(u8, 10), c3.r);
    try std.testing.expectEqual(@as(u8, 20), c3.g);
    try std.testing.expectEqual(@as(u8, 30), c3.b);
    try std.testing.expect(c3.a >= 127 and c3.a <= 128);

    const c4 = ui.color.Color.parseCss("crimson").?;
    try std.testing.expectEqual(@as(u8, 220), c4.r);
}

test "css variables, flexbox centering, grid layout, hit-test, callbacks, and pixel rendering" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Test App", 400, 300);
    defer app.destroy();

    try app.setCssVar("--accent", "#dc2626");
    try app.setCssVar("--surface", "#18181b");

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(root, "display: flex; flex-direction: column; justify-content: center; align-items: center; gap: 12px; padding: 20px; background: var(--surface);", .base);

    const title = try app.tree.createNode(.text);
    _ = try app.tree.setText(title, "KiranaUI");
    _ = try app.tree.setStyleCss(title, "font-size: 24px; color: #ffffff; font-weight: bold;", .base);

    const btn = try app.tree.createNode(.button);
    _ = try app.tree.setText(btn, "Click");
    _ = try app.tree.setStyleCss(btn, "width: 140px; height: 44px; background: var(--accent); border-radius: 10px; color: #ffffff;", .base);
    _ = try app.tree.setStyleCss(btn, "background: #ef4444;", .hover);

    const input = try app.tree.createNode(.input);
    _ = try app.tree.setStyleCss(input, "width: 200px; height: 36px; background: #27272a; border: 1px solid #52525b;", .base);

    _ = try app.tree.appendChild(root, title);
    _ = try app.tree.appendChild(root, btn);
    _ = try app.tree.appendChild(root, input);
    app.tree.root = root;

    const StaticCb = struct {
        var clicks: i64 = 0;
        var last_node: i64 = 0;
        fn onEv(cb_id: i64, ev_kind: i64, node_id: i64) callconv(.c) void {
            if (cb_id == 77 and ev_kind == 1) {
                clicks += 1;
                last_node = node_id;
            }
        }
    };
    app.callback = StaticCb.onEv;
    app.tree.get(btn).?.on_click_cb = 77;

    const rgba = try app.renderFrame();
    try std.testing.expectEqual(@as(usize, 400 * 300 * 4), rgba.len);

    // Verify Flexbox centered the button horizontally: x == (400 - 140) / 2 == 130
    const br = app.tree.getConst(btn).?.rect;
    try std.testing.expectApproxEqAbs(@as(f32, 130.0), br.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 140.0), br.w, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 44.0), br.h, 0.5);

    // Verify rendered pixel inside button center has crimson accent (#dc2626) or white text
    const cx: usize = @intFromFloat(br.x + 8);
    const cy: usize = @intFromFloat(br.y + 8);
    const idx = (cy * 400 + cx) * 4;
    try std.testing.expectEqual(@as(u8, 0xdc), rgba[idx + 0]);
    try std.testing.expectEqual(@as(u8, 0x26), rgba[idx + 1]);
    try std.testing.expectEqual(@as(u8, 0x26), rgba[idx + 2]);

    // Verify hover changes computed background to #ef4444 and pointer down+up fires click callback
    const hit_x: i32 = @intFromFloat(br.x + 10);
    const hit_y: i32 = @intFromFloat(br.y + 10);
    try std.testing.expectEqual(btn, app.dispatchPointer(hit_x, hit_y, 0));
    const hovered_rgba = try app.renderFrame();
    try std.testing.expectEqual(@as(u8, 0xef), hovered_rgba[idx + 0]);

    _ = app.dispatchPointer(hit_x, hit_y, 1);
    _ = app.dispatchPointer(hit_x, hit_y, 2);
    try std.testing.expectEqual(@as(i64, 1), StaticCb.clicks);
    try std.testing.expectEqual(@as(i64, @intCast(btn)), StaticCb.last_node);

    // Verify clicking input focuses it and keyboard typing appends characters
    const ir = app.tree.getConst(input).?.rect;
    _ = app.dispatchPointer(@intFromFloat(ir.x + 10), @intFromFloat(ir.y + 10), 1);
    app.dispatchKey('O');
    app.dispatchKey('K');
    try std.testing.expectEqualStrings("OK", app.tree.getConst(input).?.text.items);
    app.dispatchKey(8); // backspace
    try std.testing.expectEqualStrings("O", app.tree.getConst(input).?.text.items);
}

test "css grid layout divides columns evenly" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Grid", 320, 200);
    defer app.destroy();

    const grid = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(grid, "display: grid; grid-template-columns: 2; gap: 20px; padding: 10px;", .base);
    const c1 = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(c1, "height: 50px;", .base);
    const c2 = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(c2, "height: 50px;", .base);
    _ = try app.tree.appendChild(grid, c1);
    _ = try app.tree.appendChild(grid, c2);
    app.tree.root = grid;
    app.ensureLayout();

    // Inner width = 320 - 20 = 300; 2 cols with 20px gap => each cell = 140px
    const r1 = app.tree.getConst(c1).?.rect;
    const r2 = app.tree.getConst(c2).?.rect;
    try std.testing.expectApproxEqAbs(@as(f32, 10.0), r1.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 140.0), r1.w, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 170.0), r2.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 140.0), r2.w, 0.5);
}
