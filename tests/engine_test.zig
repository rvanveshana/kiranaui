const std = @import("std");
const ui = @import("kiranaui_core");
const c_api = @import("kiranaui_c_api");
const c_h = @import("kiranaui_h");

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

test "css variables, flexbox centering, hit-test, callbacks, and pixel rendering" {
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
    _ = try app.tree.setPlaceholder(input, "Type here...");
    _ = try app.tree.setStyleCss(input, "width: 200px; height: 36px; background: #27272a; border: 1px solid #52525b;", .base);

    _ = try app.tree.appendChild(root, title);
    _ = try app.tree.appendChild(root, btn);
    _ = try app.tree.appendChild(root, input);
    app.tree.root = root;

    const StaticCb = struct {
        var clicks: i64 = 0;
        var submits: i64 = 0;
        var last_node: i64 = 0;
        fn onEv(cb_id: i64, ev_kind: i64, node_id: i64) callconv(.c) void {
            if (cb_id == 77 and ev_kind == 1) {
                clicks += 1;
                last_node = node_id;
            } else if (cb_id == 88 and ev_kind == 4) {
                submits += 1;
            }
        }
    };
    app.callback = StaticCb.onEv;
    app.tree.get(btn).?.on_click_cb = 77;
    app.tree.get(input).?.on_submit_cb = 88;

    const rgba = try app.renderFrame();
    try std.testing.expectEqual(@as(usize, 400 * 300 * 4), rgba.len);

    const br = app.tree.getConst(btn).?.rect;
    try std.testing.expectApproxEqAbs(@as(f32, 130.0), br.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 140.0), br.w, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 44.0), br.h, 0.5);

    const cx: usize = @intFromFloat(br.x + 8);
    const cy: usize = @intFromFloat(br.y + 8);
    const idx = (cy * 400 + cx) * 4;
    try std.testing.expectEqual(@as(u8, 0xdc), rgba[idx + 0]);
    try std.testing.expectEqual(@as(u8, 0x26), rgba[idx + 1]);
    try std.testing.expectEqual(@as(u8, 0x26), rgba[idx + 2]);

    const hit_x: i32 = @intFromFloat(br.x + 10);
    const hit_y: i32 = @intFromFloat(br.y + 10);
    try std.testing.expectEqual(btn, app.dispatchPointer(hit_x, hit_y, 0));
    const hovered_rgba = try app.renderFrame();
    try std.testing.expectEqual(@as(u8, 0xef), hovered_rgba[idx + 0]);

    _ = app.dispatchPointer(hit_x, hit_y, 1);
    _ = app.dispatchPointer(hit_x, hit_y, 2);
    try std.testing.expectEqual(@as(i64, 1), StaticCb.clicks);
    try std.testing.expectEqual(@as(i64, @intCast(btn)), StaticCb.last_node);

    // Input editing, cursor movement (Left/Home/End/Delete), and Enter submit
    const ir = app.tree.getConst(input).?.rect;
    _ = app.dispatchPointer(@intFromFloat(ir.x + 10), @intFromFloat(ir.y + 10), 1);
    app.dispatchKey('A');
    app.dispatchKey('C');
    app.dispatchSpecialKey(.left);
    app.dispatchKey('B');
    try std.testing.expectEqualStrings("ABC", app.tree.getConst(input).?.text.items);
    app.dispatchSpecialKey(.home);
    app.dispatchSpecialKey(.delete);
    try std.testing.expectEqualStrings("BC", app.tree.getConst(input).?.text.items);
    app.dispatchSpecialKey(.enter);
    try std.testing.expectEqual(@as(i64, 1), StaticCb.submits);
}

