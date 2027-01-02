#ifndef KIRANAUI_H
#define KIRANAUI_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Node kinds */
#define KUI_NODE_BOX      0
#define KUI_NODE_TEXT     1
#define KUI_NODE_BUTTON   2
#define KUI_NODE_INPUT    3
#define KUI_NODE_CHECKBOX 4
#define KUI_NODE_SLIDER   5
#define KUI_NODE_PROGRESS 6
#define KUI_NODE_SCROLL   7
#define KUI_NODE_TOGGLE   8
#define KUI_NODE_TEXTAREA 9
#define KUI_NODE_RADIO    10
#define KUI_NODE_SVG      11
#define KUI_NODE_CANVAS   12
#define KUI_NODE_IMAGE    13
#define KUI_NODE_VIDEO    14

/* Event kinds */
#define KUI_EVENT_CLICK        1
#define KUI_EVENT_HOVER        2
#define KUI_EVENT_CHANGE       3
#define KUI_EVENT_SUBMIT       4
#define KUI_EVENT_FOCUS        5
#define KUI_EVENT_BLUR         6
#define KUI_EVENT_CONTEXT_MENU 8

/* Pointer actions */
#define KUI_POINTER_MOVE 0
#define KUI_POINTER_DOWN 1
#define KUI_POINTER_UP   2

/* Key modifier bitmask returned by kui_app_key_modifiers */
#define KUI_MOD_NONE  0
#define KUI_MOD_CTRL  1
#define KUI_MOD_SHIFT 2
#define KUI_MOD_ALT   4
#define KUI_MOD_SUPER 8

/* Special keys */
#define KUI_KEY_LEFT      1
#define KUI_KEY_RIGHT     2
#define KUI_KEY_HOME      3
#define KUI_KEY_END       4
#define KUI_KEY_DELETE    5
#define KUI_KEY_TAB       6
#define KUI_KEY_ENTER     7
#define KUI_KEY_ESCAPE    8
#define KUI_KEY_BACKSPACE 9
#define KUI_KEY_UP        10
#define KUI_KEY_DOWN      11
#define KUI_KEY_CTRL_A    12
#define KUI_KEY_CTRL_C    13
#define KUI_KEY_CTRL_V    14
#define KUI_KEY_CTRL_X    15
#define KUI_KEY_F1        23
#define KUI_KEY_F2        24
#define KUI_KEY_F3        25
#define KUI_KEY_F4        26
#define KUI_KEY_F5        27
#define KUI_KEY_F6        28
#define KUI_KEY_F7        29
#define KUI_KEY_F8        30
#define KUI_KEY_F9        31
#define KUI_KEY_F10       32
#define KUI_KEY_F11       33
#define KUI_KEY_F12       34

typedef void (*kui_callback_fn)(int64_t cb_id, int64_t event_kind, int64_t node_id);

const char* kui_version(void);

/* App lifecycle & fonts */
void*   kui_app_create(const char* title, int64_t width, int64_t height);
void    kui_app_destroy(void* app);
int64_t kui_app_set_title(void* app, const char* title);
int64_t kui_app_set_icon(void* app, const char* path);
int64_t kui_app_set_var(void* app, const char* name, const char* value);
int64_t kui_app_set_scale(void* app, int64_t percent);
int64_t kui_app_get_scale(void* app);
int64_t kui_app_set_frameless(void* app, int64_t enabled);
int64_t kui_window_action(void* app, int64_t action); /* 1=min 2=max_toggle 3=close 4=is_max */
int64_t kui_app_pointer_x(void* app);
int64_t kui_app_pointer_y(void* app);
int64_t kui_app_key_modifiers(void* app);
int64_t kui_app_stop_propagation(void* app);
int64_t kui_node_set_drag_region(void* app, int64_t node, int64_t enabled);
int64_t kui_node_load_image(void* app, int64_t node, const char* path);
int64_t kui_media_upload_frame(void* app, int64_t node, int64_t width, int64_t height, const uint8_t* rgba, size_t byte_len);
int64_t kui_media_prepare(void* app, int64_t node, int64_t width, int64_t height);
int64_t kui_media_upload_rgba(void* app, const uint8_t* rgba, size_t byte_len);
int64_t kui_media_set_view(void* app, int64_t node, double zoom, double pan_x_pct, double pan_y_pct);
int64_t kui_media_set_transform(void* app, int64_t node, int64_t zoom_pct, int64_t packed_pan);
int64_t kui_media_get_transform(void* app, int64_t node, int64_t which);
int64_t kui_app_live_node_count(void* app);
int64_t kui_node_text_action(void* app, int64_t node, int64_t action); /* 1=cut 2=copy 3=paste 4=select_all 5=clear */
int64_t kui_app_load_font(void* app, const char* name, const char* path);
int64_t kui_app_load_font_bold(void* app, const char* name, const char* path);
int64_t kui_app_set_default_font(void* app, const char* name);
int64_t kui_app_add_fallback_font(void* app, const char* name);
int64_t kui_app_set_callback(void* app, const void* cb_fn, int64_t user_tag);
int64_t kui_app_mount(void* app, int64_t root_node);
int64_t kui_app_layout(void* app);
int64_t kui_app_render_rgba(void* app, uint8_t* out_rgba, size_t byte_len);

