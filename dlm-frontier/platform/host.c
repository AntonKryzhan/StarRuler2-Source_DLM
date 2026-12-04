#define SDL_MAIN_HANDLED
#include <SDL.h>
#include "frontier.h"

#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#endif

_Static_assert(sizeof(FrontierDraw) == 48, "std430 draw stride");
_Static_assert(sizeof(FrontierEvent) == 16, "DLM input ABI");
_Static_assert(sizeof(FrontierFrame) == 44, "DLM frame ABI");

static SDL_Window *window;
static FrontierRenderer *renderer;
static char *save_dir;
static char caption[368];
static uint32_t smoke_limit;
static uint32_t smoke_presented;

uint32_t frontier_smoke_frames(void) {
    const char *config = SDL_getenv("DLM_FRONTIER_SMOKE");
    if (!config || !*config) return 0;
    char *end = NULL;
    unsigned long count = strtoul(config, &end, 10);
    return *end == '\0' && count <= 1200 ? (uint32_t)count : 0;
}

static uint32_t graphics_particle_count(void) {
    const char *config = SDL_getenv("DLM_FRONTIER_PARTICLES");
    if (!config || !*config) return FRONTIER_DEFAULT_PARTICLES;
    char *end = NULL;
    const unsigned long count = strtoul(config, &end, 10);
    if (*end || count < 4096 || count > FRONTIER_MAX_PARTICLES || count % FRONTIER_PARTICLE_GROUP) {
        fprintf(stderr, "DLM_FRONTIER_PARTICLES must be a multiple of 128 from 4096 to 1048576\n");
        return 0;
    }
    return (uint32_t)count;
}

int32_t frontier_boot(void) {
    SDL_SetMainReady();
    SDL_SetHint(SDL_HINT_APP_NAME, "DLM Frontier");
    if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_TIMER) != 0) {
        fprintf(stderr, "SDL initialization: %s\n", SDL_GetError());
        return 0;
    }
    smoke_limit = frontier_smoke_frames();
    smoke_presented = 0;
    const int smoke = smoke_limit > 0;
    window = SDL_CreateWindow("DLM Frontier", SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED,
        smoke ? 640 : 1320, smoke ? 400 : 800,
        SDL_WINDOW_VULKAN | SDL_WINDOW_ALLOW_HIGHDPI | SDL_WINDOW_RESIZABLE);
    if (!window) {
        fprintf(stderr, "Vulkan window: %s\n", SDL_GetError());
        return 0;
    }
    SDL_SetWindowMinimumSize(window, 480, 320);
    char *base = SDL_GetBasePath();
    if (!base) return 0;
    char shader_directory[4096];
    int length = snprintf(shader_directory, sizeof(shader_directory), "%sshaders", base);
    SDL_free(base);
    if (length < 0 || (size_t)length >= sizeof(shader_directory)) return 0;
    const uint32_t particles = graphics_particle_count();
    if (!particles) return 0;
    renderer = renderer_create(window, shader_directory, particles);
    if (!renderer) return 0;
    save_dir = SDL_GetPrefPath("DLM", "Frontier");
    if (!save_dir) fprintf(stderr, "Save directory: %s\n", SDL_GetError());
    return 1;
}

void frontier_shutdown(void) {
    renderer_destroy(renderer);
    renderer = NULL;
    if (window) SDL_DestroyWindow(window);
    window = NULL;
    SDL_free(save_dir);
    save_dir = NULL;
    SDL_Quit();
}

uint64_t frontier_clock(void) {
    const uint64_t count = SDL_GetPerformanceCounter();
    const uint64_t rate = SDL_GetPerformanceFrequency();
    return (count / rate) * UINT64_C(1000000000) +
        (uint64_t)((double)(count % rate) * 1000000000.0 / (double)rate);
}

double frontier_aspect(void) {
    int width, height;
    SDL_GetWindowSize(window, &width, &height);
    return width > 0 && height > 0 ? (double)width / (double)height : 1.0;
}

static FrontierEvent pointer_event(uint32_t kind, int32_t amount, int x, int y) {
    int width, height;
    SDL_GetWindowSize(window, &width, &height);
    if (width <= 0 || height <= 0) return (FrontierEvent){0};
    return (FrontierEvent){kind, amount, 2.0f * (float)x / (float)width - 1.0f,
                           2.0f * (float)y / (float)height - 1.0f};
}

FrontierEvent frontier_poll(void) {
    SDL_Event event;
    while (SDL_PollEvent(&event)) {
        if (event.type == SDL_QUIT) return (FrontierEvent){.kind = 1};
        if (event.type == SDL_MOUSEBUTTONDOWN) {
            if (event.button.button == SDL_BUTTON_LEFT)
                return pointer_event(event.button.clicks >= 2 ? 13 : 2, 0, event.button.x, event.button.y);
            if (event.button.button == SDL_BUTTON_RIGHT)
                return pointer_event(3, 0, event.button.x, event.button.y);
        }
        if (event.type == SDL_MOUSEWHEEL && event.wheel.y) {
            int x, y;
            SDL_GetMouseState(&x, &y);
            const int amount = event.wheel.direction == SDL_MOUSEWHEEL_FLIPPED ? -event.wheel.y : event.wheel.y;
            return pointer_event(4, amount, x, y);
        }
        if (event.type != SDL_KEYDOWN) continue;
        switch (event.key.keysym.sym) {
            case SDLK_LEFT:  return (FrontierEvent){.kind = 10, .x = -1.0f};
            case SDLK_RIGHT: return (FrontierEvent){.kind = 10, .x = 1.0f};
            case SDLK_UP:    return (FrontierEvent){.kind = 10, .y = -1.0f};
            case SDLK_DOWN:  return (FrontierEvent){.kind = 10, .y = 1.0f};
            default: break;
        }
        if (event.key.repeat) continue;
        switch (event.key.keysym.sym) {
            case SDLK_ESCAPE: return (FrontierEvent){.kind = 12};
            case SDLK_TAB:    return (FrontierEvent){.kind = 11};
            case SDLK_SPACE:  return (FrontierEvent){.kind = 5};
            case SDLK_u:      return (FrontierEvent){.kind = 6};
            case SDLK_F5:     return (FrontierEvent){.kind = 7};
            case SDLK_F9:     return (FrontierEvent){.kind = 8};
            case SDLK_n:      return (FrontierEvent){.kind = 9};
            default: break;
        }
    }
    return (FrontierEvent){0};
}

