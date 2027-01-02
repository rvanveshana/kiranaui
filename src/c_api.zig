//! Flat C99 ABI export layer (`libkiranaui`) for KiranaLang, Python, C, Rust, Go, and WASM.

const std = @import("std");
const builtin = @import("builtin");
const core = @import("kiranaui_core");
const App = core.app.App;
const NodeId = core.tree.NodeId;
const NodeKind = core.tree.NodeKind;
const SpecialKey = core.platform.SpecialKey;

const global_alloc = if (builtin.os.tag == .freestanding) std.heap.wasm_allocator else std.heap.smp_allocator;
pub const media_api = @import("c_api_media.zig");
pub const studio_api = @import("c_api_studio.zig");
comptime {
    _ = media_api;
    _ = studio_api;
}

fn toApp(raw: ?*anyopaque) ?*App {
    const p = raw orelse return null;
    return @ptrCast(@alignCast(p));
}

fn cSpan(ptr: ?[*:0]const u8) []const u8 {
    return if (ptr) |p| std.mem.span(p) else "";
}

fn toNodeId(raw: i64) ?NodeId {
    if (raw <= 0) return null;
    return @intCast(raw);
}

fn clampI32(v: i64) i32 {
    return @intCast(std.math.clamp(v, std.math.minInt(i32), std.math.maxInt(i32)));
}

pub export fn kui_version() callconv(.c) [*:0]const u8 {
    return core.version;
}

pub export fn kui_app_create(title: ?[*:0]const u8, width: i64, height: i64) callconv(.c) ?*anyopaque {
    const w: u32 = @intCast(std.math.clamp(width, 1, 16384));
    const h: u32 = @intCast(std.math.clamp(height, 1, 16384));
    const instance = App.create(global_alloc, cSpan(title), w, h) catch return null;
    return @ptrCast(instance);
}

pub export fn kui_app_destroy(raw: ?*anyopaque) callconv(.c) void {
    const a = toApp(raw) orelse return;
    a.destroy();
}

pub export fn kui_app_set_title(raw: ?*anyopaque, title: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.setTitle(cSpan(title)) catch return 0;
    return 1;
}

pub export fn kui_app_set_var(raw: ?*anyopaque, name: ?[*:0]const u8, value: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.setCssVar(cSpan(name), cSpan(value)) catch return 0;
    return 1;
}

pub export fn kui_app_set_scale(raw: ?*anyopaque, percent: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.setUiScale(percent);
    return 1;
}

pub export fn kui_app_get_scale(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 100;
    return @intFromFloat(@round(a.effectiveScale() * 100.0));
}

pub export fn kui_app_set_frameless(raw: ?*anyopaque, enabled: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.frameless = enabled != 0;
    return 1;
}

pub export fn kui_window_action(raw: ?*anyopaque, action: i64) callconv(.c) i64 {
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

pub export fn kui_app_pointer_x(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return a.last_pointer_x;
}

pub export fn kui_app_pointer_y(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return a.last_pointer_y;
}

pub export fn kui_app_key_modifiers(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return a.key_modifiers;
}

pub export fn kui_app_stop_propagation(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.stop_propagation = true;
    return 1;
}

pub export fn kui_app_load_font(raw: ?*anyopaque, name: ?[*:0]const u8, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.loadFont(cSpan(name), cSpan(path), false) catch return 0;
    return 1;
}

pub export fn kui_app_load_font_bold(raw: ?*anyopaque, name: ?[*:0]const u8, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.loadFont(cSpan(name), cSpan(path), true) catch return 0;
    return 1;
}

pub export fn kui_app_set_default_font(raw: ?*anyopaque, name: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return if (a.setDefaultFont(cSpan(name))) 1 else 0;
}

pub export fn kui_app_add_fallback_font(raw: ?*anyopaque, name: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return if (a.addFallbackFont(cSpan(name))) 1 else 0;
}

pub export fn kui_app_set_callback(raw: ?*anyopaque, cb_fn: ?*const anyopaque, _: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.callback = if (cb_fn) |p| @ptrCast(@alignCast(p)) else null;
    return 1;
}

pub export fn kui_app_mount(raw: ?*anyopaque, root_node: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const rid = toNodeId(root_node) orelse return 0;
    a.tree.root = rid;
    a.tree.invalidateFullRepaint();
    a.needs_present = true;
    return 1;
}

pub export fn kui_app_layout(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.ensureLayout();
    return 1;
}

pub export fn kui_app_render_rgba(raw: ?*anyopaque, out_rgba: ?[*]u8, byte_len: usize) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const pixels = a.renderFrame() catch return 0;
    const dst = out_rgba orelse return @intCast(pixels.len);
    const count = @min(pixels.len, byte_len);
    @memcpy(dst[0..count], pixels[0..count]);
    return @intCast(count);
}

