//! Input & Event Dispatch Module: pointer hit-testing, hover/active/focus transitions,
//! slider dragging, text selection (mouse drag & Shift+keys), clipboard, and context menus.

const std = @import("std");
const tree_mod = @import("tree.zig");
const platform = @import("../platform/platform.zig");
const media = @import("../graphics/media.zig");
const widgets = @import("../graphics/widgets.zig");

pub fn prevUtf8Boundary(bytes: []const u8, pos: usize) usize {
    var i = @min(pos, bytes.len);
    if (i == 0) return 0;
    i -= 1;
    while (i > 0 and (bytes[i] & 0xC0) == 0x80) : (i -= 1) {}
    return i;
}

pub fn nextUtf8Boundary(bytes: []const u8, pos: usize) usize {
    const len = bytes.len;
    var i = @min(pos, len);
    if (i >= len) return len;
    const seq_len = std.unicode.utf8ByteSequenceLength(bytes[i]) catch 1;
    i = @min(len, i + seq_len);
    while (i < len and (bytes[i] & 0xC0) == 0x80) : (i += 1) {}
    return i;
}

pub fn clampUtf8Boundary(bytes: []const u8, pos: usize) usize {
    var i = @min(pos, bytes.len);
    while (i > 0 and i < bytes.len and (bytes[i] & 0xC0) == 0x80) : (i -= 1) {}
    return i;
}

pub fn setFocus(app: anytype, target: tree_mod.NodeId) void {
    if (app.tree.focused_node == target) return;
    const prev_id = app.tree.focused_node;
    if (app.tree.get(prev_id)) |prev| {
        prev.focused = false;
        prev.style_dirty = true;
        prev.sel_anchor = prev.cursor_pos;
        app.tree.markNodeVisualDirty(prev_id);
        app.fireEvent(prev.on_blur_cb, .blur, prev_id);
    }
    app.tree.focused_node = target;
    if (app.tree.get(target)) |curr| {
        curr.focused = true;
        curr.style_dirty = true;
        if (curr.kind == .input or curr.kind == .textarea) {
            curr.cursor_pos = curr.text.items.len;
            curr.sel_anchor = curr.cursor_pos;
        }
        app.tree.markNodeVisualDirty(target);
        app.fireEvent(curr.on_focus_cb, .focus, target);
    }
    app.tree.dirty = true;
    app.needs_present = true;
}

fn deleteSelectedRange(node: *tree_mod.Node) bool {
    if (!node.hasSelection()) return false;
    const s0 = clampUtf8Boundary(node.text.items, node.selStart());
    const s1 = clampUtf8Boundary(node.text.items, node.selEnd());
    if (s1 > s0) {
        const count = s1 - s0;
        for (0..count) |_| _ = node.text.orderedRemove(s0);
        node.cursor_pos = s0;
        node.sel_anchor = s0;
        return true;
    }
    return false;
}