static void display_caption(const char *next) {
    if (strcmp(caption, next) != 0) {
        SDL_strlcpy(caption, next, sizeof(caption));
        SDL_SetWindowTitle(window, caption);
    }
}

void frontier_caption(uint32_t owned, uint32_t rival, uint32_t ships, uint32_t stock,
                      uint32_t level, uint32_t state, uint32_t selection) {
    char next[sizeof(caption)];
    const char *phase = "Survey and expand";
    if (state == 1) phase = "Victory";
    if (state == 2) phase = "Defeat";
    if (state == 3) phase = "Paused";
    if (selection) {
        snprintf(next, sizeof(next), "DLM Frontier | %s | Lumen %u : %u Vesper | System %u  Ships %u  Stock %u  Tier %u | Tab inspect | RMB send | U upgrade",
                 phase, owned, rival, selection, ships, stock, level);
    } else {
        snprintf(next, sizeof(next), "DLM Frontier | %s | Lumen %u : %u Vesper | LMB select | Space pause | F5 save | F9 load | N new",
                 phase, owned, rival);
    }
    display_caption(next);
}

void frontier_system_caption(uint32_t selection, uint32_t total, uint32_t focused, uint32_t material) {
    static const char *names[] = {
        "Ocean world", "Rocky desert", "Banded gas giant", "Glacial world", "Volcanic world"
    };
    char next[sizeof(caption)];
    if (focused && material < sizeof(names) / sizeof(*names)) {
        snprintf(next, sizeof(next), "DLM Frontier | System %u | Planet %u / %u | %s | Tab or Esc: system view",
                 selection, focused, total, names[material]);
    } else {
        snprintf(next, sizeof(next), "DLM Frontier | System %u | %u planets | Simulation paused | Click a planet | Tab or Esc: galaxy",
                 selection, total);
    }
    display_caption(next);
}

int32_t frontier_present(const FrontierDraw *draws, size_t count, FrontierFrame frame) {
    if (count > FRONTIER_DRAW_LIMIT || (count > 0 && !draws)) return -1;
    const int result = renderer_frame(renderer, draws, count, frame);
    if (result == 0) SDL_Delay(12);
    if (result > 0 && smoke_limit >= 12 && ++smoke_presented == 4) {
        SDL_Event tab = {0};
        tab.type = SDL_KEYDOWN;
        tab.key.state = SDL_PRESSED;
        tab.key.keysym.sym = SDLK_TAB;
        if (SDL_PushEvent(&tab) != 1) return -1;
    }
    return result;
}

static int slot_path(char *path, size_t capacity) {
    if (!save_dir) return 0;
    const int written = snprintf(path, capacity, "%sfrontier-save.dlmb", save_dir);
    return written >= 0 && (size_t)written < capacity;
}

#ifdef _WIN32
static int wide_path(const char *source, wchar_t *target, int capacity) {
    return MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, source, -1, target, capacity) > 0;
}
static int replace_file(const char *temporary, const char *path) {
    wchar_t source[4096], target[4096];
    return wide_path(temporary, source, 4096) && wide_path(path, target, 4096)
        && MoveFileExW(source, target, MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH);
}
static void remove_temporary(const char *path) {
    wchar_t wide[4096];
    if (wide_path(path, wide, 4096)) DeleteFileW(wide);
}
#else
static int replace_file(const char *temporary, const char *path) { return rename(temporary, path) == 0; }
static void remove_temporary(const char *path) { remove(path); }
#endif

int32_t frontier_save(const uint8_t *bytes, size_t count) {
    char path[4096], temporary[4096];
    if (!bytes || count == 0 || count > 16384 || !slot_path(path, sizeof(path))) return 0;
    const int length = snprintf(temporary, sizeof(temporary), "%s.tmp-%" PRIu64,
                                path, frontier_clock());
    if (length < 0 || (size_t)length >= sizeof(temporary)) return 0;
    SDL_RWops *file = SDL_RWFromFile(temporary, "wb");
    if (!file) return 0;
    const size_t written = SDL_RWwrite(file, bytes, 1, count);
    const int closed = SDL_RWclose(file);
    if (written == count && closed == 0 && replace_file(temporary, path)) return 1;
    remove_temporary(temporary);
    return 0;
}

size_t frontier_load(uint8_t *bytes, size_t capacity) {
    char path[4096];
    if (!bytes || !slot_path(path, sizeof(path))) return 0;
    SDL_RWops *file = SDL_RWFromFile(path, "rb");
    if (!file) return 0;
    const Sint64 size = SDL_RWsize(file);
    size_t read = 0;
    if (size > 0 && (uint64_t)size <= capacity) {
        read = SDL_RWread(file, bytes, 1, (size_t)size);
        uint8_t extra;
        if (read != (size_t)size || SDL_RWread(file, &extra, 1, 1) != 0) read = 0;
    }
    SDL_RWclose(file);
    return read;
}
