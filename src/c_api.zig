//! Flat C99 ABI export layer (`libkiranaui`) for KiranaLang, Python, C, Rust, Go, and WASM.

const std = @import("std");
const builtin = @import("builtin");
const core = @import("kiranaui_core");
const App = core.app.App;
const NodeId = core.tree.NodeId;
const NodeKind = core.tree.NodeKind;
const SpecialKey = core.platform.SpecialKey;

const global_alloc = if (builtin.os.tag == .freestanding) std.heap.wasm_allocator else std.heap.smp_allocator;
comptime {
    _ = @import("c_api_media.zig");
    _ = @import("c_api_studio.zig");
}

fn toApp(raw: ?*anyopaque) ?*App {
    const p = raw orelse return null;
    return @ptrCast(@alignCast(p));
}

fn cSpan(ptr: ?[*:0]const u8) []const u8 {
    return if (ptr) |p| std.mem.span(p) else "";
}

export fn kui_version() callconv(.c) [*:0]const u8 {
    return core.version;
}

export fn kui_app_create(title: ?[*:0]const u8, width: i64, height: i64) callconv(.c) ?*anyopaque {
    const w: u32 = @intCast(@max(1, width));
    const h: u32 = @intCast(@max(1, height));
    const instance = App.create(global_alloc, cSpan(title), w, h) catch return null;
    return @ptrCast(instance);
}

export fn kui_app_destroy(raw: ?*anyopaque) callconv(.c) void {
    const a = toApp(raw) orelse return;
    a.destroy();
}

export fn kui_app_set_title(raw: ?*anyopaque, title: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.setTitle(cSpan(title)) catch return 0;
    return 1;
}

export fn kui_app_set_var(raw: ?*anyopaque, name: ?[*:0]const u8, value: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.setCssVar(cSpan(name), cSpan(value)) catch return 0;
    return 1;
}

export fn kui_app_set_scale(raw: ?*anyopaque, percent: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.setUiScale(percent);
    return 1;
}

export fn kui_app_get_scale(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 100;
    return @intFromFloat(@round(a.effectiveScale() * 100.0));
}

export fn kui_app_set_frameless(raw: ?*anyopaque, enabled: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.frameless = enabled != 0;
    return 1;
}

export fn kui_window_action(raw: ?*anyopaque, action: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    switch (action) {
        1 => a.minimizeWindow(),
        2 => a.toggleMaximizeWindow(),
        3 => a.closeWindow(),
        4 => return if (a.isMaximized()) 1 else 0,
        else => return 0,
    }
    return 1;
}

export fn kui_app_pointer_x(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return a.last_pointer_x;
}

export fn kui_app_pointer_y(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return a.last_pointer_y;
}

export fn kui_app_load_font(raw: ?*anyopaque, name: ?[*:0]const u8, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.loadFont(cSpan(name), cSpan(path), false) catch return 0;
    return 1;
}

export fn kui_app_load_font_bold(raw: ?*anyopaque, name: ?[*:0]const u8, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.loadFont(cSpan(name), cSpan(path), true) catch return 0;
    return 1;
}

export fn kui_app_set_default_font(raw: ?*anyopaque, name: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return if (a.setDefaultFont(cSpan(name))) 1 else 0;
}

export fn kui_app_add_fallback_font(raw: ?*anyopaque, name: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return if (a.addFallbackFont(cSpan(name))) 1 else 0;
}

export fn kui_app_set_callback(raw: ?*anyopaque, cb_fn: ?*const anyopaque, _: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.callback = if (cb_fn) |p| @ptrCast(@alignCast(p)) else null;
    return 1;
}

