//! Input & Event Dispatch Module: pointer hit-testing, hover/active/focus transitions,
//! slider dragging, wheel scrolling, keyboard navigation, text editing, and clipboard shortcuts.

const std = @import("std");
const tree_mod = @import("tree.zig");
const platform = @import("../platform/platform.zig");

pub fn setFocus(app: anytype, target: tree_mod.NodeId) void {
    if (app.tree.focused_node == target) return;
    const prev_id = app.tree.focused_node;
    if (app.tree.get(prev_id)) |prev| {
        prev.focused = false;
        app.fireEvent(prev.on_blur_cb, .blur, prev_id);
    }
    app.tree.focused_node = target;
    if (app.tree.get(target)) |curr| {
        curr.focused = true;
        if (curr.kind == .input or curr.kind == .textarea) curr.cursor_pos = curr.text.items.len;
        app.fireEvent(curr.on_focus_cb, .focus, target);
    }
    app.tree.dirty = true;
    app.needs_present = true;
}

fn updateSliderFromX(app: anytype, slider_id: tree_mod.NodeId, px: i32) void {
    const node = app.tree.get(slider_id) orelse return;
    if (node.kind != .slider or node.disabled) return;
    const thumb_r: f32 = 8.5;
    const track_x = node.rect.x + thumb_r;
    const track_w = @max(1.0, node.rect.w - thumb_r * 2.0);
    const ratio = std.math.clamp((@as(f32, @floatFromInt(px)) - track_x) / track_w, 0.0, 1.0);
    const span: f32 = @floatFromInt(@max(@as(i64, 1), node.max_value - node.min_value));
    const new_val: i64 = node.min_value + @as(i64, @intFromFloat(@round(ratio * span)));
    if (new_val != node.value) {
        node.value = new_val;
        app.tree.dirty = true;
        app.needs_present = true;
        app.fireEvent(node.on_change_cb, .change, slider_id);
    }
}

fn findInteractiveTarget(app: anytype, hit: tree_mod.NodeId) tree_mod.NodeId {
    var cur = hit;
    var depth: usize = 0;
    while (cur != tree_mod.invalid_node and depth < 32) : (depth += 1) {
        const n = app.tree.getConst(cur) orelse break;
        if (n.isInteractive()) return cur;
        cur = n.parent;
    }
    return hit;
}

pub fn dispatchContextMenu(app: anytype, x: i32, y: i32) tree_mod.NodeId {
    if (app.tree.dirty) app.ensureLayout();
    app.last_pointer_x = x;
    app.last_pointer_y = y;
    var cur = app.tree.hitTest(@floatFromInt(x), @floatFromInt(y));
    var depth: usize = 0;
    while (cur != tree_mod.invalid_node and depth < 32) : (depth += 1) {
        const n = app.tree.getConst(cur) orelse break;
        if (n.on_context_cb != 0 and !n.disabled) {
            app.fireEvent(n.on_context_cb, .context_menu, cur);
            return cur;
        }
        cur = n.parent;
    }
    return tree_mod.invalid_node;
}

