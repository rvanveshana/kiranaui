//! Scene Graph Renderer with dirty-rect partial repainting, normal flow pass, and
//! dynamic z-index sorted overlay pass (for Modals, Dropdowns, Tooltips, and Toasts).

const std = @import("std");
const Color = @import("../core/color.zig").Color;
const tree_mod = @import("../core/tree.zig");
const Tree = tree_mod.Tree;
const NodeId = tree_mod.NodeId;
const surf_mod = @import("surface.zig");
const Surface = surf_mod.Surface;
const Rect = surf_mod.Rect;
const FontEngine = @import("font.zig").FontEngine;
const widgets = @import("widgets.zig");
const canvas = @import("canvas.zig");
const media = @import("media.zig");

pub fn renderTree(tree: *const Tree, fonts: *FontEngine, surf: *Surface) void {
    const s = if (surf.scale > 0.1) surf.scale else 1.0;
    const viewport = Rect{ .x = 0, .y = 0, .w = @as(f32, @floatFromInt(surf.width)) / s, .h = @as(f32, @floatFromInt(surf.height)) / s };
    renderTreeRegion(tree, fonts, surf, viewport);
}

/// Repaints only `dirty_region` (logical coordinates) intersected with the viewport.
/// Subtrees outside `dirty_region` are culled immediately in O(1), slashing 4K HiDPI CPU work.
pub fn renderTreeRegion(tree: *const Tree, fonts: *FontEngine, surf: *Surface, dirty_region: Rect) void {
    const s = if (surf.scale > 0.1) surf.scale else 1.0;
    const viewport = Rect{ .x = 0, .y = 0, .w = @as(f32, @floatFromInt(surf.width)) / s, .h = @as(f32, @floatFromInt(surf.height)) / s };
    const clip = Rect.intersect(viewport, dirty_region);
    if (clip.w <= 0 or clip.h <= 0) return;

    const bg = if (tree.getConst(tree.root)) |r|
        (if (r.computed.background.a == 255) r.computed.background else Color.rgba(11, 15, 25, 255))
    else
        Color.rgba(11, 15, 25, 255);
    surf.clearRect(bg, clip);
    if (tree.root == tree_mod.invalid_node) return;

    // Pass 1: normal z-index <= 0 scene tree clipped to dirty region
    renderNode(tree, fonts, tree.root, surf, clip, false);

    // Pass 2: dynamic z-index > 0 floating overlays (zero fixed cap)
    var overlays: std.ArrayListUnmanaged(NodeId) = .empty;
    defer overlays.deinit(tree.allocator);
    tree.collectOverlaysDyn(tree.root, &overlays, tree.allocator);
    tree.sortOverlaysByZ(overlays.items);
    for (overlays.items) |oid| {
        renderNode(tree, fonts, oid, surf, clip, true);
    }
}

fn renderNode(tree: *const Tree, fonts: *FontEngine, id: NodeId, surf: *Surface, clip: Rect, inside_overlay: bool) void {
    const node = tree.getConst(id) orelse return;
    const st = node.computed;
    if (st.display == .none or st.opacity <= 0.0) return;
    if (!inside_overlay and st.z_index > 0) return;

    const vis_bounds = node.visualBounds();
    const vis_clip = Rect.intersect(clip, vis_bounds);
    const child_clip = Rect.intersect(clip, node.rect);
    if (vis_clip.w <= 0 or vis_clip.h <= 0) return;

    switch (node.kind) {
        .checkbox => {
            widgets.renderCheckbox(node, surf, fonts, child_clip);
            return;
        },
        .radio => {
            widgets.renderRadio(node, surf, fonts, child_clip);
            return;
        },
        .toggle => {
            widgets.renderToggle(node, surf, fonts, child_clip);
            return;
        },
        .slider => {
            widgets.renderSlider(node, surf, child_clip);
            return;
        },
        .progress => {
            widgets.renderProgress(node, surf, child_clip);
            return;
        },
        .svg => {
            widgets.renderSvgNode(node, surf, child_clip);
            return;
        },
        .canvas => {
            surf.drawSoftShadow(node.rect, st.border_radius, st.shadow.offset_x, st.shadow.offset_y, st.shadow.blur, st.shadow.color, st.opacity, clip);
            surf.drawRoundedBox(node.rect, st.border_radius, st.background, st.gradient_end, st.border_width, st.border_color, st.opacity, clip);
            const inner = Rect{
                .x = node.rect.x + st.padding.left + st.border_width,
                .y = node.rect.y + st.padding.top + st.border_width,
                .w = @max(0.0, node.rect.w - st.padding.left - st.padding.right - st.border_width * 2.0),
                .h = @max(0.0, node.rect.h - st.padding.top - st.padding.bottom - st.border_width * 2.0),
            };
            canvas.renderCanvas(surf, fonts, node.svg_data.items, inner, st.accent_color, st.opacity, Rect.intersect(child_clip, inner));
            return;
        },
        .image, .video => {
            media.renderMediaNode(node, surf, child_clip);
            return;
        },
        else => {},
    }

    surf.drawSoftShadow(node.rect, st.border_radius, st.shadow.offset_x, st.shadow.offset_y, st.shadow.blur, st.shadow.color, st.opacity, clip);
    surf.drawRoundedBox(node.rect, st.border_radius, st.background, st.gradient_end, st.border_width, st.border_color, st.opacity, clip);

    if (st.border_bottom_width > 0 and st.border_bottom_color.a > 0) {
        surf.fillSolidRect(.{
            .x = node.rect.x,
            .y = node.rect.y + node.rect.h - st.border_bottom_width,
            .w = node.rect.w,
            .h = st.border_bottom_width,
        }, st.border_bottom_color.withOpacity(st.opacity), child_clip);
    }
    if (st.border_right_width > 0 and st.border_right_color.a > 0) {
        surf.fillSolidRect(.{
            .x = node.rect.x + node.rect.w - st.border_right_width,
            .y = node.rect.y,
            .w = st.border_right_width,
            .h = node.rect.h,
        }, st.border_right_color.withOpacity(st.opacity), child_clip);
    }

    const inner_rect = Rect{
        .x = node.rect.x + st.padding.left + st.border_width,
        .y = node.rect.y + st.padding.top + st.border_width,
        .w = @max(0.0, node.rect.w - st.padding.left - st.padding.right - st.border_width * 2.0 - st.border_right_width),
        .h = @max(0.0, node.rect.h - st.padding.top - st.padding.bottom - st.border_width * 2.0 - st.border_bottom_width),
    };

    if (node.kind == .input or node.kind == .textarea) {
        widgets.renderInputContent(node, surf, fonts, inner_rect, child_clip);
    } else if (node.text.items.len > 0) {
        const wrap = st.white_space == .normal;
        const ell = st.text_overflow == .ellipsis;
        fonts.drawText(surf, node.text.items, inner_rect, st.font_size, st.font_bold, st.font_family, st.color, st.text_align, wrap, ell, st.opacity, child_clip, false);
    }

    const next_clip = if (node.kind == .scroll or st.overflow == .scroll or st.overflow == .hidden)
        Rect.intersect(child_clip, inner_rect)
    else
        child_clip;

    for (node.children.items) |cid| {
        renderNode(tree, fonts, cid, surf, next_clip, inside_overlay);
    }

    if (node.kind == .scroll or st.overflow == .scroll) {
        widgets.renderScrollbar(node, surf, inner_rect, child_clip);
    }
}