test "checkbox, toggle, slider drag, progress, scroll wheel, and node recycling" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Widgets", 420, 260);
    defer app.destroy();

    const root = try app.tree.createNode(.scroll);
    _ = try app.tree.setStyleCss(root, "display: flex; flex-direction: column; gap: 10px; padding: 12px; background: #0f172a;", .base);

    const chk = try app.tree.createNode(.checkbox);
    _ = try app.tree.setText(chk, "Enable sync");
    const tog = try app.tree.createNode(.toggle);
    _ = try app.tree.setText(tog, "Dark mode");
    const sld = try app.tree.createNode(.slider);
    _ = try app.tree.setStyleCss(sld, "width: 200px; height: 26px;", .base);
    app.tree.get(sld).?.min_value = 0;
    app.tree.get(sld).?.max_value = 100;
    const prog = try app.tree.createNode(.progress);
    _ = try app.tree.setStyleCss(prog, "width: 200px; height: 10px;", .base);
    app.tree.get(prog).?.value = 60;

    _ = try app.tree.appendChild(root, chk);
    _ = try app.tree.appendChild(root, tog);
    _ = try app.tree.appendChild(root, sld);
    _ = try app.tree.appendChild(root, prog);

    // Add extra tall boxes to force vertical scroll overflow
    var temp_ids: [8]ui.tree.NodeId = undefined;
    for (&temp_ids) |*slot| {
        const b = try app.tree.createNode(.box);
        _ = try app.tree.setStyleCss(b, "height: 60px; background: #1e293b; border-radius: 8px;", .base);
        _ = try app.tree.appendChild(root, b);
        slot.* = b;
    }

    app.tree.root = root;
    _ = try app.renderFrame();

    // Click checkbox -> value flips 0 -> 1
    const cr = app.tree.getConst(chk).?.rect;
    _ = app.dispatchPointer(@intFromFloat(cr.x + 8), @intFromFloat(cr.y + 8), 1);
    _ = app.dispatchPointer(@intFromFloat(cr.x + 8), @intFromFloat(cr.y + 8), 2);
    try std.testing.expectEqual(@as(i64, 1), app.tree.getConst(chk).?.value);

    // Click toggle -> value flips 0 -> 1
    const tr = app.tree.getConst(tog).?.rect;
    _ = app.dispatchPointer(@intFromFloat(tr.x + 12), @intFromFloat(tr.y + 8), 1);
    _ = app.dispatchPointer(@intFromFloat(tr.x + 12), @intFromFloat(tr.y + 8), 2);
    try std.testing.expectEqual(@as(i64, 1), app.tree.getConst(tog).?.value);

    // Drag slider to midpoint -> value ~50
    const sr = app.tree.getConst(sld).?.rect;
    _ = app.dispatchPointer(@intFromFloat(sr.x + sr.w * 0.5), @intFromFloat(sr.y + sr.h * 0.5), 1);
    _ = app.dispatchPointer(@intFromFloat(sr.x + sr.w * 0.5), @intFromFloat(sr.y + sr.h * 0.5), 2);
    try std.testing.expect(app.tree.getConst(sld).?.value >= 48 and app.tree.getConst(sld).?.value <= 52);

    // Mouse wheel scrolls root container
    app.dispatchWheel(50, 50, -120);
    try std.testing.expect(app.tree.getConst(root).?.scroll_y > 0);
    _ = try app.renderFrame();

    // Destroying a subtree recycles its slot with a bumped generation (ABA protection)
    const victim = temp_ids[0];
    app.tree.destroySubtree(victim);
    try std.testing.expect(app.tree.get(victim) == null);
    const recycled = try app.tree.createNode(.box);
    try std.testing.expectEqual(ui.tree.slotIndex(victim), ui.tree.slotIndex(recycled));
    try std.testing.expect(victim != recycled);
    try std.testing.expect(app.tree.get(victim) == null);
    try std.testing.expect(app.tree.get(recycled) != null);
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

    const r1 = app.tree.getConst(c1).?.rect;
    const r2 = app.tree.getConst(c2).?.rect;
    try std.testing.expectApproxEqAbs(@as(f32, 10.0), r1.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 140.0), r1.w, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 170.0), r2.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, 140.0), r2.w, 0.5);
}

