#ifndef KIRANAUI_H
#define KIRANAUI_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Node kinds */
#define KUI_NODE_BOX    0
#define KUI_NODE_TEXT   1
#define KUI_NODE_BUTTON 2
#define KUI_NODE_INPUT  3

/* Event kinds */
#define KUI_EVENT_CLICK  1
#define KUI_EVENT_HOVER  2
#define KUI_EVENT_CHANGE 3

/* Pointer actions */
#define KUI_POINTER_MOVE 0
#define KUI_POINTER_DOWN 1
#define KUI_POINTER_UP   2

typedef void (*kui_callback_fn)(int64_t cb_id, int64_t event_kind, int64_t node_id);

const char* kui_version(void);

/* App lifecycle */
void*   kui_app_create(const char* title, int64_t width, int64_t height);
void    kui_app_destroy(void* app);
int64_t kui_app_set_var(void* app, const char* name, const char* value);
int64_t kui_app_set_callback(void* app, const void* cb_fn, int64_t user_tag);
int64_t kui_app_mount(void* app, int64_t root_node);
int64_t kui_app_layout(void* app);
int64_t kui_app_render_rgba(void* app, uint8_t* out_rgba, size_t byte_len);

/* Scene graph & CSS styling */
int64_t kui_node_create(void* app, int64_t kind);
int64_t kui_node_append(void* app, int64_t parent, int64_t child);
int64_t kui_node_clear(void* app, int64_t parent);
int64_t kui_node_set_text(void* app, int64_t node, const char* text);
const char* kui_node_get_text(void* app, int64_t node);
int64_t kui_node_set_style(void* app, int64_t node, const char* css);
int64_t kui_node_set_hover_style(void* app, int64_t node, const char* css);
int64_t kui_node_set_active_style(void* app, int64_t node, const char* css);
int64_t kui_node_on_event(void* app, int64_t node, int64_t event_kind, int64_t cb_id);
int64_t kui_node_get_x(void* app, int64_t node);
int64_t kui_node_get_y(void* app, int64_t node);
int64_t kui_node_get_w(void* app, int64_t node);
int64_t kui_node_get_h(void* app, int64_t node);

/* Input & native blank-surface window loop */
int64_t kui_app_dispatch_pointer(void* app, int64_t x, int64_t y, int64_t action);
int64_t kui_app_dispatch_key(void* app, int64_t codepoint);
int64_t kui_app_open_window(void* app);
int64_t kui_app_step(void* app);
int64_t kui_app_run(void* app);

#ifdef __cplusplus
}
#endif

#endif /* KIRANAUI_H */