pub fn dispatchPointer(app: anytype, x: i32, y: i32, action: i64) tree_mod.NodeId {
    if (app.tree.dirty) app.ensureLayout();
    app.last_pointer_x = x;
    app.last_pointer_y = y;
    const raw_hit = app.tree.hitTest(@floatFromInt(x), @floatFromInt(y));
    const hit = findInteractiveTarget(app, raw_hit);

    if (action == 0) {
        if (app.window) |*win| {
            const cursor = if (app.tree.getConst(hit)) |curr|
                (if (curr.disabled) platform.CursorKind.arrow else curr.kind.cursorFor(curr.on_click_cb != 0))
            else
                platform.CursorKind.arrow;
            win.setCursor(cursor);
        }
        if (app.tree.active_node != tree_mod.invalid_node) {
            if (app.tree.get(app.tree.active_node)) |act| {
                if (act.kind == .slider) updateSliderFromX(app, app.tree.active_node, x);
            }
        }
        if (app.tree.hovered_node != hit) {
            if (app.tree.get(app.tree.hovered_node)) |prev| prev.hovered = false;
            app.tree.hovered_node = hit;
            if (app.tree.get(hit)) |curr| {
                if (!curr.disabled) {
                    curr.hovered = true;
                    app.fireEvent(curr.on_hover_cb, .hover, hit);
                }
            }
            app.tree.dirty = true;
            app.needs_present = true;
        } else if (app.tree.get(hit)) |curr| {
            // Continuous pointer tracking for interactive canvas charts (crosshairs & tooltips).
            if (!curr.disabled and curr.kind == .canvas and curr.on_hover_cb != 0) {
                app.fireEvent(curr.on_hover_cb, .hover, hit);
            }
        }
    } else if (action == 1) {
        if (app.tree.get(app.tree.active_node)) |prev| prev.active = false;
        app.tree.active_node = hit;
        if (app.tree.get(hit)) |curr| {
            if (!curr.disabled) {
                curr.active = true;
                if (curr.kind.isFocusable()) setFocus(app, hit) else setFocus(app, tree_mod.invalid_node);
                if (curr.kind == .slider) {
                    updateSliderFromX(app, hit, x);
                } else if (curr.kind == .input) {
                    const inner_x = curr.rect.x + curr.computed.padding.left + curr.computed.border_width;
                    const rel = @max(0.0, @as(f32, @floatFromInt(x)) - inner_x);
                    var best_pos: usize = curr.text.items.len;
                    var best_dist: f32 = 999999.0;
                    for (0..curr.text.items.len + 1) |i| {
                        const w_i = app.fonts.measureLineWidth(curr.text.items[0..i], curr.computed.font_size, curr.computed.font_bold, curr.computed.font_family);
                        const d = @abs(w_i - rel);
                        if (d < best_dist) {
                            best_dist = d;
                            best_pos = i;
                        }
                    }
                    curr.cursor_pos = best_pos;
                }
            }
        } else {
            setFocus(app, tree_mod.invalid_node);
        }
        app.tree.dirty = true;
        app.needs_present = true;
    } else if (action == 2) {
        const pressed = app.tree.active_node;
        if (app.tree.get(pressed)) |prev| prev.active = false;
        app.tree.active_node = tree_mod.invalid_node;
        if (pressed != tree_mod.invalid_node and pressed == hit) {
            if (app.tree.get(hit)) |curr| {
                if (!curr.disabled) {
                    if (curr.kind == .checkbox or curr.kind == .toggle) {
                        curr.value = if (curr.value == 0) 1 else 0;
                        app.fireEvent(curr.on_change_cb, .change, hit);
                    } else if (curr.kind == .radio) {
                        curr.value = 1;
                        app.fireEvent(curr.on_change_cb, .change, hit);
                    }
                    app.fireEvent(curr.on_click_cb, .click, hit);
                }
            }
        }
        app.tree.dirty = true;
        app.needs_present = true;
    }
    return hit;
}

pub fn dispatchWheel(app: anytype, x: i32, y: i32, delta: i32) void {
    if (app.tree.dirty) app.ensureLayout();
    const hit = app.tree.hitTest(@floatFromInt(x), @floatFromInt(y));
    const scroller_id = app.tree.findScrollableAncestor(hit);
    const node = app.tree.get(scroller_id) orelse return;
    const inner_h = @max(0.0, node.rect.h - node.computed.padding.top - node.computed.padding.bottom - node.computed.border_width * 2.0);
    const max_scroll = @max(0.0, node.content_h - inner_h);
    const next_scroll = std.math.clamp(node.scroll_y - @as(f32, @floatFromInt(delta)) * 0.35, 0.0, max_scroll);
    if (next_scroll != node.scroll_y) {
        node.scroll_y = next_scroll;
        app.tree.dirty = true;
        app.needs_present = true;
    }
}