test "Noto Sans TrueType font, SVG vector icon, PNG encoder, z-index overlay, and JSON inspector" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Studio", 360, 240);
    defer app.destroy();

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setTestId(root, "root");
    _ = try app.tree.setStyleCss(root, "display: flex; flex-direction: column; gap: 10px; padding: 16px; background: #0f172a;", .base);

    const heading = try app.tree.createNode(.text);
    _ = try app.tree.setTestId(heading, "title");
    _ = try app.tree.setText(heading, "KiranaUI Noto Sans");
    _ = try app.tree.setStyleCss(heading, "font-size: 20px; font-weight: bold; color: #f8fafc;", .base);

    const icon = try app.tree.createNode(.svg);
    _ = try app.tree.setTestId(icon, "check-icon");
    _ = try app.tree.setSvg(icon, "<svg viewBox=\"0 0 24 24\"><polyline points=\"20 6 9 17 4 12\" stroke=\"currentColor\" stroke-width=\"2.5\" fill=\"none\"/></svg>");
    _ = try app.tree.setStyleCss(icon, "width: 24px; height: 24px; color: #10b981;", .base);

    const radio = try app.tree.createNode(.radio);
    _ = try app.tree.setText(radio, "Option A");
    app.tree.get(radio).?.value = 1;

    const modal = try app.tree.createNode(.box);
    _ = try app.tree.setTestId(modal, "modal-overlay");
    _ = try app.tree.setStyleCss(modal, "position: absolute; top: 40px; left: 40px; width: 120px; height: 60px; z-index: 100; background: #1e293b; border-radius: 10px;", .base);

    _ = try app.tree.appendChild(root, heading);
    _ = try app.tree.appendChild(root, icon);
    _ = try app.tree.appendChild(root, radio);
    _ = try app.tree.appendChild(root, modal);
    app.tree.root = root;

    const rgba = try app.renderFrame();
    try std.testing.expectEqual(@as(usize, 360 * 240 * 4), rgba.len);

    // Verify z-index overlay intercepts clicks above normal flow
    try std.testing.expectEqual(modal, app.dispatchPointer(60, 60, 0));

    // Verify proportional Noto Sans width is compact and non-zero
    const tw = app.fonts.measureLineWidth("KiranaUI", 16, true, "");
    try std.testing.expect(tw > 30.0 and tw < 120.0);

    // Verify PNG encoding produces valid PNG signature
    const png_bytes = try ui.png.encodeRgbaPng(a, 360, 240, rgba);
    defer a.free(png_bytes);
    try std.testing.expect(png_bytes.len > 100);
    try std.testing.expectEqual(@as(u8, 0x89), png_bytes[0]);
    try std.testing.expectEqual(@as(u8, 'P'), png_bytes[1]);
    try std.testing.expectEqual(@as(u8, 'N'), png_bytes[2]);
    try std.testing.expectEqual(@as(u8, 'G'), png_bytes[3]);

    // Verify headless JSON inspector & findByTestId
    try std.testing.expectEqual(icon, ui.inspector.findByTestId(&app.tree, "check-icon"));
    const json = try app.dumpTreeJson();
    defer a.free(json);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"test_id\":\"check-icon\"") != null);
    try std.testing.expect(std.mem.indexOf(u8, json, "\"KiranaUI Noto Sans\"") != null);
}

