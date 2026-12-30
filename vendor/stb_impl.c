#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#define STB_TRUETYPE_IMPLEMENTATION
#include "stb_truetype.h"
#define STB_IMAGE_IMPLEMENTATION
#define STBI_ONLY_PNG
#define STBI_ONLY_JPEG
#define STBI_ONLY_BMP
#define STBI_ONLY_GIF
#include "stb_image.h"

uint8_t* kui_img_load(const char* path, int* out_w, int* out_h) {
    if (!path || !out_w || !out_h) return NULL;
    int ch = 0;
    return stbi_load(path, out_w, out_h, &ch, 4);
}

void kui_img_free(uint8_t* pixels) {
    if (pixels) stbi_image_free(pixels);
}

void* kui_tt_init(const uint8_t* data) {
    stbtt_fontinfo* info = (stbtt_fontinfo*)malloc(sizeof(stbtt_fontinfo));
    if (!info) return NULL;
    if (!stbtt_InitFont(info, data, 0)) {
        free(info);
        return NULL;
    }
    return info;
}

void kui_tt_destroy(void* handle) {
    if (handle) free(handle);
}

float kui_tt_ascent_px(void* handle, float px_height) {
    if (!handle) return px_height * 0.8f;
    stbtt_fontinfo* info = (stbtt_fontinfo*)handle;
    int asc = 0, desc = 0, lg = 0;
    stbtt_GetFontVMetrics(info, &asc, &desc, &lg);
    float scale = stbtt_ScaleForPixelHeight(info, px_height);
    return (float)asc * scale;
}

int kui_tt_has_glyph(void* handle, int codepoint) {
    if (!handle) return 0;
    return stbtt_FindGlyphIndex((stbtt_fontinfo*)handle, codepoint) != 0 ? 1 : 0;
}

uint8_t* kui_tt_rasterize(void* handle, int codepoint, float px_height, int* out_w, int* out_h, int* out_xoff, int* out_yoff, float* out_advance) {
    if (!handle) return NULL;
    stbtt_fontinfo* info = (stbtt_fontinfo*)handle;
    float scale = stbtt_ScaleForPixelHeight(info, px_height);
    int adv = 0, lsb = 0;
    stbtt_GetCodepointHMetrics(info, codepoint, &adv, &lsb);
    if (out_advance) *out_advance = (float)adv * scale;
    return stbtt_GetCodepointBitmap(info, 0.0f, scale, codepoint, out_w, out_h, out_xoff, out_yoff);
}

uint8_t* kui_tt_rasterize_glyph(void* handle, int glyph_index, float px_height, int* out_w, int* out_h, int* out_xoff, int* out_yoff, float* out_advance) {
    if (!handle || glyph_index < 0) return NULL;
    stbtt_fontinfo* info = (stbtt_fontinfo*)handle;
    float scale = stbtt_ScaleForPixelHeight(info, px_height);
    int adv = 0, lsb = 0;
    stbtt_GetGlyphHMetrics(info, glyph_index, &adv, &lsb);
    if (out_advance) *out_advance = (float)adv * scale;
    return stbtt_GetGlyphBitmap(info, 0.0f, scale, glyph_index, out_w, out_h, out_xoff, out_yoff);
}

void kui_tt_free_bitmap(uint8_t* bmp) {
    if (bmp) stbtt_FreeBitmap(bmp, NULL);
}

uint8_t* kui_io_read_file(const char* path, size_t* out_len) {
    if (!path || !out_len) return NULL;
    FILE* f = fopen(path, "rb");
    if (!f) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long sz = ftell(f);
    if (sz <= 0 || sz > 32 * 1024 * 1024) { fclose(f); return NULL; }
    rewind(f);
    uint8_t* buf = (uint8_t*)malloc((size_t)sz);
    if (!buf) { fclose(f); return NULL; }
    size_t n = fread(buf, 1, (size_t)sz, f);
    fclose(f);
    *out_len = n;
    return buf;
}

void kui_io_free(void* ptr) {
    if (ptr) free(ptr);
}

int kui_io_write_file(const char* path, const uint8_t* data, size_t len) {
    if (!path || !data) return 0;
    FILE* f = fopen(path, "wb");
    if (!f) return 0;
    size_t written = fwrite(data, 1, len, f);
    fclose(f);
    return written == len ? 1 : 0;
}