pub export fn kui_app_save_png(raw: ?*anyopaque, path: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.savePng(cSpan(path)) catch return 0;
    return 1;
}

pub export fn kui_app_dump_tree_json(raw: ?*anyopaque, _: i64) callconv(.c) [*:0]const u8 {
    const a = toApp(raw) orelse return "{}";
    const dumped = a.dumpTreeJson() catch return "{}";
    defer a.allocator.free(dumped);
    a.json_buf.clearRetainingCapacity();
    a.json_buf.ensureTotalCapacity(a.allocator, dumped.len + 1) catch return "{}";
    a.json_buf.appendSliceAssumeCapacity(dumped);
    a.json_buf.appendAssumeCapacity(0);
    return @ptrCast(a.json_buf.items.ptr);
}

pub export fn kui_app_find_by_test_id(raw: ?*anyopaque, test_id: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return @intCast(core.inspector.findByTestId(&a.tree, cSpan(test_id)));
}

pub export fn kui_node_create(raw: ?*anyopaque, kind_i: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const id = a.tree.createNode(NodeKind.fromInt(kind_i)) catch return 0;
    return @intCast(id);
}

pub export fn kui_node_append(raw: ?*anyopaque, parent: i64, child: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const pid = toNodeId(parent) orelse return 0;
    const cid = toNodeId(child) orelse return 0;
    const ok = a.tree.appendChild(pid, cid) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_remove(raw: ?*anyopaque, parent: i64, child: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const pid = toNodeId(parent) orelse return 0;
    const cid = toNodeId(child) orelse return 0;
    const ok = a.tree.removeChild(pid, cid);
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_clear(raw: ?*anyopaque, parent: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const pid = toNodeId(parent) orelse return 0;
    const ok = a.tree.clearChildren(pid);
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_clear_destroy(raw: ?*anyopaque, parent: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const pid = toNodeId(parent) orelse return 0;
    const ok = a.tree.clearAndDestroyChildren(pid);
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_destroy(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    a.tree.destroySubtree(nid);
    a.needs_present = true;
    return 1;
}

pub export fn kui_node_set_text(raw: ?*anyopaque, node_id: i64, text: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setText(nid, cSpan(text)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_placeholder(raw: ?*anyopaque, node_id: i64, text: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setPlaceholder(nid, cSpan(text)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_test_id(raw: ?*anyopaque, node_id: i64, text: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setTestId(nid, cSpan(text)) catch return 0;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_svg(raw: ?*anyopaque, node_id: i64, svg_xml: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setSvg(nid, cSpan(svg_xml)) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_get_text(raw: ?*anyopaque, node_id: i64) callconv(.c) [*:0]const u8 {
    const a = toApp(raw) orelse return "";
    const nid = toNodeId(node_id) orelse return "";
    const n = a.tree.getConst(nid) orelse return "";
    a.text_buf.clearRetainingCapacity();
    a.text_buf.ensureTotalCapacity(a.allocator, n.text.items.len + 1) catch return "";
    a.text_buf.appendSliceAssumeCapacity(n.text.items);
    a.text_buf.appendAssumeCapacity(0);
    return @ptrCast(a.text_buf.items.ptr);
}

pub export fn kui_node_set_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setStyleCss(nid, cSpan(css), .base) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_hover_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setStyleCss(nid, cSpan(css), .hover) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_active_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setStyleCss(nid, cSpan(css), .active) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_focus_style(raw: ?*anyopaque, node_id: i64, css: ?[*:0]const u8) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const ok = a.tree.setStyleCss(nid, cSpan(css), .focus) catch return 0;
    if (ok) a.needs_present = true;
    return if (ok) 1 else 0;
}

pub export fn kui_node_set_value(raw: ?*anyopaque, node_id: i64, val: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    if (n.value != val) {
        n.value = val;
        a.tree.markNodeVisualDirty(nid);
        a.tree.dirty = true;
        a.needs_present = true;
    }
    return 1;
}

pub export fn kui_node_get_value(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return n.value;
}

pub export fn kui_node_set_range(raw: ?*anyopaque, node_id: i64, min_val: i64, max_val: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    n.min_value = min_val;
    n.max_value = @max(min_val + 1, max_val);
    a.tree.markNodeVisualDirty(nid);
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

pub export fn kui_node_set_flags(raw: ?*anyopaque, node_id: i64, disabled: i64, password: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    n.disabled = disabled != 0;
    n.password = password != 0;
    n.style_dirty = true;
    a.tree.markNodeVisualDirty(nid);
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

pub export fn kui_node_set_scroll(raw: ?*anyopaque, node_id: i64, scroll_y: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    n.scroll_y = @floatFromInt(@max(0, scroll_y));
    a.tree.markNodeVisualDirty(nid);
    a.tree.dirty = true;
    a.needs_present = true;
    return 1;
}

pub export fn kui_node_get_scroll(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return @intFromFloat(n.scroll_y);
}

pub export fn kui_node_set_drag_region(raw: ?*anyopaque, node_id: i64, enabled: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
    n.window_drag = enabled != 0;
    return 1;
}

pub export fn kui_node_on_event(raw: ?*anyopaque, node_id: i64, event_kind: i64, cb_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.get(nid) orelse return 0;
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

pub export fn kui_node_get_x(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return @intFromFloat(n.rect.x);
}
pub export fn kui_node_get_y(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return @intFromFloat(n.rect.y);
}
pub export fn kui_node_get_w(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return @intFromFloat(n.rect.w);
}
pub export fn kui_node_get_h(raw: ?*anyopaque, node_id: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const nid = toNodeId(node_id) orelse return 0;
    const n = a.tree.getConst(nid) orelse return 0;
    return @intFromFloat(n.rect.h);
}

pub export fn kui_app_dispatch_pointer(raw: ?*anyopaque, x: i64, y: i64, action: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    const ix = clampI32(x);
    const iy = clampI32(y);
    if (action == 3) return @intCast(core.events.dispatchContextMenu(a, ix, iy));
    const hit: NodeId = a.dispatchPointer(ix, iy, action);
    return @intCast(hit);
}

pub export fn kui_app_dispatch_wheel(raw: ?*anyopaque, x: i64, y: i64, delta: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.dispatchWheel(clampI32(x), clampI32(y), clampI32(delta));
    return 1;
}

pub export fn kui_app_dispatch_key(raw: ?*anyopaque, codepoint: i64) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    if (codepoint < 0 or codepoint > 0x10FFFF) return 0;
    a.dispatchKey(@intCast(codepoint));
    return 1;
}

pub export fn kui_app_dispatch_special_key(raw: ?*anyopaque, key_code: i64) callconv(.c) i64 {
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
        23 => .f1,
        24 => .f2,
        25 => .f3,
        26 => .f4,
        27 => .f5,
        28 => .f6,
        29 => .f7,
        30 => .f8,
        31 => .f9,
        32 => .f10,
        33 => .f11,
        34 => .f12,
        else => .none,
    };
    if (sk != .none) a.dispatchSpecialKey(sk);
    return 1;
}

pub export fn kui_app_open_window(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.openWindow() catch return 0;
    return 1;
}

pub export fn kui_app_step(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    return if (a.step()) 1 else 0;
}

pub export fn kui_app_run(raw: ?*anyopaque) callconv(.c) i64 {
    const a = toApp(raw) orelse return 0;
    a.openWindow() catch return 0;
    while (a.step()) {}
    return 1;
}