test "UTF-8 Kannada editing, CSS rgba shadows/gradients/repeat, z-index hitTest, cycle safety, and inspector escaping" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Audit Hardening", 400, 300);
    defer app.destroy();

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(root, "display: grid; grid-template-columns: repeat(3, 1fr); gap: 10px; background: linear-gradient(180deg, rgba(10, 20, 30, 1.0), rgba(40, 50, 60, 1.0)); box-shadow: 0 12px 32px rgba(0, 0, 0, 0.55);", .base);
    app.tree.root = root;

    const inp = try app.tree.createNode(.input);
    _ = try app.tree.setStyleCss(inp, "width: 240px; height: 38px;", .base);
    _ = try app.tree.appendChild(root, inp);

    // Reject duplicate and cyclic appendChild
    try std.testing.expect(!(try app.tree.appendChild(root, inp)));
    try std.testing.expect(!(try app.tree.appendChild(inp, root)));

    // Two overlapping overlays: lower z added AFTER higher z -> higher z MUST still win hitTest
    const ov_hi = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(ov_hi, "position: absolute; top: 10px; left: 10px; width: 80px; height: 40px; z-index: 200;", .base);
    const ov_lo = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(ov_lo, "position: absolute; top: 10px; left: 10px; width: 80px; height: 40px; z-index: 50;", .base);
    _ = try app.tree.appendChild(root, ov_hi);
    _ = try app.tree.appendChild(root, ov_lo);

    app.ensureLayout();
    const rs = app.tree.getConst(root).?.computed;
    try std.testing.expectEqual(@as(u16, 3), rs.grid_columns);
    try std.testing.expect(rs.shadow.color.a > 100);
    try std.testing.expectEqual(@as(f32, 32.0), rs.shadow.blur);
    try std.testing.expect(rs.gradient_end != null);
    try std.testing.expectEqual(ov_hi, app.tree.hitTest(25, 25));

    // Kannada multi-byte UTF-8 input editing: "ಕನ್ನಡ" -> Left, Backspace, Delete must never split codepoints
    ui.events.setFocus(app, inp);
    app.dispatchKey(0x0C95); // ಕ
    app.dispatchKey(0x0CA8); // ನ
    app.dispatchKey(0x0CA1); // ಡ
    try std.testing.expect(std.unicode.utf8ValidateSlice(app.tree.getConst(inp).?.text.items));
    app.dispatchSpecialKey(.left);
    app.dispatchKey(8); // backspace removes ನ
    try std.testing.expect(std.unicode.utf8ValidateSlice(app.tree.getConst(inp).?.text.items));
    try std.testing.expectEqualStrings("ಕಡ", app.tree.getConst(inp).?.text.items);
    app.dispatchSpecialKey(.delete); // removes ಡ
    try std.testing.expectEqualStrings("ಕ", app.tree.getConst(inp).?.text.items);

    // Control char escaping in inspector JSON
    _ = try app.tree.setText(ov_lo, "a\x01b");
    const json = try app.dumpTreeJson();
    defer a.free(json);
    try std.testing.expect(std.mem.indexOf(u8, json, "a\\u0001b") != null);

    // Destroy subtree releases media_rgba backing memory cleanly
    const img = try app.tree.createNode(.image);
    _ = try app.tree.appendChild(root, img);
    const px: [16]u8 = @splat(255);
    _ = try ui.media.uploadFrame(a, app.tree.get(img).?, &px, 2, 2);
    try std.testing.expectEqual(@as(usize, 16), app.tree.getConst(img).?.media_rgba.items.len);
    app.tree.destroySubtree(img);
    try std.testing.expectEqual(@as(usize, 0), app.tree.nodes.items[ui.tree.slotIndex(img)].media_rgba.capacity);
}