/* Headless testing & AI-agent inspection */
int64_t     kui_app_save_png(void* app, const char* path);
const char* kui_app_dump_tree_json(void* app, int64_t flags);
int64_t     kui_app_find_by_test_id(void* app, const char* test_id);

/* Scene graph, SVG, & CSS styling */
int64_t kui_node_create(void* app, int64_t kind);
int64_t kui_node_append(void* app, int64_t parent, int64_t child);
int64_t kui_node_remove(void* app, int64_t parent, int64_t child);
int64_t kui_node_clear(void* app, int64_t parent);
int64_t kui_node_clear_destroy(void* app, int64_t parent);
int64_t kui_node_destroy(void* app, int64_t node);
int64_t kui_node_set_text(void* app, int64_t node, const char* text);
int64_t kui_node_set_placeholder(void* app, int64_t node, const char* text);
int64_t kui_node_set_test_id(void* app, int64_t node, const char* test_id);
int64_t kui_node_set_svg(void* app, int64_t node, const char* svg_xml);
const char* kui_node_get_text(void* app, int64_t node);
int64_t kui_node_set_style(void* app, int64_t node, const char* css);
int64_t kui_node_set_hover_style(void* app, int64_t node, const char* css);
int64_t kui_node_set_active_style(void* app, int64_t node, const char* css);
int64_t kui_node_set_focus_style(void* app, int64_t node, const char* css);
int64_t kui_node_set_value(void* app, int64_t node, int64_t value);
int64_t kui_node_get_value(void* app, int64_t node);
int64_t kui_node_set_range(void* app, int64_t node, int64_t min_val, int64_t max_val);
int64_t kui_node_set_flags(void* app, int64_t node, int64_t disabled, int64_t password);
int64_t kui_node_set_scroll(void* app, int64_t node, int64_t scroll_y);
int64_t kui_node_get_scroll(void* app, int64_t node);
int64_t kui_node_on_event(void* app, int64_t node, int64_t event_kind, int64_t cb_id);
int64_t kui_node_get_x(void* app, int64_t node);
int64_t kui_node_get_y(void* app, int64_t node);
int64_t kui_node_get_w(void* app, int64_t node);
int64_t kui_node_get_h(void* app, int64_t node);

/* Input & native blank-surface window loop */
int64_t kui_app_dispatch_pointer(void* app, int64_t x, int64_t y, int64_t action);
int64_t kui_app_dispatch_wheel(void* app, int64_t x, int64_t y, int64_t delta);
int64_t kui_app_dispatch_key(void* app, int64_t codepoint);
int64_t kui_app_dispatch_special_key(void* app, int64_t key_code);
int64_t kui_app_open_window(void* app);
int64_t kui_app_step(void* app);
int64_t kui_app_run(void* app);

/* Studio primitives: global hotkeys, close interception, idle wait, wakeup & native OS dialogs */
int64_t     kui_app_set_key_handler(void* app, int64_t cb_id);
int64_t     kui_app_on_key(void* app, int64_t cb_id, int64_t unused);
int64_t     kui_app_set_close_handler(void* app, int64_t cb_id);
int64_t     kui_app_on_close_request(void* app, int64_t cb_id, int64_t unused);
int64_t     kui_app_set_idle_ms(void* app, int64_t timeout_ms);
int64_t     kui_app_set_idle_timeout(void* app, int64_t timeout_ms, int64_t unused);
int64_t     kui_app_wakeup(void* app);
int64_t     kui_app_pick_folder(void* app, const char* title);
int64_t     kui_app_pick_file(void* app, const char* title);
const char* kui_app_get_dialog_result(void* app);
const char* kui_app_dialog_result(void* app, int64_t unused);

#ifdef __cplusplus
}
#endif

#endif /* KIRANAUI_H */