export fn kui_app_mount(raw: ?*anyopaque, root_node: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (root_node <= 0) return 0;
    a.tree.root = @intCast(root_node);
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

export fn kui_app_layout(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.ensureLayout();
    return 1;
}

export fn kui_app_render_rgba(raw: ?*anyopaque, out_rgba: ?[*]u8, byte_len: usize) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const pixels = a.renderFrame() catch return 0;
    const dst = out_rgba orelse return @intCast(pixels.len);
    const count = @min(pixels.len, byte_len);
    @memcpy(dst[0..count], pixels[0..count]);
    return @intCast(count);
}

export fn kui_app_save_png(raw: ?*anyopaque, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.savePng(cSpan(path)) catch return 0;
    return 1;
}

var json_ret_buf: [65536]u8 = undefined;
export fn kui_app_dump_tree_json(raw: ?*anyopaque, _: i64) callconv(.c) [*:0]const u8 {
    const a = toApp(raw) orelse return "{}";
    const dumped = a.dumpTreeJson() catch return "{}";
    defer a.allocator.free(dumped);
    const len = @min(dumped.len, json_ret_buf.len - 1);
    @memcpy(json_ret_buf[0..len], dumped[0..len]);
    json_ret_buf[len] = 0;
    return json_ret_buf[0..len :0];
}

export fn kui_app_find_by_test_id(raw: ?*anyopaque, test_id: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return @intCast(core.inspector.findByTestId(&a.tree, cSpan(test_id)));
}

export fn kui_node_create(raw: ?*anyopaque, kind_i: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const id = a.tree.createNode(NodeKind.fromInt(kind_i)) catch return 0;
    return @intCast(id);
}

