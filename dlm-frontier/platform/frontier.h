#ifndef FRONTIER_PLATFORM_H
#define FRONTIER_PLATFORM_H

#include <stddef.h>
#include <stdint.h>

typedef struct SDL_Window SDL_Window;

enum {
    FRONTIER_DRAW_LIMIT = 512,
    FRONTIER_DEFAULT_PARTICLES = 65536,
    FRONTIER_MAX_PARTICLES = 1048576,
    FRONTIER_PARTICLE_GROUP = 128
};

typedef struct {
    float geometry[4];
    float color[4];
    float traits[4];
} FrontierDraw;

typedef struct {
    uint32_t kind;
    int32_t amount;
    float x;
    float y;
} FrontierEvent;

typedef struct {
    float time, delta, zoom, focus_x;
    float focus_y, flash_x, flash_y, flash_period;
    float seed;
    uint32_t reset;
    uint32_t inspection;
} FrontierFrame;

typedef struct FrontierRenderer FrontierRenderer;

FrontierRenderer *renderer_create(SDL_Window *window, const char *shader_directory, uint32_t particle_count);
int renderer_frame(FrontierRenderer *renderer, const FrontierDraw *draws, size_t count, FrontierFrame frame);
void renderer_destroy(FrontierRenderer *renderer);

#endif