test "media zoom panning boundary clamping, drag recovery, and wakeup drain do not panic" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Pan Stress", 320, 240);
    defer app.destroy();

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(root, "width: 320px; height: 240px; background: #000000;", .base);
    const img = try app.tree.createNode(.image);
    _ = try app.tree.setStyleCss(img, "width: 320px; height: 240px;", .base);
    _ = try app.tree.appendChild(root, img);
    app.tree.root = root;

    // Pure white 255 pixels stress bilinear rounding near 255.0 + sub-pixel pan offsets
    const w: usize = 64;
    const h: usize = 48;
    const px = try a.alloc(u8, w * h * 4);
    defer a.free(px);
    @memset(px, 255);
    _ = try ui.media.uploadFrame(a, app.tree.get(img).?, px.ptr, @intCast(w), @intCast(h));

    // Extreme zoom + pan across every quadrant and edge
    const transforms = [_][3]f32{
        .{ 6.0, -5000.0, -5000.0 },
        .{ 6.0, 5000.0, 5000.0 },
        .{ 4.25, 13.7, -29.3 },
        .{ 8.0, 0.0, 0.0 },
        .{ 1.0, 0.0, 0.0 },
    };
    for (transforms) |t| {
        const n = app.tree.get(img).?;
        n.media_zoom = t[0];
        n.media_pan_x = t[1];
        n.media_pan_y = t[2];
        app.tree.dirty = true;
        const rgba = try app.renderFrame();
        try std.testing.expectEqual(@as(usize, 320 * 240 * 4), rgba.len);
    }

    // Interactive drag + synthetic capture-loss pointer_up(-1, -1)
    {
        const n = app.tree.get(img).?;
        n.media_zoom = 3.0;
        n.media_pan_x = 0.0;
        n.media_pan_y = 0.0;
    }
    _ = app.dispatchPointer(160, 120, 1);
    _ = app.dispatchPointer(220, 160, 0);
    _ = app.dispatchPointer(90, 40, 0);
    _ = app.dispatchPointer(-1, -1, 2);
    try std.testing.expect(!app.tree.getConst(img).?.active);

    // Atomic background wakeup flag drains cleanly
    app.wakeup_pending.store(true, .release);
    try std.testing.expect(app.wakeup_pending.swap(false, .acq_rel));
    try std.testing.expect(!app.wakeup_pending.load(.acquire));
}

test "dirty-rect partial repaint matches forced full repaint byte-for-byte" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "DirtyRect", 420, 300);
    defer app.destroy();

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(root, "display: flex; flex-direction: column; gap: 12px; padding: 16px; background: #0f172a;", .base);

    const header = try app.tree.createNode(.text);
    _ = try app.tree.setText(header, "Static Header");
    _ = try app.tree.setStyleCss(header, "font-size: 20px; color: #f8fafc;", .base);

    const btn = try app.tree.createNode(.button);
    _ = try app.tree.setText(btn, "Count: 0");
    _ = try app.tree.setStyleCss(btn, "width: 140px; height: 40px; background: #2563eb; border-radius: 8px; color: #ffffff;", .base);
    _ = try app.tree.setStyleCss(btn, "background: #3b82f6;", .hover);

    const sld = try app.tree.createNode(.slider);
    _ = try app.tree.setStyleCss(sld, "width: 220px; height: 24px;", .base);
    app.tree.get(sld).?.min_value = 0;
    app.tree.get(sld).?.max_value = 100;
    app.tree.get(sld).?.value = 25;

    _ = try app.tree.appendChild(root, header);
    _ = try app.tree.appendChild(root, btn);
    _ = try app.tree.appendChild(root, sld);
    app.tree.root = root;

    // Initial full render
    _ = try app.renderFrame();

    // Mutate only the button hover state and text -> must repaint strictly a sub-rectangle
    const br = app.tree.getConst(btn).?.rect;
    _ = app.dispatchPointer(@intFromFloat(br.x + 12), @intFromFloat(br.y + 12), 0);
    _ = try app.tree.setText(btn, "Count: 1");

    const partial = try app.renderFrame();
    const paint_rect = app.last_paint_rect;
    try std.testing.expect(paint_rect.w > 0.0 and (paint_rect.w < 420.0 or paint_rect.h < 300.0));

    const partial_copy = try a.dupe(u8, partial);
    defer a.free(partial_copy);

    // Force a full repaint and compare every single RGBA byte
    app.tree.invalidateFullRepaint();
    const full = try app.renderFrame();
    try std.testing.expectEqualSlices(u8, full, partial_copy);
}