export fn kui_node_append(raw: ?*anyopaque, parent: i64, child: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (parent <= 0 or child <= 0) return 0;
    const ok = a.tree.appendChild(@intCast(parent), @intCast(child)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_remove(raw: ?*anyopaque, parent: i64, child: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (parent <= 0 or child <= 0) return 0;
    const ok = a.tree.removeChild(@intCast(parent), @intCast(child));
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_clear(raw: ?*anyopaque, parent: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (parent <= 0) return 0;
    const ok = a.tree.clearChildren(@intCast(parent));
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_destroy(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    a.tree.destroySubtree(@intCast(node_id));
    a.needs_present = true;
    return 1;
}

export fn kui_node_set_text(raw: ?*anyopaque, node_id: i64, text: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setText(@intCast(node_id), cSpan(text)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_set_placeholder(raw: ?*anyopaque, node_id: i64, text: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setPlaceholder(@intCast(node_id), cSpan(text)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_set_test_id(raw: ?*anyopaque, node_id: i64, text: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setTestId(@intCast(node_id), cSpan(text)) catch return 0;
    return if (ok) 1 else 0;
}

export fn kui_node_set_svg(raw: ?*anyopaque, node_id: i64, svg_xml: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setSvg(@intCast(node_id), cSpan(svg_xml)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

var text_ret_buf: [8192]u8 = undefined;
export fn kui_node_get_text(raw: ?*anyopaque, node_id: i64) callconv(.c) [*:0]const u8 {
    const a = toApp(raw) orelse return "";
    if (node_id <= 0) return "";
    const n = a.tree.getConst(@intCast(node_id)) orelse return "";
    const len = @min(n.text.items.len, text_ret_buf.len - 1);
    @memcpy(text_ret_buf[0..len], n.text.items[0..len]);
    text_ret_buf[len] = 0;
    return text_ret_buf[0..len :0];
}

export fn kui_node_set_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setStyleCss(@intCast(node_id), cSpan(css), .base) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_set_hover_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setStyleCss(@intCast(node_id), cSpan(css), .hover) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_set_active_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setStyleCss(@intCast(node_id), cSpan(css), .active) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_set_focus_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const ok = a.tree.setStyleCss(@intCast(node_id), cSpan(css), .focus) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

export fn kui_node_set_value(raw: ?*anyopaque, node_id: i64, val: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    if (n.value != val) {
        n.value = val;
        a.tree.dirty = true;
        a.needs_present = true;
    }
    return 1;
}

export fn kui_node_get_value(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.getConst(@intCast(node_id)) orelse return 0;
    return n.value;
}

export fn kui_node_set_range(raw: ?*anyopaque, node_id: i64, min_val: i64, max_val: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    n.min_value = min_val;
    n.max_value = @max(min_val + 1, max_val);
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

export fn kui_node_set_flags(raw: ?*anyopaque, node_id: i64, disabled: i64, password: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    n.disabled = disabled != 0;
    n.password = password != 0;
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

export fn kui_node_set_scroll(raw: ?*anyopaque, node_id: i64, scroll_y: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    n.scroll_y = @floatFromInt(@max(0, scroll_y));
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

export fn kui_node_get_scroll(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.getConst(@intCast(node_id)) orelse return 0;
    return @intFromFloat(n.scroll_y);
}

export fn kui_node_set_drag_region(raw: ?*anyopaque, node_id: i64, enabled: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    n.window_drag = enabled != 0;
    return 1;
}

export fn kui_node_on_event(raw: ?*anyopaque, node_id: i64, event_kind: i64, cb_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (node_id <= 0) return 0;
    const n = a.tree.get(@intCast(node_id)) orelse return 0;
    switch (event_kind) {
        1 => n.on_click_cb = cb_id,
        2 => n.on_hover_cb = cb_id,
        3 => n.on_change_cb = cb_id,
        4 => n.on_submit_cb = cb_id,
        5 => n.on_focus_cb = cb_id,
        6 => n.on_blur_cb = cb_id,
        8 => n.on_context_cb = cb_id,
        else => return 0,
    }
    return 1;
}

export fn kui_node_get_x(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const n = a.tree.getConst(@intCast(@max(0, node_id))) orelse return 0;
    return @intFromFloat(n.rect.x);
}
export fn kui_node_get_y(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const n = a.tree.getConst(@intCast(@max(0, node_id))) orelse return 0;
    return @intFromFloat(n.rect.y);
}
export fn kui_node_get_w(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const n = a.tree.getConst(@intCast(@max(0, node_id))) orelse return 0;
    return @intFromFloat(n.rect.w);
}
export fn kui_node_get_h(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const n = a.tree.getConst(@intCast(@max(0, node_id))) orelse return 0;
    return @intFromFloat(n.rect.h);
}

export fn kui_app_dispatch_pointer(raw: ?*anyopaque, x: i64, y: i64, action: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (action == 3) return @intCast(core.events.dispatchContextMenu(a, @intCast(x), @intCast(y)));
    const hit: NodeId = a.dispatchPointer(@intCast(x), @intCast(y), action);
    return @intCast(hit);
}

export fn kui_app_dispatch_wheel(raw: ?*anyopaque, x: i64, y: i64, delta: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.dispatchWheel(@intCast(x), @intCast(y), @intCast(delta));
    return 1;
}

export fn kui_app_dispatch_key(raw: ?*anyopaque, codepoint: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (codepoint < 0) return 0;
    a.dispatchKey(@intCast(codepoint));
    return 1;
}

export fn kui_app_dispatch_special_key(raw: ?*anyopaque, key_code: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const sk: SpecialKey = switch (key_code) {
        1 => .left,
        2 => .right,
        3 => .home,
        4 => .end,
        5 => .delete,
        6 => .tab,
        7 => .enter,
        8 => .escape,
        9 => .backspace,
        10 => .up,
        11 => .down,
        12 => .ctrl_a,
        13 => .ctrl_c,
        14 => .ctrl_v,
        15 => .ctrl_x,
        else => .none,
    };
    if (sk != .none) a.dispatchSpecialKey(sk);
    return 1;
}

export fn kui_app_open_window(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.openWindow() catch return 0;
    return 1;
}

export fn kui_app_step(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return if (a.step()) 1 else 0;
}

export fn kui_app_run(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.openWindow() catch return 0;
    while (a.step()) {}
    return 1;
}