pub fn dispatchSpecialKey(app: anytype, key: platform.SpecialKey) void {
    if (key == .tab) {
        var focusables: std.ArrayListUnmanaged(tree_mod.NodeId) = .empty;
        defer focusables.deinit(app.allocator);
        app.tree.collectFocusable(&focusables, app.allocator);
        if (focusables.items.len == 0) return;
        var next_idx: usize = 0;
        for (focusables.items, 0..) |id, i| {
            if (id == app.tree.focused_node) {
                next_idx = (i + 1) % focusables.items.len;
                break;
            }
        }
        setFocus(app, focusables.items[next_idx]);
        return;
    }
    if (key == .escape) {
        setFocus(app, tree_mod.invalid_node);
        return;
    }
    const fid = app.tree.focused_node;
    const node = app.tree.get(fid) orelse return;
    if (node.disabled) return;

    if (node.kind == .input or node.kind == .textarea) {
        switch (key) {
            .left => {
                if (node.cursor_pos > 0) node.cursor_pos -= 1;
                app.needs_present = true;
            },
            .right => {
                if (node.cursor_pos < node.text.items.len) node.cursor_pos += 1;
                app.needs_present = true;
            },
            .home => {
                node.cursor_pos = 0;
                app.needs_present = true;
            },
            .end => {
                node.cursor_pos = node.text.items.len;
                app.needs_present = true;
            },
            .delete => {
                if (node.cursor_pos < node.text.items.len) {
                    _ = node.text.orderedRemove(node.cursor_pos);
                    app.tree.dirty = true;
                    app.needs_present = true;
                    app.fireEvent(node.on_change_cb, .change, fid);
                }
            },
            .backspace => dispatchKey(app, 8),
            .enter => {
                if (node.kind == .textarea) {
                    node.text.insert(app.allocator, @min(node.cursor_pos, node.text.items.len), '\n') catch return;
                    node.cursor_pos += 1;
                    app.tree.dirty = true;
                    app.needs_present = true;
                    app.fireEvent(node.on_change_cb, .change, fid);
                } else {
                    app.fireEvent(node.on_submit_cb, .submit, fid);
                }
            },
            .ctrl_c => if (app.window) |*win| win.setClipboard(node.text.items),
            .ctrl_x => {
                if (app.window) |*win| win.setClipboard(node.text.items);
                node.text.clearRetainingCapacity();
                node.cursor_pos = 0;
                app.tree.dirty = true;
                app.needs_present = true;
                app.fireEvent(node.on_change_cb, .change, fid);
            },
            .ctrl_v => if (app.window) |*win| {
                var clip_buf: [2048]u8 = undefined;
                const clen = win.getClipboard(&clip_buf);
                if (clen > 0) {
                    node.text.insertSlice(app.allocator, @min(node.cursor_pos, node.text.items.len), clip_buf[0..clen]) catch return;
                    node.cursor_pos += clen;
                    app.tree.dirty = true;
                    app.needs_present = true;
                    app.fireEvent(node.on_change_cb, .change, fid);
                }
            },
            else => {},
        }
    } else if (key == .enter) {
        if (node.kind == .checkbox or node.kind == .toggle) {
            node.value = if (node.value == 0) 1 else 0;
            app.tree.dirty = true;
            app.needs_present = true;
            app.fireEvent(node.on_change_cb, .change, fid);
        } else if (node.kind == .button) {
            app.fireEvent(node.on_click_cb, .click, fid);
        }
    } else if (node.kind == .slider and (key == .left or key == .right)) {
        const nv = std.math.clamp(node.value + (if (key == .right) @as(i64, 1) else -1), node.min_value, node.max_value);
        if (nv != node.value) {
            node.value = nv;
            app.tree.dirty = true;
            app.needs_present = true;
            app.fireEvent(node.on_change_cb, .change, fid);
        }
    }
}

pub fn dispatchKey(app: anytype, codepoint: u32) void {
    if (codepoint == 13) return dispatchSpecialKey(app, .enter);
    if (codepoint == 9) return dispatchSpecialKey(app, .tab);
    if (codepoint == 27) return dispatchSpecialKey(app, .escape);
    const fid = app.tree.focused_node;
    const node = app.tree.get(fid) orelse return;
    if ((node.kind != .input and node.kind != .textarea) or node.disabled) return;
    node.cursor_pos = @min(node.cursor_pos, node.text.items.len);
    if (codepoint == 8) {
        if (node.cursor_pos > 0) {
            _ = node.text.orderedRemove(node.cursor_pos - 1);
            node.cursor_pos -= 1;
        } else return;
    } else if (codepoint >= 32 and codepoint <= 0x10FFFF) {
        var utf8_buf: [4]u8 = undefined;
        const nbytes = std.unicode.utf8Encode(@intCast(codepoint), &utf8_buf) catch return;
        node.text.insertSlice(app.allocator, node.cursor_pos, utf8_buf[0..nbytes]) catch return;
        node.cursor_pos += nbytes;
    } else return;
    app.tree.dirty = true;
    app.needs_present = true;
    app.fireEvent(node.on_change_cb, .change, fid);
}