fn hitTestTextIndex(app: anytype, node: *const tree_mod.Node, px: i32, py: i32) usize {
    const st = node.computed;
    const inner_x = node.rect.x + st.padding.left + st.border_width;
    const inner_y = node.rect.y + st.padding.top + st.border_width;
    const rel_x = @max(0.0, @as(f32, @floatFromInt(px)) - inner_x);
    if (node.kind == .textarea) {
        const lh = app.fonts.lineHeight(st.font_size);
        const rel_y = @max(0.0, @as(f32, @floatFromInt(py)) - inner_y);
        const target_line: usize = @intFromFloat(@floor(rel_y / @max(1.0, lh)));
        var line_idx: usize = 0;
        var pos: usize = 0;
        var lines = std.mem.splitScalar(u8, node.text.items, '\n');
        var chosen_start: usize = 0;
        var chosen_slice: []const u8 = "";
        while (lines.next()) |ln| {
            chosen_start = pos;
            chosen_slice = ln;
            if (line_idx == target_line) break;
            pos += ln.len + 1;
            line_idx += 1;
        }
        var best: usize = chosen_slice.len;
        var best_d: f32 = 999999.0;
        var i: usize = 0;
        while (true) {
            const w = app.fonts.measureLineWidth(chosen_slice[0..i], st.font_size, st.font_bold, st.font_family);
            const d = @abs(w - rel_x);
            if (d < best_d) {
                best_d = d;
                best = i;
            }
            if (i >= chosen_slice.len) break;
            i = nextUtf8Boundary(chosen_slice, i);
        }
        return @min(node.text.items.len, chosen_start + best);
    }
    var best_pos: usize = node.text.items.len;
    var best_dist: f32 = 999999.0;
    const star_w = if (node.password) app.fonts.measureLineWidth("*", st.font_size, st.font_bold, st.font_family) else 0.0;
    var i: usize = 0;
    var cp_count: usize = 0;
    while (true) {
        const w_i = if (node.password)
            star_w * @as(f32, @floatFromInt(cp_count))
        else
            app.fonts.measureLineWidth(node.text.items[0..i], st.font_size, st.font_bold, st.font_family);
        const d = @abs(w_i - rel_x);
        if (d < best_dist) {
            best_dist = d;
            best_pos = i;
        }
        if (i >= node.text.items.len) break;
        i = nextUtf8Boundary(node.text.items, i);
        cp_count += 1;
    }
    return best_pos;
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
        app.tree.markNodeVisualDirty(slider_id);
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
    if (app.tree.getConst(cur)) |c0| {
        if ((c0.kind == .input or c0.kind == .textarea) and !c0.disabled) setFocus(app, cur);
    }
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
        if (app.tree.active_node != tree_mod.invalid_node) {
            if (app.tree.get(app.tree.active_node)) |act| {
                if (act.scrolling_thumb) {
                    widgets.handleScrollbarDrag(app, act, app.tree.active_node, y);
                    return hit;
                }
                if (act.kind == .slider) {
                    if (app.window) |*win| win.setCursor(.size_we);
                    updateSliderFromX(app, app.tree.active_node, x);
                    return hit;
                }
                if (act.kind == .input or act.kind == .textarea) {
                    if (app.window) |*win| win.setCursor(.ibeam);
                    const next_pos = hitTestTextIndex(app, act, x, y);
                    if (next_pos != act.cursor_pos) {
                        act.cursor_pos = next_pos;
                        app.tree.markNodeVisualDirty(app.tree.active_node);
                        app.needs_present = true;
                    }
                    return hit;
                }
                if (act.kind == .image and act.on_change_cb != 0 and act.media_zoom > 1.01) {
                    if (app.window) |*win| win.setCursor(.hand);
                    media.handleMediaDrag(app, act, x, y, app.tree.active_node);
                    return hit;
                }
            }
        }
        if (app.window) |*win| {
            const cursor = if (app.tree.getConst(hit)) |curr|
                (if (curr.disabled) platform.CursorKind.arrow else curr.kind.cursorFor(curr.on_click_cb != 0))
            else
                platform.CursorKind.arrow;
            win.setCursor(cursor);
        }
        if (app.tree.hovered_node != hit) {
            app.tree.setHoverChain(hit);
            if (app.tree.get(hit)) |curr| {
                if (!curr.disabled) app.fireEvent(curr.on_hover_cb, .hover, hit);
            }
            app.tree.dirty = true;
            app.needs_present = true;
        } else if (app.tree.get(hit)) |curr| {
            if (!curr.disabled and curr.kind == .canvas and curr.on_hover_cb != 0) {
                app.fireEvent(curr.on_hover_cb, .hover, hit);
            }
        }
    } else if (action == 1) {
        if (widgets.tryScrollbarDown(app, raw_hit, x, y)) return app.tree.active_node;
        const old_act = app.tree.active_node;
        if (app.tree.get(old_act)) |prev| {
            prev.active = false;
            if (prev.active_css.items.len > 0) prev.style_dirty = true;
            app.tree.markNodeVisualDirty(old_act);
        }
        app.tree.active_node = hit;
        if (app.tree.get(hit)) |curr| {
            if (!curr.disabled) {
                curr.active = true;
                if (curr.active_css.items.len > 0) curr.style_dirty = true;
                app.tree.markNodeVisualDirty(hit);
                if (curr.kind.isFocusable()) setFocus(app, hit) else setFocus(app, tree_mod.invalid_node);
                if (curr.kind == .slider) {
                    updateSliderFromX(app, hit, x);
                } else if (curr.kind == .image and curr.on_change_cb != 0) {
                    media.beginMediaDrag(curr, x, y);
                } else if (curr.kind == .input or curr.kind == .textarea) {
                    const pos = hitTestTextIndex(app, curr, x, y);
                    curr.cursor_pos = pos;
                    curr.sel_anchor = pos;
                }
            }
        } else {
            setFocus(app, tree_mod.invalid_node);
        }
        app.tree.dirty = true;
        app.needs_present = true;
    } else if (action == 2) {
        const pressed = app.tree.active_node;
        if (app.tree.get(pressed)) |prev| {
            prev.active = false;
            prev.scrolling_thumb = false;
            if (prev.active_css.items.len > 0) prev.style_dirty = true;
            app.tree.markNodeVisualDirty(pressed);
        }
        app.tree.active_node = tree_mod.invalid_node;
        if (pressed != tree_mod.invalid_node and pressed == hit) {
            if (app.tree.get(hit)) |curr| {
                if (!curr.disabled) {
                    if (curr.kind == .checkbox or curr.kind == .toggle) {
                        curr.value = if (curr.value == 0) 1 else 0;
                        app.tree.markNodeVisualDirty(hit);
                        app.fireEvent(curr.on_change_cb, .change, hit);
                    } else if (curr.kind == .radio) {
                        curr.value = 1;
                        app.tree.markNodeVisualDirty(hit);
                        app.fireEvent(curr.on_change_cb, .change, hit);
                    }
                    // Dispatch click with ancestor bubbling (honoring stop_propagation)
                    app.stop_propagation = false;
                    var cur_id = hit;
                    var depth: usize = 0;
                    while (cur_id != tree_mod.invalid_node and depth < 32 and !app.stop_propagation) : (depth += 1) {
                        const n = app.tree.getConst(cur_id) orelse break;
                        const next_parent = n.parent;
                        if (!n.disabled and n.on_click_cb != 0) {
                            app.fireEvent(n.on_click_cb, .click, cur_id);
                            break; // default stop at first handled clickable unless caller re-dispatches
                        }
                        cur_id = next_parent;
                    }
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
    if (media.tryMediaWheel(app, hit, delta)) return;
    const scroller_id = app.tree.findScrollableAncestor(hit);
    const node = app.tree.get(scroller_id) orelse return;
    const inner_h = @max(0.0, node.rect.h - node.computed.padding.top - node.computed.padding.bottom - node.computed.border_width * 2.0);
    const max_scroll = @max(0.0, node.content_h - inner_h);
    const next_scroll = std.math.clamp(node.scroll_y - @as(f32, @floatFromInt(delta)) * 0.35, 0.0, max_scroll);
    if (next_scroll != node.scroll_y) {
        node.scroll_y = next_scroll;
        markChanged(app, node, scroller_id);
    }
}

/// Action codes: 1=cut, 2=copy, 3=paste, 4=select_all, 5=clear
pub fn performTextAction(app: anytype, node_id: tree_mod.NodeId, action: i64) bool {
    const node = app.tree.get(node_id) orelse return false;
    if ((node.kind != .input and node.kind != .textarea) or node.disabled) return false;
    setFocus(app, node_id);
    switch (action) {
        1 => { // cut
            const slice = if (node.hasSelection()) node.text.items[node.selStart()..node.selEnd()] else node.text.items;
            app.setClipboardText(slice);
            if (!deleteSelectedRange(node)) {
                node.text.clearRetainingCapacity();
                node.cursor_pos = 0;
                node.sel_anchor = 0;
            }
            markChanged(app, node, node_id);
        },
        2 => { // copy
            const slice = if (node.hasSelection()) node.text.items[node.selStart()..node.selEnd()] else node.text.items;
            app.setClipboardText(slice);
        },
        3 => { // paste
            var clip_buf: [2048]u8 = undefined;
            var clen = app.getClipboardText(&clip_buf);
            if (clen > 0) {
                // Trim any trailing incomplete UTF-8 sequence if truncated at buffer boundary
                while (clen > 0 and !std.unicode.utf8ValidateSlice(clip_buf[0..clen])) : (clen -= 1) {}
                if (clen == 0) return true;
                _ = deleteSelectedRange(node);
                const pos = clampUtf8Boundary(node.text.items, node.cursor_pos);
                node.text.insertSlice(app.allocator, pos, clip_buf[0..clen]) catch return false;
                node.cursor_pos = pos + clen;
                node.sel_anchor = node.cursor_pos;
                app.tree.dirty = true;
                app.needs_present = true;
                app.fireEvent(node.on_change_cb, .change, node_id);
            }
        },
        4 => { // select_all
            node.sel_anchor = 0;
            node.cursor_pos = node.text.items.len;
            app.tree.markNodeVisualDirty(node_id);
            app.needs_present = true;
        },
        5 => { // clear
            node.text.clearRetainingCapacity();
            node.cursor_pos = 0;
            node.sel_anchor = 0;
            app.tree.markNodeVisualDirty(node_id);
            app.tree.dirty = true;
            app.needs_present = true;
            app.fireEvent(node.on_change_cb, .change, node_id);
        },
        else => return false,
    }
    return true;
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
                if (node.hasSelection()) {
                    node.cursor_pos = clampUtf8Boundary(node.text.items, node.selStart());
                } else if (node.cursor_pos > 0) {
                    node.cursor_pos = prevUtf8Boundary(node.text.items, node.cursor_pos);
                }
                node.sel_anchor = node.cursor_pos;
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .right => {
                if (node.hasSelection()) {
                    node.cursor_pos = clampUtf8Boundary(node.text.items, node.selEnd());
                } else if (node.cursor_pos < node.text.items.len) {
                    node.cursor_pos = nextUtf8Boundary(node.text.items, node.cursor_pos);
                }
                node.sel_anchor = node.cursor_pos;
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .shift_left => {
                if (node.cursor_pos > 0) node.cursor_pos = prevUtf8Boundary(node.text.items, node.cursor_pos);
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .shift_right => {
                if (node.cursor_pos < node.text.items.len) node.cursor_pos = nextUtf8Boundary(node.text.items, node.cursor_pos);
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .home => {
                node.cursor_pos = 0;
                node.sel_anchor = 0;
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .end => {
                node.cursor_pos = node.text.items.len;
                node.sel_anchor = node.cursor_pos;
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .shift_home => {
                node.cursor_pos = 0;
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .shift_end => {
                node.cursor_pos = node.text.items.len;
                app.tree.markNodeVisualDirty(fid);
                app.needs_present = true;
            },
            .delete => {
                if (deleteSelectedRange(node)) {
                    markChanged(app, node, fid);
                } else if (node.cursor_pos < node.text.items.len) {
                    const start = clampUtf8Boundary(node.text.items, node.cursor_pos);
                    const end = nextUtf8Boundary(node.text.items, start);
                    for (0..(end - start)) |_| _ = node.text.orderedRemove(start);
                    node.cursor_pos = start;
                    node.sel_anchor = start;
                    markChanged(app, node, fid);
                }
            },
            .backspace => dispatchKey(app, 8),
            .enter => {
                if (node.kind == .textarea) {
                    _ = deleteSelectedRange(node);
                    const pos = clampUtf8Boundary(node.text.items, node.cursor_pos);
                    node.text.insert(app.allocator, pos, '\n') catch return;
                    node.cursor_pos = pos + 1;
                    node.sel_anchor = node.cursor_pos;
                    markChanged(app, node, fid);
                } else app.fireEvent(node.on_submit_cb, .submit, fid);
            },
            .ctrl_a => _ = performTextAction(app, fid, 4),
            .ctrl_c => _ = performTextAction(app, fid, 2),
            .ctrl_x => _ = performTextAction(app, fid, 1),
            .ctrl_v => _ = performTextAction(app, fid, 3),
            else => {},
        }
    } else if (key == .enter) {
        if (node.kind == .checkbox or node.kind == .toggle) {
            node.value = if (node.value == 0) 1 else 0;
            markChanged(app, node, fid);
        } else if (node.kind == .button) app.fireEvent(node.on_click_cb, .click, fid);
    } else if (node.kind == .slider and (key == .left or key == .right)) {
        const nv = std.math.clamp(node.value + (if (key == .right) @as(i64, 1) else -1), node.min_value, node.max_value);
        if (nv != node.value) {
            node.value = nv;
            markChanged(app, node, fid);
        }
    }
}

fn markChanged(app: anytype, node: *const tree_mod.Node, id: tree_mod.NodeId) void {
    app.tree.markNodeVisualDirty(id);
    app.tree.dirty = true;
    app.needs_present = true;
    app.fireEvent(node.on_change_cb, .change, id);
}

pub fn dispatchKey(app: anytype, codepoint: u32) void {
    if (codepoint == 13) return dispatchSpecialKey(app, .enter);
    if (codepoint == 9) return dispatchSpecialKey(app, .tab);
    if (codepoint == 27) return dispatchSpecialKey(app, .escape);
    const fid = app.tree.focused_node;
    const node = app.tree.get(fid) orelse return;
    if ((node.kind != .input and node.kind != .textarea) or node.disabled) return;
    node.cursor_pos = clampUtf8Boundary(node.text.items, node.cursor_pos);
    if (codepoint == 8) {
        if (deleteSelectedRange(node)) {} else if (node.cursor_pos > 0) {
            const prev = prevUtf8Boundary(node.text.items, node.cursor_pos);
            for (0..(node.cursor_pos - prev)) |_| _ = node.text.orderedRemove(prev);
            node.cursor_pos = prev;
            node.sel_anchor = prev;
        } else return;
    } else if (codepoint >= 32 and codepoint <= 0x10FFFF) {
        _ = deleteSelectedRange(node);
        var utf8_buf: [4]u8 = undefined;
        const nbytes = std.unicode.utf8Encode(@intCast(codepoint), &utf8_buf) catch return;
        node.text.insertSlice(app.allocator, node.cursor_pos, utf8_buf[0..nbytes]) catch return;
        node.cursor_pos += nbytes;
        node.sel_anchor = node.cursor_pos;
    } else return;
    markChanged(app, node, fid);
}