test "unbounded flex children (>128) and overlays (>32) scale cleanly without hardcoded caps" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "Scale", 400, 300);
    defer app.destroy();

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(root, "display: flex; flex-direction: column; gap: 2px; background: #111827;", .base);
    app.tree.root = root;

    // 200 flex children (exceeds old [128] stack cap)
    var last_child: ui.tree.NodeId = 0;
    for (0..200) |_| {
        const item = try app.tree.createNode(.box);
        _ = try app.tree.setStyleCss(item, "height: 10px; background: #1f2937;", .base);
        _ = try app.tree.appendChild(root, item);
        last_child = item;
    }

    // 40 z-index overlays (exceeds old [32] fixed array cap)
    var top_overlay: ui.tree.NodeId = 0;
    for (0..40) |i| {
        const ov = try app.tree.createNode(.box);
        var css_buf: [128]u8 = undefined;
        const css = try std.fmt.bufPrint(&css_buf, "position: absolute; top: 10px; left: 10px; width: 60px; height: 30px; z-index: {d}; background: #2563eb;", .{i + 1});
        _ = try app.tree.setStyleCss(ov, css, .base);
        _ = try app.tree.appendChild(root, ov);
        top_overlay = ov;
    }

    const rgba = try app.renderFrame();
    try std.testing.expectEqual(@as(usize, 400 * 300 * 4), rgba.len);
    const last_rect = app.tree.getConst(last_child).?.rect;
    try std.testing.expect(last_rect.y > 2000.0);
    try std.testing.expectEqual(top_overlay, app.tree.hitTest(20, 20));
}

test "C-ABI growable text buffer, stateless media upload, modifiers, F1..F12, and click stopPropagation" {
    const raw = c_api.kui_app_create("CAPI", 320, 200) orelse return error.OutOfMemory;
    defer c_api.kui_app_destroy(raw);

    const root = c_api.kui_node_create(raw, 0);
    const parent_btn = c_api.kui_node_create(raw, 2);
    const child_btn = c_api.kui_node_create(raw, 2);
    const img = c_api.kui_node_create(raw, 13);
    _ = c_api.kui_node_set_style(raw, root, "display: flex; flex-direction: column; width: 320px; height: 200px;");
    _ = c_api.kui_node_set_style(raw, parent_btn, "width: 200px; height: 80px; padding: 10px;");
    _ = c_api.kui_node_set_style(raw, child_btn, "width: 100px; height: 40px;");
    _ = c_api.kui_node_set_style(raw, img, "width: 64px; height: 48px;");
    _ = c_api.kui_node_append(raw, root, parent_btn);
    _ = c_api.kui_node_append(raw, parent_btn, child_btn);
    _ = c_api.kui_node_append(raw, root, img);
    _ = c_api.kui_app_mount(raw, root);

    // >10 KB text returns intact without old 8 KB static truncation
    const big_len: usize = 10240;
    const big = try std.testing.allocator.allocSentinel(u8, big_len, 0);
    defer std.testing.allocator.free(big);
    @memset(big, 'K');
    _ = c_api.kui_node_set_text(raw, child_btn, big.ptr);
    const got = std.mem.span(c_api.kui_node_get_text(raw, child_btn));
    try std.testing.expectEqual(big_len, got.len);

    // Stateless media upload + float set_view
    const px = try std.testing.allocator.alloc(u8, 4 * 4 * 4);
    defer std.testing.allocator.free(px);
    @memset(px, 200);
    try std.testing.expectEqual(@as(i64, 1), c_api.media_api.kui_media_upload_frame(raw, img, 4, 4, px.ptr, px.len));
    _ = c_api.media_api.kui_media_set_view(raw, img, 2.5, 15.0, -20.0);

    // Event bubbling with stopPropagation + key modifiers + F1
    const CbState = struct {
        var app_ptr: ?*anyopaque = null;
        var child_hits: i64 = 0;
        var parent_hits: i64 = 0;
        var f1_hits: i64 = 0;
        var last_mods: i64 = 0;
        fn onEv(cb_id: i64, ev_kind: i64, node_id: i64) callconv(.c) void {
            if (cb_id == 101 and ev_kind == 1) {
                child_hits += 1;
                _ = c_api.kui_app_stop_propagation(app_ptr);
            } else if (cb_id == 102 and ev_kind == 1) {
                parent_hits += 1;
            } else if (cb_id == 200 and ev_kind == 9 and node_id == -23) {
                f1_hits += 1;
                last_mods = c_api.kui_app_key_modifiers(app_ptr);
            }
        }
    };
    CbState.app_ptr = raw;
    _ = c_api.kui_app_set_callback(raw, @ptrCast(&CbState.onEv), 0);
    _ = c_api.kui_node_on_event(raw, child_btn, 1, 101);
    _ = c_api.kui_node_on_event(raw, parent_btn, 1, 102);
    _ = c_api.studio_api.kui_app_set_key_handler(raw, 200);

    _ = c_api.kui_app_layout(raw);
    _ = c_api.kui_app_dispatch_pointer(raw, 20, 20, 1);
    _ = c_api.kui_app_dispatch_pointer(raw, 20, 20, 2);
    try std.testing.expectEqual(@as(i64, 1), CbState.child_hits);
    try std.testing.expectEqual(@as(i64, 0), CbState.parent_hits);

    const app_impl: *ui.app.App = @ptrCast(@alignCast(raw));
    app_impl.key_modifiers = ui.platform.KeyMod.ctrl | ui.platform.KeyMod.shift;
    app_impl.dispatchSpecialKey(.f1);
    try std.testing.expectEqual(@as(i64, 1), CbState.f1_hits);
    try std.testing.expectEqual(@as(i64, 3), CbState.last_mods);
}

