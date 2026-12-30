//! KiranaUI — Modular, OS-independent, Reactive Native Desktop UI Engine in pure Zig.

pub const color = @import("core/color.zig");
pub const style = @import("core/style.zig");
pub const css_parser = @import("core/css_parser.zig");
pub const tree = @import("core/tree.zig");
pub const layout = @import("core/layout.zig");
pub const events = @import("core/events.zig");
pub const app = @import("core/app.zig");

pub const surface = @import("graphics/surface.zig");
pub const font = @import("graphics/font.zig");
pub const svg = @import("graphics/svg.zig");
pub const canvas = @import("graphics/canvas.zig");
pub const media = @import("graphics/media.zig");
pub const widgets = @import("graphics/widgets.zig");
pub const renderer = @import("graphics/renderer.zig");
pub const png = @import("graphics/png.zig");

pub const platform = @import("platform/platform.zig");
pub const win32_dialogs = @import("platform/win32_dialogs.zig");
pub const inspector = @import("testing/inspector.zig");

pub const version = "0.5.0";