test "include/kiranaui.h and src/c_api*.zig maintain 1:1 exported symbol parity" {
    comptime {
        @setEvalBranchQuota(50_000);
        const h_decls = @typeInfo(c_h).@"struct".decl_names;
        for (h_decls) |decl_name| {
            if (!std.mem.startsWith(u8, decl_name, "kui_")) continue;
            if (@typeInfo(@TypeOf(@field(c_h, decl_name))) != .@"fn") continue;
            const in_core = @hasDecl(c_api, decl_name);
            const in_media = @hasDecl(c_api.media_api, decl_name);
            const in_studio = @hasDecl(c_api.studio_api, decl_name);
            if (!in_core and !in_media and !in_studio) {
                @compileError("Header declares missing C-ABI export: " ++ decl_name);
            }
            const h_fn = @typeInfo(@TypeOf(@field(c_h, decl_name))).@"fn";
            const zig_fn = if (in_core)
                @typeInfo(@TypeOf(@field(c_api, decl_name))).@"fn"
            else if (in_media)
                @typeInfo(@TypeOf(@field(c_api.media_api, decl_name))).@"fn"
            else
                @typeInfo(@TypeOf(@field(c_api.studio_api, decl_name))).@"fn";
            if (h_fn.param_types.len != zig_fn.param_types.len) {
                @compileError("Parameter count mismatch between kiranaui.h and Zig export: " ++ decl_name);
            }
        }
        const mods = .{ c_api, c_api.media_api, c_api.studio_api };
        for (mods) |M| {
            for (@typeInfo(M).@"struct".decl_names) |decl_name| {
                if (!std.mem.startsWith(u8, decl_name, "kui_")) continue;
                if (!@hasDecl(c_h, decl_name)) {
                    @compileError("Zig C-ABI export missing from include/kiranaui.h: " ++ decl_name);
                }
            }
        }
    }
}

test "narrow titlebar shrinks flexible middle label and keeps right window controls visible" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "NarrowTitlebar", 520, 120);
    defer app.destroy();

    const bar = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(bar, "width: 100%; height: 40px; display: flex; flex-direction: row; align-items: center;", .base);
    const brand = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(brand, "width: 120px; height: 40px; flex-shrink: 0;", .base);
    const middle = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(middle, "flex: 1; min-width: 0px; height: 40px; overflow: hidden;", .base);
    const long_txt = try app.tree.createNode(.text);
    _ = try app.tree.setText(long_txt, "CORDELIA_CRUISE_TRIP | 1050 Total Photos - 0 Selected - 0 Ignored - 1050 Pending");
    _ = try app.tree.setStyleCss(long_txt, "font-size: 12px; white-space: nowrap;", .base);
    _ = try app.tree.appendChild(middle, long_txt);
    const controls = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(controls, "width: 132px; height: 40px; flex-shrink: 0;", .base);

    _ = try app.tree.appendChild(bar, brand);
    _ = try app.tree.appendChild(bar, middle);
    _ = try app.tree.appendChild(bar, controls);
    app.tree.root = bar;
    app.ensureLayout();

    const cr = app.tree.getConst(controls).?.rect;
    try std.testing.expectApproxEqAbs(@as(f32, 132.0), cr.w, 0.5);
    try std.testing.expect(cr.x + cr.w <= 520.5);
    try std.testing.expect(cr.x >= 380.0);
}

test "default button hover and press styles apply automatically and hover bubbles from child icon" {
    const a = std.testing.allocator;
    const app = try ui.app.App.create(a, "HoverDefaults", 300, 120);
    defer app.destroy();

    const root = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(root, "width: 300px; height: 120px; display: flex; flex-direction: row; gap: 8px;", .base);
    const btn = try app.tree.createNode(.button);
    _ = try app.tree.setText(btn, "Save");
    _ = try app.tree.setStyleCss(btn, "width: 80px; height: 32px; background: #203040;", .base);

    const icon_btn = try app.tree.createNode(.box);
    _ = try app.tree.setStyleCss(icon_btn, "width: 40px; height: 32px; background: #203040;", .base);
    app.tree.get(icon_btn).?.on_click_cb = 101;
    app.tree.get(icon_btn).?.on_hover_cb = 202;
    const child_txt = try app.tree.createNode(.text);
    _ = try app.tree.setText(child_txt, "Z");
    _ = try app.tree.setStyleCss(child_txt, "width: 40px; height: 32px;", .base);
    _ = try app.tree.appendChild(icon_btn, child_txt);

    _ = try app.tree.appendChild(root, btn);
    _ = try app.tree.appendChild(root, icon_btn);
    app.tree.root = root;
    app.ensureLayout();

    const base_r = app.tree.getConst(btn).?.computed.background.r;
    // Hover default button lifts RGB without any explicit hover_style
    _ = app.dispatchPointer(20, 16, 0);
    app.ensureLayout();
    try std.testing.expect(app.tree.getConst(btn).?.computed.background.r > base_r);
    // Press default button darkens RGB and reduces opacity
    _ = app.dispatchPointer(20, 16, 1);
    app.ensureLayout();
    try std.testing.expect(app.tree.getConst(btn).?.computed.opacity < 0.95);
    _ = app.dispatchPointer(20, 16, 2);

    // Hovering child text inside icon_btn bubbles hover + active to parent icon_btn
    const H = struct {
        var hover_fired: i64 = 0;
        fn cb(cb_id: i64, _: i64, _: i64) callconv(.c) void {
            if (cb_id == 202) hover_fired += 1;
        }
    };
    app.callback = &H.cb;
    _ = app.dispatchPointer(100, 16, 0);
    app.ensureLayout();
    try std.testing.expectEqual(@as(i64, 1), H.hover_fired);
    try std.testing.expect(app.tree.getConst(icon_btn).?.hovered);
    _ = app.dispatchPointer(100, 16, 1);
    try std.testing.expect(app.tree.getConst(icon_btn).?.active);
    _ = app.dispatchPointer(100, 16, 2);
    try std.testing.expect(!app.tree.getConst(icon_btn).?.active);
}
