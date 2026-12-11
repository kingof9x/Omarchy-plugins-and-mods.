/*
 * tux-landscape-screensaver (Omarchy Theme-Native High-FPS Multi-Parallax Edition)
 *
 * A minimal-resource, locked-30-FPS terminal ASCII landscape screensaver for
 * Omarchy Linux, inspired by the Claude FM moving ASCII terrain (tRsQsTMvPNg).
 *
 * Features:
 * - Follows active Omarchy theme colors (~/.local/state/omarchy/current/theme/colors.toml)
 *   for the entire landscape (sky, clouds, mountains, cliffs, trees, meadow,
 *   foreground spires) while keeping Linux Tux in his iconic penguin colors.
 * - Live theme hot-reload (automatically updates colors if you switch Omarchy themes).
 * - Discrete-palette run-length ANSI rendering (< 25 KB/frame) for a locked,
 *   buttery-smooth 30+ FPS in Ghostty/Alacritty/Kitty/Foot.
 * - High-contrast 8-layer parallax with large, unmistakable multi-column
 *   landmarks on every depth plane (distant alpine peaks, terraced canyon buttes,
 *   giant conifer trees, accent-rimmed cliff overhangs, trail cairns/signposts/
 *   boulders, and fast foreground rock pillars & swaying reeds).
 */

#define _POSIX_C_SOURCE 200809L
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

/* -------------------------------------------------------------------------- */
/* Types & Color Helpers                                                      */
/* -------------------------------------------------------------------------- */

typedef struct {
    uint8_t r, g, b;
} RGB;

static inline bool rgb_eq(RGB a, RGB b) {
    return a.r == b.r && a.g == b.g && a.b == b.b;
}

static inline RGB rgb(uint8_t r, uint8_t g, uint8_t b) {
    RGB c = {r, g, b};
    return c;
}

static inline RGB rgb_lerp(RGB a, RGB b, float t) {
    if (t <= 0.0f) return a;
    if (t >= 1.0f) return b;
    return rgb(
        (uint8_t)(a.r + (b.r - a.r) * t),
        (uint8_t)(a.g + (b.g - a.g) * t),
        (uint8_t)(a.b + (b.b - a.b) * t)
    );
}

typedef struct {
    uint32_t ch; /* Unicode codepoint */
    RGB fg;
    RGB bg;
} Cell;

static inline bool cell_eq(Cell a, Cell b) {
    if (a.ch != b.ch) return false;
    if (a.ch == ' ') return rgb_eq(a.bg, b.bg);
    if (a.ch == 0x2588) return rgb_eq(a.fg, b.fg);
    return rgb_eq(a.fg, b.fg) && rgb_eq(a.bg, b.bg);
}

typedef enum {
    THEME_OMARCHY = 0,
    THEME_VIDEO,
    THEME_DARK
} ThemeMode;

/*
 * Discrete precomputed palette stops so horizontal runs share identical RGB
 * values, eliminating per-cell ANSI escape overhead and guaranteeing 30+ FPS.
 */
typedef struct {
    RGB sky_zenith;     /* Upper sky background */
    RGB sky_horizon;    /* Lower sky background */
    RGB star_dim;       /* Distant sky stars / cirrus */
    RGB star_bright;    /* Bright twinkling stars / moon */

    RGB cloud_far;      /* Layer 1: Far clouds */
    RGB cloud_near_lit; /* Layer 2: Near clouds sunlit top */
    RGB cloud_near_mid; /* Layer 2: Near clouds body */
    RGB cloud_near_rim; /* Layer 2: Near clouds theme accent rim */

    RGB mtn_bg;         /* Layer 3: Far alpine mountains fill */
    RGB mtn_ridge;      /* Layer 3: Sharp mountain peak ridge outline */
    RGB mtn_lit;        /* Layer 3: Sunlit left mountain slope */
    RGB mtn_shade;      /* Layer 3: Shaded right mountain slope */

    RGB butte_bg;       /* Layer 4: Distant canyon mesas fill */
    RGB butte_lit;      /* Layer 4: Canyon mesa sunlit striation */
    RGB butte_shade;    /* Layer 4: Canyon mesa shadow face */

    RGB forest_bg;      /* Layer 5: Mid-distant pine forest hill fill */
    RGB tree_lit;       /* Layer 5: Giant pine tree sunlit needles */
    RGB tree_mid;       /* Layer 5: Pine tree body */
    RGB tree_shade;     /* Layer 5: Pine forest deep shadow */

    RGB cliff_ink;      /* Layer 6: Midground solid cliff overhang fill */
    RGB cliff_rim;      /* Layer 6: Accent/bright top cliff rim */
    RGB cliff_rock_hi;  /* Layer 6: Cliff rock strata bright */
    RGB cliff_rock_dim; /* Layer 6: Cliff rock strata shadow */

    RGB meadow_bg;      /* Layer 7: Main trail & meadow surface */
    RGB meadow_shade_bg;/* Layer 7: Shaded wind-trough / shadow surface */
    RGB grass_hi;       /* Layer 7: Sunlit grass blades */
    RGB grass_mid;      /* Layer 7: Mid-tone grass blades */
    RGB grass_wind;     /* Layer 7: Theme-accent wind gust highlight & flowers */

    RGB fg_ink;         /* Layer 8: Near-camera foreground silhouette fill */
    RGB fg_rim;         /* Layer 8: Near-camera foreground rim highlight */
    RGB fg_reed;        /* Layer 8: Near-camera foreground reed crevices */
} Palette;

/* -------------------------------------------------------------------------- */
/* Signal & Terminal State                                                    */
/* -------------------------------------------------------------------------- */

static volatile sig_atomic_t g_running = 1;
static volatile sig_atomic_t g_resized = 1;
static struct termios g_orig_termios;
static bool g_raw_mode = false;

static void handle_sig(int sig) {
    (void)sig;
    g_running = 0;
}

static void handle_winch(int sig) {
    (void)sig;
    g_resized = 1;
}

static void restore_terminal(void) {
    const char *seq = "\033[0m\033[?7h\033[?25h\033[?1049l";
    ssize_t unused = write(STDOUT_FILENO, seq, strlen(seq));
    (void)unused;
    if (g_raw_mode) {
        tcsetattr(STDIN_FILENO, TCSAFLUSH, &g_orig_termios);
        g_raw_mode = false;
    }
}

static void setup_terminal(bool dismiss_on_key) {
    if (dismiss_on_key && isatty(STDIN_FILENO)) {
        if (tcgetattr(STDIN_FILENO, &g_orig_termios) == 0) {
            struct termios raw = g_orig_termios;
            raw.c_lflag &= ~(ECHO | ICANON);
            raw.c_cc[VMIN] = 0;
            raw.c_cc[VTIME] = 0;
            if (tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0) {
                g_raw_mode = true;
            }
        }
    }
    const char *seq = "\033[?1049h\033[?25l\033[?7l\033[2J";
    ssize_t unused = write(STDOUT_FILENO, seq, strlen(seq));
    (void)unused;
}

/* -------------------------------------------------------------------------- */
/* Fast Deterministic Noise, Hashing & Sine                                   */
/* -------------------------------------------------------------------------- */

static inline uint32_t hash2i(int x, int y) {
    uint32_t h = (uint32_t)x * 374761393U + (uint32_t)y * 668265263U;
    h = (h ^ (h >> 13)) * 1274126177U;
    return h ^ (h >> 16);
}

static inline float hash1f(int x) {
    uint32_t h = (uint32_t)x * 747796405U + 2891336453U;
    h = ((h >> ((h >> 28) + 4)) ^ h) * 277803737U;
    h = (h >> 22) ^ h;
    return (float)(h & 0xFFFFFF) / (float)0x1000000;
}

static inline float smoothstep(float t) {
    return t * t * (3.0f - 2.0f * t);
}

static inline float fast_sinf(float x) {
    float t = x * 0.15915494f;
    t -= floorf(t + 0.5f);
    float y = t * (8.0f - 16.0f * fabsf(t));
    return 0.225f * (y * fabsf(y) - y) + y;
}

static float noise1d(float x) {
    int xi = (int)floorf(x);
    float xf = x - (float)xi;
    float u = smoothstep(xf);
    return hash1f(xi) * (1.0f - u) + hash1f(xi + 1) * u;
}

static float noise2d(float x, float y) {
    int xi = (int)floorf(x);
    int yi = (int)floorf(y);
    float xf = x - (float)xi;
    float yf = y - (float)yi;
    float u = smoothstep(xf);
    float v = smoothstep(yf);

    float n00 = (float)(hash2i(xi, yi) & 0xFFFF) / 65535.0f;
    float n10 = (float)(hash2i(xi + 1, yi) & 0xFFFF) / 65535.0f;
    float n01 = (float)(hash2i(xi, yi + 1) & 0xFFFF) / 65535.0f;
    float n11 = (float)(hash2i(xi + 1, yi + 1) & 0xFFFF) / 65535.0f;

    float nx0 = n00 * (1.0f - u) + n10 * u;
    float nx1 = n01 * (1.0f - u) + n11 * u;
    return nx0 * (1.0f - v) + nx1 * v;
}

/* -------------------------------------------------------------------------- */
/* Omarchy Theme colors.toml Parser & Multi-Layer Palette Builder             */
/* -------------------------------------------------------------------------- */

static bool parse_hex_color(const char *s, RGB *out) {
    while (*s && isspace((unsigned char)*s)) s++;
    if (*s == '"') s++;
    if (*s == '#') s++;
    unsigned int r, g, b;
    if (sscanf(s, "%02x%02x%02x", &r, &g, &b) == 3) {
        *out = rgb((uint8_t)r, (uint8_t)g, (uint8_t)b);
        return true;
    }
    return false;
}

static void init_palette(Palette *pal, ThemeMode mode) {
    if (mode == THEME_VIDEO) {
        pal->sky_zenith      = rgb(234, 232, 220);
        pal->sky_horizon     = rgb(224, 221, 206);
        pal->star_dim        = rgb(160, 156, 144);
        pal->star_bright     = rgb(110, 106, 96);
        pal->cloud_far       = rgb(135, 132, 120);
        pal->cloud_near_lit  = rgb(88, 85, 76);
        pal->cloud_near_mid  = rgb(52, 50, 45);
        pal->cloud_near_rim  = rgb(28, 27, 24);
        pal->mtn_bg          = rgb(214, 211, 196);
        pal->mtn_ridge       = rgb(75, 72, 65);
        pal->mtn_lit         = rgb(138, 134, 122);
        pal->mtn_shade       = rgb(92, 89, 80);
        pal->butte_bg        = rgb(202, 199, 184);
        pal->butte_lit       = rgb(80, 77, 69);
        pal->butte_shade     = rgb(54, 52, 46);
        pal->forest_bg       = rgb(190, 187, 172);
        pal->tree_lit        = rgb(58, 56, 50);
        pal->tree_mid        = rgb(38, 37, 33);
        pal->tree_shade      = rgb(24, 23, 20);
        pal->cliff_ink       = rgb(22, 22, 20);
        pal->cliff_rim       = rgb(20, 20, 18);
        pal->cliff_rock_hi   = rgb(228, 226, 214);
        pal->cliff_rock_dim  = rgb(165, 162, 150);
        pal->meadow_bg       = rgb(232, 230, 218);
        pal->meadow_shade_bg = rgb(208, 205, 190);
        pal->grass_hi        = rgb(22, 22, 20);
        pal->grass_mid       = rgb(64, 62, 55);
        pal->grass_wind      = rgb(14, 14, 12);
        pal->fg_ink          = rgb(16, 16, 14);
        pal->fg_rim          = rgb(45, 44, 40);
        pal->fg_reed         = rgb(226, 224, 212);
        return;
    }

    if (mode == THEME_DARK) {
        pal->sky_zenith      = rgb(6, 8, 13);
        pal->sky_horizon     = rgb(12, 16, 24);
        pal->star_dim        = rgb(60, 70, 90);
        pal->star_bright     = rgb(180, 195, 220);
        pal->cloud_far       = rgb(75, 88, 110);
        pal->cloud_near_lit  = rgb(200, 215, 235);
        pal->cloud_near_mid  = rgb(135, 150, 172);
        pal->cloud_near_rim  = rgb(90, 105, 128);
        pal->mtn_bg          = rgb(14, 18, 28);
        pal->mtn_ridge       = rgb(135, 155, 185);
        pal->mtn_lit         = rgb(95, 110, 135);
        pal->mtn_shade       = rgb(55, 65, 82);
        pal->butte_bg        = rgb(18, 23, 35);
        pal->butte_lit       = rgb(125, 142, 168);
        pal->butte_shade     = rgb(75, 88, 108);
        pal->forest_bg       = rgb(22, 28, 42);
        pal->tree_lit        = rgb(175, 195, 220);
        pal->tree_mid        = rgb(120, 138, 162);
        pal->tree_shade      = rgb(65, 78, 96);
        pal->cliff_ink       = rgb(5, 6, 10);
        pal->cliff_rim       = rgb(210, 225, 245);
        pal->cliff_rock_hi   = rgb(195, 210, 230);
        pal->cliff_rock_dim  = rgb(115, 130, 152);
        pal->meadow_bg       = rgb(26, 33, 48);
        pal->meadow_shade_bg = rgb(16, 21, 32);
        pal->grass_hi        = rgb(225, 235, 248);
        pal->grass_mid       = rgb(155, 170, 192);
        pal->grass_wind      = rgb(255, 255, 255);
        pal->fg_ink          = rgb(3, 4, 6);
        pal->fg_rim          = rgb(150, 168, 192);
        pal->fg_reed         = rgb(205, 218, 235);
        return;
    }

    /*
     * THEME_OMARCHY (Default):
     * Reads all colors from ~/.local/state/omarchy/current/theme/colors.toml
     * and maps every parallax layer to distinct, harmonious theme colors so
     * both the theme identity AND the multi-layer parallax jump out clearly!
     */
    RGB bg          = rgb(13, 10, 20);
    RGB dark_bg     = rgb(8, 6, 13);
    RGB darker_bg   = rgb(5, 3, 8);
    RGB lighter_bg  = rgb(26, 20, 38);
    RGB selection   = rgb(58, 31, 77);
    RGB muted       = rgb(74, 53, 96);
    RGB fg          = rgb(243, 230, 220);
    RGB dark_fg     = rgb(122, 104, 144);
    RGB light_fg    = rgb(203, 184, 216);
    RGB bright_fg   = rgb(255, 244, 234);
    RGB accent      = rgb(255, 122, 26);
    RGB yellow      = rgb(255, 176, 46);
    RGB cyan        = rgb(46, 230, 255);
    RGB blue        = rgb(123, 92, 255);
    RGB magenta     = rgb(180, 75, 255);
    RGB green       = rgb(57, 255, 136);
    bool dark_mode  = true;

    const char *home = getenv("HOME");
    if (home && *home) {
        char path[512];
        snprintf(path, sizeof(path), "%s/.local/state/omarchy/current/theme/colors.toml", home);
        FILE *f = fopen(path, "r");
        if (f) {
            char line[256];
            while (fgets(line, sizeof(line), f)) {
                char key[64], val[128];
                if (sscanf(line, " %63[a-z_] = %127[^\n]", key, val) == 2) {
                    if (strcmp(key, "mode") == 0 && strstr(val, "light")) dark_mode = false;
                    else if (strcmp(key, "background") == 0) parse_hex_color(val, &bg);
                    else if (strcmp(key, "dark_background") == 0) parse_hex_color(val, &dark_bg);
                    else if (strcmp(key, "darker_background") == 0) parse_hex_color(val, &darker_bg);
                    else if (strcmp(key, "lighter_background") == 0) parse_hex_color(val, &lighter_bg);
                    else if (strcmp(key, "selection") == 0) parse_hex_color(val, &selection);
                    else if (strcmp(key, "muted") == 0) parse_hex_color(val, &muted);
                    else if (strcmp(key, "foreground") == 0) parse_hex_color(val, &fg);
                    else if (strcmp(key, "dark_foreground") == 0) parse_hex_color(val, &dark_fg);
                    else if (strcmp(key, "light_foreground") == 0) parse_hex_color(val, &light_fg);
                    else if (strcmp(key, "bright_foreground") == 0) parse_hex_color(val, &bright_fg);
                    else if (strcmp(key, "accent") == 0) parse_hex_color(val, &accent);
                    else if (strcmp(key, "yellow") == 0) parse_hex_color(val, &yellow);
                    else if (strcmp(key, "cyan") == 0) parse_hex_color(val, &cyan);
                    else if (strcmp(key, "blue") == 0) parse_hex_color(val, &blue);
                    else if (strcmp(key, "magenta") == 0) parse_hex_color(val, &magenta);
                    else if (strcmp(key, "green") == 0) parse_hex_color(val, &green);
                }
            }
            fclose(f);
        }
    }

    if (!dark_mode) {
        /* Light Omarchy Theme */
        pal->sky_zenith      = bg;
        pal->sky_horizon     = lighter_bg;
        pal->star_dim        = muted;
        pal->star_bright     = accent;
        pal->cloud_far       = muted;
        pal->cloud_near_lit  = dark_fg;
        pal->cloud_near_mid  = fg;
        pal->cloud_near_rim  = accent;
        pal->mtn_bg          = rgb_lerp(bg, selection, 0.30f);
        pal->mtn_ridge       = blue;
        pal->mtn_lit         = dark_fg;
        pal->mtn_shade       = muted;
        pal->butte_bg        = rgb_lerp(bg, selection, 0.50f);
        pal->butte_lit       = magenta;
        pal->butte_shade     = dark_fg;
        pal->forest_bg       = rgb_lerp(bg, selection, 0.70f);
        pal->tree_lit        = green;
        pal->tree_mid        = dark_fg;
        pal->tree_shade      = fg;
        pal->cliff_ink       = fg;
        pal->cliff_rim       = accent;
        pal->cliff_rock_hi   = bg;
        pal->cliff_rock_dim  = light_fg;
        pal->meadow_bg       = bg;
        pal->meadow_shade_bg = lighter_bg;
        pal->grass_hi        = fg;
        pal->grass_mid       = dark_fg;
        pal->grass_wind      = accent;
        pal->fg_ink          = fg;
        pal->fg_rim          = accent;
        pal->fg_reed         = bg;
    } else {
        /*
         * Dark Omarchy Theme:
         * Each parallax depth plane gets a distinct, color-graded surface and
         * theme highlight color so the 8 parallax layers pop visually!
         */
        pal->sky_zenith      = darker_bg;
        pal->sky_horizon     = bg;
        pal->star_dim        = muted;
        pal->star_bright     = yellow;

        pal->cloud_far       = muted;
        pal->cloud_near_lit  = bright_fg;
        pal->cloud_near_mid  = light_fg;
        pal->cloud_near_rim  = accent;

        /* Layer 3: Far Alpine Mountains (tinted with theme blue/magenta & muted) */
        pal->mtn_bg          = dark_bg;
        pal->mtn_ridge       = rgb_lerp(blue, light_fg, 0.45f);
        pal->mtn_lit         = dark_fg;
        pal->mtn_shade       = muted;

        /* Layer 4: Distant Canyon Buttes (tinted with theme magenta & selection) */
        pal->butte_bg        = lighter_bg;
        pal->butte_lit       = rgb_lerp(magenta, light_fg, 0.50f);
        pal->butte_shade     = dark_fg;

        /* Layer 5: Mid-Distant Giant Conifer Forest (tinted with cyan/green & selection) */
        pal->forest_bg       = rgb_lerp(lighter_bg, selection, 0.55f);
        pal->tree_lit        = rgb_lerp(cyan, light_fg, 0.55f);
        pal->tree_mid        = light_fg;
        pal->tree_shade      = dark_fg;

        /* Layer 6: Midground Stepped Cliff Overhangs (deep darker_bg + glowing accent rim) */
        pal->cliff_ink       = darker_bg;
        pal->cliff_rim       = accent;
        pal->cliff_rock_hi   = rgb_lerp(fg, accent, 0.35f);
        pal->cliff_rock_dim  = dark_fg;

        /* Layer 7: Tux's Foreground Meadow Trail (lifted surface + fg/accent wind waves) */
        pal->meadow_bg       = selection;
        pal->meadow_shade_bg = lighter_bg;
        pal->grass_hi        = fg;
        pal->grass_mid       = light_fg;
        pal->grass_wind      = accent;

        /* Layer 8: Near-Camera Foreground Spires & Passing Trees */
        pal->fg_ink          = darker_bg;
        pal->fg_rim          = accent;
        pal->fg_reed         = rgb_lerp(fg, yellow, 0.30f);
    }
}

/* -------------------------------------------------------------------------- */
/* Layers 1 & 2: Volumetric Multi-Shaded ASCII Cloud Formations               */
/* -------------------------------------------------------------------------- */

typedef struct {
    int width;
    int height;
    const char *rows[16];
} CloudCluster;

static const CloudCluster g_clouds[] = {
    {
        64, 13,
        {
            "                         _..._                                  ",
            "                    .-' /  |-| '-.              _.._            ",
            "           /\\     .'   /  /|-| \\  \\           .' /--\\           ",
            "      .:' -/(((-\\ '-  /  / |-|  \\  \\    ::   /  /---\\\\          ",
            "      \\.'  --- |\\-\\  :  |  |-|   | |   ::   /  /----\\\\\\    /-   ",
            "     /\\ '/ /-//\\\\V -/\\\\/| /---/ / ///|     /---/ -/  \\\\\\  /|-   ",
            "    (->| ' (/--/-\\-\\--\\/-(<>)/ / /// |    (/--/ -/\\-\\ \\\\\\/ |-   ",
            "     '--====---/-\\/-\\(<>)/ \\///==!==='=====---/-\\/-\\(<>)/=='-   ",
            "                 '--/-\\/-\\==!!                  '--/-\\/-\\       ",
            "                      '--'                           '--'       ",
            "                                                                ",
            "                                                                ",
            "                                                                "
        }
    },
    {
        50, 14,
        {
            "                          _.-.                    ",
            "                        .-\\ -|-  .                ",
            "                      /   '--|/ /_\\               ",
            "                /    |-|     /  |--|              ",
            "              _..    ::     /   |-||     ..       ",
            "             /  /   .-.    /   /|-||   (-/- -\\)   ",
            "           ---/    /-|-\\ -/   / |-|'    \\-\\/-\\|   ",
            "          |--/ -\\-/ ///---\\--/  |-|     |--\\-\\/   ",
            "          ..=-\\/'==|\\<\\/>--\\/\\==|-'====='-='--'   ",
            "                   ' \\-\\   \\-\\                    ",
            "                      '/'    \\-                   ",
            "                                                  ",
            "                                                  ",
            "                                                  "
        }
    },
    {
        56, 10,
        {
            "                    ->       -./                        ",
            "                   *>      -/ >     -/*    */-          ",
            "                  /-///   -/ >**    >\\-   ///-\\         ",
            "                /-///   -/*///->*  ////-//--<>--/       ",
            "               /-///***-*/   '---/  ---/--/             ",
            "        //-/ *   ---/--/                        --/-/   ",
            "     -/ **// // --/       // //   /-/*-        / *-*/-  ",
            "     *-==== // --/       /--/     --/        -/==---/   ",
            "            '--'                                        ",
            "                                                        "
        }
    },
    {
        42, 11,
        {
            "                _.-.     _.._             ",
            "              .' /|-|  .' /--\\            ",
            "            /  / |-| /  / /--\\|           ",
            "          |--/ -\\|-|/--/ /---/ /          ",
            "         (->|  (/--/-\\-\\--\\/-(<>)/        ",
            "          '--===---/-\\/-\\(<>)/ \\//        ",
            "                     '--/-\\/-\\==!         ",
            "                          '--'            ",
            "                                          ",
            "                                          ",
            "                                          "
        }
    }
};

#define NUM_CLOUDS (sizeof(g_clouds) / sizeof(g_clouds[0]))

/* -------------------------------------------------------------------------- */
/* High-Definition 56x46 Subpixel Multi-Shaded Linux Tux Hiker                */
/* (Always rendered in Tux's iconic penguin & hiker colors)                   */
/* -------------------------------------------------------------------------- */

#define TUX_W 56
#define TUX_H 46

static const char *g_tux_hd[TUX_H] = {
    "............~~~~~~~~~~~~~~~.............................",
    "..........~~TTTTTTTTTTTTTTT~~.....~~~~~~~~~~~...........",
    "........~~TTtTTTTTTTTTTTTtTTT~~.~~KKKKKKKKKKK~~.........",
    ".......~TTTtTTTTTTTTTTTTTTtTTT~KKKKLLLLHHHKKKKK~........",
    "......~TTTTtTTTTTTTTTTTTTTtTTTTKKKLLHHHHHDDDDKKK~.......",
    "......~bbTTTTTTTTTTTTTTTTTTTTTKKKLHHHHDDDDDDDDKKK~......",
    ".....~bbbBBBBBBBBBBBBBBBBBBbbKKKLHHHDDDDDkkkkkKKKK~.....",
    "....~bbbbBBBBBBBBBBBBBBBBBBbbKKKLHHDDDDkkkkkkkkKKKK~....",
    "....~bbbBBBBBBBBddddddddBBBBbKKKLHDDDDkkkkWWWWWWKKK~....",
    "...~bbbbBBBBBBBddddddddddBBBbbKKKDDDDkkkWWWWWWWWWKKK~...",
    "...~bbbbBBBBBBBbbbbbbbbbbBBBbbKKKDDDkkkWWWWWWWWWWWKK~...",
    "...~bbbbBBBBBBBbpBBBBBBbBBBBbbbKKDDDkkWWWWWWPPPWWWKK~...",
    "...~bbbbBBBBBBBbpBBBBBBbBBBBbbbKKDDDkkWWWWWWPPGWWWKK~...",
    "...~bbbbBBBBBBBBUUUBBBBBBBBBbbbbKDDDkkWWWWWWPPPWWWKK~...",
    "...~bbbbBBBBBBBBUUUBBBBBBBBBbKbbKKDDkkkWWWWWWWWWWWKKY~..",
    "...~bbbbBBBBBBBBddddddddBBBBbKKbbKDDDkkkWWWWWWWWWKKYYYO~",
    "...~bbbbbbbbbbbbbbbbbbbbBBBBbKKbbKKKKkkkWWWWWWWWKKYYYYYO",
    "...~bbbBBBBBBBBBBBBBBBBBBBBBbKKbbKKKKkkkkWWWWWWWWYYYYOOO",
    "...~bbbBBBBBBBBppppppBBBBBBBbKbbbbKKKKkkkWWWWWWWWOOOOrrr",
    "...~bbbBBBBBBBppppppppBBBBBBBbbbbbKKKKkkWWWWWWWWWWoooo~.",
    "....~bbbBBBBBBppppppddBBBBBBBbbbbbKKKkkWWWWWWWWWWWWKKK~.",
    "....~bbbbBBBBBdddddddddBBBBBbKKKKKKkkkWWWWWWWWWWWWwwKK~.",
    ".....~bbbbBBBBddddddddddBBBBKKKKDDDkkWWWWWWWWWWWWWwwWK~.",
    "......~bbbbbbddddddddddddBBbKKKDDDDkWWWWWWWWWWWWWWwwwK~.",
    ".......~~bbbbbbbbbbbbbbbbbbKKKDDDDDDWWWWWWWWWWWWWWwwwK~.",
    ".........~~~~~~~~~~~~~~~~~~KKDDDDDDkWWWWWWWWWWWWWWwwSK~.",
    "..........................~KKDDDDDDkWWWWWWWWWWWWWWwwSK~.",
    ".........................~KKKDDDDDDLWWWWWWWWWWWWWWWwSK~.",
    ".........................~KKKDDDDLLHWWWWWWWWWWWWWWWwSK~.",
    ".........................~KKKDDDDLLHWWWWWWWWWWWWWWwSSK~.",
    ".........................~KKKDDDDDDLWWWWWWWWWWWWWWwSSK~.",
    ".........................~KKKKDDDDDDWWWWWWWWWWWWWWSSSK~.",
    ".........................~KKKKDDDDkSWWWWWWWWWWWWWSSSSK~.",
    ".........................~KKKKKDDDkSWWWWWWWWWWWWSSSSK~..",
    "..........................~KKKKKkkkSWWWWWWWWWWWSSSSsK~..",
    "..........................~KKKKKKkkSSWWWWWWWWWSSSSssK~..",
    "...........................~KKKKKKkSSSSWWWWWWSSSSssKK~..",
    "...........................~KKKKKKKSSSSSSSSSSSSSsssK~...",
    "............................~KKKKKKKKSSSSSSSSsssssKK~...",
    ".............................~KKKKKKKKKsssssssssKKK~....",
    "..............................~~KKKKKKKKKKKKKKKK~~......",
    "................................~~~KKKKKKKKKK~~~........",
    "........................................................",
    "........................................................",
    "........................................................",
    "........................................................"
};

static char sample_tux_hd(int px, int py, int walk_phase, bool blinking) {
    static const int phase_bob[8] = {0, 1, 1, 0, 0, 1, 1, 0};
    int bob = phase_bob[walk_phase & 7];

    static const int top_dx[8] = { 2,  1,  0, -1, -2, -1,  0,  1};
    static const int bot_dx[8] = { 3,  2,  0, -2, -3, -1,  1,  2};
    int stick_top_x = 49 + top_dx[walk_phase & 7];
    int stick_bot_x = 51 + bot_dx[walk_phase & 7];

    if (py >= 14 && py <= 44) {
        float t = (float)(py - 14) / 30.0f;
        int sx = (int)roundf((float)stick_top_x * (1.0f - t) + (float)stick_bot_x * t);
        if (py == 14 && (px == sx - 1 || px == sx)) return 'T';
        if (py == 15 && (px == sx - 2 || px == sx)) return 'M';
        if (px == sx) return (py >= 43) ? 'S' : 'M';
        if (px == sx + 1) return (py >= 43) ? 'P' : 'm';
        if (py >= 25 && py <= 29 && px >= 44 && px <= sx) {
            if (py == 25) return 'H';
            if (py == 26) return 'L';
            if (py == 27) return 'D';
            return 'K';
        }
    }

    if (py >= 40 && py <= 45) {
        static const int lf_x[8] = {24, 26, 29, 33, 36, 33, 29, 26};
        static const int lf_y[8] = {42, 42, 42, 42, 41, 40, 40, 41};
        static const int rf_x[8] = {36, 33, 29, 26, 24, 26, 29, 33};
        static const int rf_y[8] = {41, 40, 40, 41, 42, 42, 42, 42};

        int lx = lf_x[walk_phase & 7], ly = lf_y[walk_phase & 7];
        int rx = rf_x[walk_phase & 7], ry = rf_y[walk_phase & 7];

        if (py >= ly && py <= ly + 2 && px >= lx && px <= lx + 7) {
            if (py == ly && (px == lx || px == lx + 7)) return '.';
            return (py == ly) ? 'O' : 'o';
        }
        if (py >= ry && py <= ry + 2 && px >= rx && px <= rx + 7) {
            if (py == ry && px == rx) return '.';
            if (px >= rx + 6) return 'Y';
            return (py == ry + 2) ? 'o' : 'O';
        }
    }

    int by = py + bob;
    if (by < 0 || by >= TUX_H || px < 0 || px >= TUX_W) return '.';
    char c = g_tux_hd[by][px];

    if (blinking && by >= 10 && by <= 14 && px >= 34 && px <= 42) {
        if (c == 'W' || c == 'P' || c == 'G') {
            return (by == 12) ? 'L' : 'k';
        }
    }
    return c;
}

static bool tux_color_lookup(char code, RGB *out) {
    switch (code) {
        case 'K': *out = rgb(14, 17, 24);    return true;
        case 'k': *out = rgb(26, 32, 44);    return true;
        case 'D': *out = rgb(46, 56, 76);    return true;
        case 'L': *out = rgb(72, 88, 118);   return true;
        case 'H': *out = rgb(104, 124, 158); return true;
        case 'W': *out = rgb(252, 253, 255); return true;
        case 'w': *out = rgb(236, 241, 248); return true;
        case 'S': *out = rgb(202, 214, 230); return true;
        case 's': *out = rgb(154, 168, 192); return true;
        case 'P': *out = rgb(8, 10, 14);     return true;
        case 'G': *out = rgb(255, 255, 255); return true;
        case 'Y': *out = rgb(255, 206, 72);  return true;
        case 'O': *out = rgb(255, 140, 24);  return true;
        case 'o': *out = rgb(204, 82, 0);    return true;
        case 'r': *out = rgb(132, 46, 0);    return true;
        case 'B': *out = rgb(196, 104, 50);  return true;
        case 'p': *out = rgb(219, 125, 68);  return true;
        case 'd': *out = rgb(156, 77, 32);   return true;
        case 'b': *out = rgb(99, 44, 14);    return true;
        case 'T': *out = rgb(232, 189, 136); return true;
        case 't': *out = rgb(166, 116, 61);  return true;
        case 'U': *out = rgb(247, 209, 84);  return true;
        case 'M': *out = rgb(181, 118, 58);  return true;
        case 'm': *out = rgb(105, 62, 22);   return true;
        default:  return false;
    }
}

/* -------------------------------------------------------------------------- */
/* High-Contrast Parallax Layer Heightfields & Multi-Column Landmarks         */
/* -------------------------------------------------------------------------- */

/* Layer 3 (Speed 4.5 cols/s): Far Distant Snow-Capped Alpine Peaks */
static float layer3_mountain_height(float wx, int rows, float *out_slope) {
    float base = (float)rows * 0.42f;
    float amp  = (float)rows * 0.18f;
    float p1 = 1.0f - fabsf(fast_sinf(wx * 0.011f));
    float p2 = 1.0f - fabsf(fast_sinf(wx * 0.024f + 1.4f));
    float h  = base - (p1 * 0.62f + p2 * 0.38f) * amp;

    float wx2 = wx + 1.0f;
    float p1_n = 1.0f - fabsf(fast_sinf(wx2 * 0.011f));
    float p2_n = 1.0f - fabsf(fast_sinf(wx2 * 0.024f + 1.4f));
    float h2   = base - (p1_n * 0.62f + p2_n * 0.38f) * amp;
    *out_slope = h2 - h;
    return h;
}

/* Layer 4 (Speed 10.5 cols/s): Distant Terraced Canyon Buttes & Mesas */
static float layer4_butte_height(float wx, int rows, float *out_slope) {
    float base = (float)rows * 0.49f;
    float amp  = (float)rows * 0.12f;
    float wave = fast_sinf(wx * 0.015f + 2.2f) * 0.65f + fast_sinf(wx * 0.035f) * 0.35f;
    float plateau = (wave > 0.10f) ? (0.28f + floorf(wave * 4.0f) * 0.14f) : (wave * 0.9f);
    float y1 = base - plateau * amp;

    float wx2 = wx + 1.0f;
    float w2 = fast_sinf(wx2 * 0.015f + 2.2f) * 0.65f + fast_sinf(wx2 * 0.035f) * 0.35f;
    float p2 = (w2 > 0.10f) ? (0.28f + floorf(w2 * 4.0f) * 0.14f) : (w2 * 0.9f);
    float y2 = base - p2 * amp;
    *out_slope = y2 - y1;
    return y1;
}

/* Layer 5 (Speed 21.0 cols/s): Mid-Distant Giant Conifer Forest Ridge */
static float layer5_forest_hill_height(float wx, int rows, float *out_slope) {
    float base = (float)rows * 0.56f;
    float amp  = (float)rows * 0.09f;
    float h1 = fast_sinf(wx * 0.018f + 0.6f) * 0.55f
             + fast_sinf(wx * 0.042f + 2.1f) * 0.35f;
    float y1 = base + h1 * amp;

    float wx2 = wx + 1.0f;
    float h2 = fast_sinf(wx2 * 0.018f + 0.6f) * 0.55f
             + fast_sinf(wx2 * 0.042f + 2.1f) * 0.35f;
    float y2 = base + h2 * amp;
    *out_slope = y2 - y1;
    return y1;
}

/* Layer 6 (Speed 38.0 cols/s): Midground Stepped Dark-Ink Cliff Overhangs */
static float layer6_cliff_mesa_height(float wx, int rows) {
    float base = (float)rows * 0.63f;
    float amp  = (float)rows * 0.075f;
    float wave = fast_sinf(wx * 0.016f) * 0.60f + (noise1d(wx * 0.028f + 5.0f) - 0.5f) * 0.40f;
    float stepped = floorf(wave * 4.0f) / 4.0f;
    return base + (wave * 0.5f + stepped * 0.5f) * amp;
}

/* Layer 7 (Speed 64.0 cols/s): Tux's Rolling Meadow Trail & Landmarks */
static float layer7_meadow_trail_height(float wx, int rows, float *out_slope) {
    float base = (float)rows * 0.70f;
    float amp  = (float)rows * 0.055f;
    float h1 = fast_sinf(wx * 0.014f + 3.1f) * 0.55f
             + fast_sinf(wx * 0.032f + 0.8f) * 0.30f;
    float y1 = base + h1 * amp;

    float wx2 = wx + 1.0f;
    float h2 = fast_sinf(wx2 * 0.014f + 3.1f) * 0.55f
             + fast_sinf(wx2 * 0.032f + 0.8f) * 0.30f;
    float y2 = base + h2 * amp;
    *out_slope = y2 - y1;
    return y1;
}

/* Layer 8 (Speed 110.0 cols/s): Near-Camera Foreground Spires, Reeds & Pillars */
static float layer8_fg_spire_height(float fg_wx, float wind_gust, int rows) {
    float base = (float)rows * 0.85f;
    float amp  = (float)rows * 0.14f;
    float sway = wind_gust * 1.3f;
    float x_swayed = fg_wx + sway;
    float cluster = noise1d(fg_wx * 0.045f) - 0.5f;
    float spire   = noise1d(x_swayed * 0.24f + 19.1f) - 0.5f;
    float teeth   = fabsf(fast_sinf(x_swayed * 0.34f)) * 0.50f;
    /* Every ~115 columns, a tall foreground rock pillar juts higher for unmistakable foreground parallax */
    int pillar_mod = ((int)floorf(fg_wx) % 115 + 115) % 115;
    float tall_pillar = (pillar_mod >= 50 && pillar_mod <= 58)
                      ? (1.0f - (float)abs(pillar_mod - 54) / 5.0f) * 0.85f
                      : 0.0f;
    return base + (cluster * 0.60f + spire * 0.60f - teeth * 0.45f - tall_pillar) * amp;
}

static inline float sample_wind_wave(float wx, int y, double elapsed) {
    float phase1 = wx * 0.050f - (float)elapsed * 9.0f + (float)y * 0.14f;
    float phase2 = wx * 0.110f - (float)elapsed * 14.0f - (float)y * 0.08f;
    return fast_sinf(phase1) * 0.65f + fast_sinf(phase2) * 0.35f;
}

/* -------------------------------------------------------------------------- */
/* Fast, Discrete-Palette, High-Contrast 8-Layer Parallax Scene Renderer      */
/* -------------------------------------------------------------------------- */

static void render_scene(
    Cell *grid, int cols, int rows,
    double elapsed, const Palette *pal, bool show_tux
) {
    /* 0. Two-Zone Sky Backdrop + Twinkling Stars & Cirrus (Speed 1.2 cols/s) */
    int sky_split_y = (int)(rows * 0.24f);
    int sky_limit_y = (int)(rows * 0.50f);
    int star_scroll = (int)(elapsed * 1.2);
    int twinkle_tick = (int)(elapsed * 2.5);

    for (int y = 0; y < rows; y++) {
        RGB row_bg = (y < sky_split_y) ? pal->sky_zenith : pal->sky_horizon;
        Cell *row = &grid[y * cols];
        for (int x = 0; x < cols; x++) {
            row[x].ch = ' ';
            row[x].fg = row_bg;
            row[x].bg = row_bg;
        }
        if (y >= 1 && y < sky_limit_y) {
            for (int x = 0; x < cols; x++) {
                uint32_t h = hash2i(x + star_scroll, y);
                if ((h & 0x1FF) == 0) {
                    bool twinkle = ((twinkle_tick + (int)(h >> 9)) & 3) == 0;
                    row[x].ch = twinkle ? '+' : ((h & 0x200) ? '.' : '\'');
                    row[x].fg = twinkle ? pal->star_bright : pal->star_dim;
                }
            }
        }
    }

    /* Animated distant V-bird flocks gliding across the sky (Speed 5.0 cols/s) */
    int bird_period = cols + 140;
    int flap_tick = (int)(elapsed * 6.0);
    for (int flock = 0; flock < 3; flock++) {
        int fx = bird_period - (((int)(elapsed * (5.0 + flock * 1.4)) + flock * 165) % bird_period) - 24;
        int fy = 3 + (flock * 6) % (rows > 45 ? (rows / 5) : 6);
        for (int b = 0; b < 5; b++) {
            int bx = fx + b * 4 + (b & 1);
            int by = fy + (b % 2 == 0 ? 0 : 1);
            if (bx >= 0 && bx + 2 < cols && by >= 1 && by < rows) {
                int flap = (flap_tick + b) % 3;
                grid[by * cols + bx].ch     = (flap == 0) ? '\\' : (flap == 1 ? '-' : '/');
                grid[by * cols + bx + 1].ch = 'v';
                grid[by * cols + bx + 2].ch = (flap == 0) ? '/' : (flap == 1 ? '-' : '\\');
                grid[by * cols + bx].fg     = pal->cloud_near_lit;
                grid[by * cols + bx + 1].fg = pal->cloud_near_lit;
                grid[by * cols + bx + 2].fg = pal->cloud_near_lit;
            }
        }
    }

    /* ---------------------------------------------------------------------- */
    /* Layers 1 & 2 (Speeds 4.0 & 12.5 cols/s): Far & Near Shaded Clouds      */
    /* ---------------------------------------------------------------------- */
    int sky_rows = (int)(rows * 0.40f);
    if (sky_rows < 12) sky_rows = 12;
    int cloud_period = (cols > 220 ? cols : 220) + 100;
    int num_clouds = (cols >= 320) ? 10 : 6;

    for (int pass = 0; pass < 2; pass++) {
        for (int idx = 0; idx < num_clouds; idx++) {
            bool is_near = (idx & 1) != 0;
            if ((pass == 0 && is_near) || (pass == 1 && !is_near)) continue;

            const CloudCluster *c = &g_clouds[idx % NUM_CLOUDS];
            float speed = is_near ? (12.5f + (float)(idx % 3) * 1.8f)
                                  : (4.0f + (float)(idx % 3) * 0.7f);
            int offset_x = idx * (cloud_period / num_clouds) + (idx * 41);
            int cx = cloud_period - (((int)(elapsed * speed) + offset_x) % cloud_period) - c->width;
            int max_cy = sky_rows - c->height - 2;
            if (max_cy < 2) max_cy = 2;
            int cy = 2 + ((idx * 11 + 5) % max_cy);

            for (int ry = 0; ry < c->height; ry++) {
                int sy = cy + ry;
                if (sy < 0 || sy >= rows) continue;
                RGB row_fg = !is_near ? pal->cloud_far
                           : (ry < 4) ? pal->cloud_near_lit
                           : (ry < 7) ? pal->cloud_near_mid
                                      : pal->cloud_near_rim;

                const char *row_str = c->rows[ry];
                for (int rx = 0; row_str[rx] != '\0'; rx++) {
                    unsigned char u = (unsigned char)row_str[rx];
                    int sx = cx + rx;
                    if (u != ' ' && sx >= 0 && sx < cols) {
                        grid[sy * cols + sx].ch = u;
                        grid[sy * cols + sx].fg = row_fg;
                    }
                }
            }
        }
    }

    /* ---------------------------------------------------------------------- */
    /* Parallax Scroll Offsets (25:1 Speed Progression Across Terrain Planes) */
    /* ---------------------------------------------------------------------- */
    int l3_wx = (int)floorf((float)(elapsed * 4.5));   /* Layer 3: Far Alpine Mountains */
    int l4_wx = (int)floorf((float)(elapsed * 10.5));  /* Layer 4: Canyon Buttes & Mesas */
    int l5_wx = (int)floorf((float)(elapsed * 21.0));  /* Layer 5: Giant Conifer Forest */
    int l6_wx = (int)floorf((float)(elapsed * 38.0));  /* Layer 6: Stepped Cliff Overhangs */
    int l7_wx = (int)floorf((float)(elapsed * 64.0));  /* Layer 7: Tux's Meadow Trail */
    int l8_wx = (int)floorf((float)(elapsed * 110.0)); /* Layer 8: Near-Camera Foreground */

    int wind_scroll = (int)(elapsed * 44.0);

    for (int x = 0; x < cols; x++) {
        int wx3_i = x + l3_wx;
        int wx4_i = x + l4_wx;
        int wx5_i = x + l5_wx;
        int wx6_i = x + l6_wx;
        int wx7_i = x + l7_wx;
        int wx8_i = x + l8_wx;

        float mtn_slope = 0.0f, butte_slope = 0.0f, forest_slope = 0.0f, meadow_slope = 0.0f;
        int y3_mtn    = (int)floorf(layer3_mountain_height((float)wx3_i, rows, &mtn_slope));
        int y4_butte  = (int)floorf(layer4_butte_height((float)wx4_i, rows, &butte_slope));
        int y5_forest = (int)floorf(layer5_forest_hill_height((float)wx5_i, rows, &forest_slope));
        int y6_cliff  = (int)floorf(layer6_cliff_mesa_height((float)(wx6_i & ~1), rows));
        int y7_trail  = (int)floorf(layer7_meadow_trail_height((float)wx7_i, rows, &meadow_slope));

        /* Quantize foreground spire height by 2-column clusters to cut SGR transitions in half */
        float col_wind = sample_wind_wave((float)wx7_i, y7_trail + 8, elapsed);
        int y8_fg     = (int)floorf(layer8_fg_spire_height((float)(wx8_i & ~1), col_wind, rows));

        if (y3_mtn < 2) y3_mtn = 2;
        if (y4_butte < 4) y4_butte = 4;
        if (y5_forest < 6) y5_forest = 6;
        if (y6_cliff < 8) y6_cliff = 8;
        if (y7_trail < 12) y7_trail = 12;
        if (y8_fg < y7_trail + 5) y8_fg = y7_trail + 5;
        if (y8_fg >= rows) y8_fg = rows - 1;

        /* ------------------------------------------------------------------ */
        /* Layer 3 (Speed 4.5 cols/s): Far Distant Shaded Alpine Mountains    */
        /* ------------------------------------------------------------------ */
        int y3_end = (y4_butte < y5_forest) ? y4_butte : y5_forest;
        if (y3_end > rows) y3_end = rows;
        uint32_t h3_col = hash2i(wx3_i >> 1, 11);
        for (int y = y3_mtn; y < y3_end; y++) {
            int d = y - y3_mtn;
            uint32_t h = h3_col ^ (uint32_t)(y * 2654435761U);
            Cell *cell = &grid[y * cols + x];
            cell->bg = pal->mtn_bg;

            if (d == 0) {
                cell->ch = (mtn_slope < -0.05f) ? '/' : (mtn_slope > 0.05f ? '\\' : '^');
                cell->fg = pal->mtn_ridge;
            } else {
                /* Row-coherent fg color across Layer 3; slope shading via pure ASCII density */
                cell->fg = ((y & 3) == 0) ? pal->mtn_lit : pal->mtn_shade;
                if (mtn_slope > 0.0f) {
                    static const char mtn_dark_g[8] = {'\\', '|', ':', '#', '\\', 'X', ':', '|'};
                    cell->ch = (uint32_t)mtn_dark_g[(h >> 12) & 7];
                } else {
                    static const char mtn_lit_g[8] = {'/', '.', ':', '\'', '/', ' ', '.', '/'};
                    cell->ch = (d <= 2) ? '/' : (uint32_t)mtn_lit_g[(h >> 12) & 7];
                }
            }
        }

        /* ------------------------------------------------------------------ */
        /* Layer 4 (Speed 10.5 cols/s): Distant Terraced Canyon Buttes        */
        /* ------------------------------------------------------------------ */
        int y4_end = (y5_forest < y6_cliff) ? y5_forest : y6_cliff;
        if (y4_end > rows) y4_end = rows;
        uint32_t h4_col = hash2i(wx4_i >> 1, 101);
        for (int y = y4_butte; y < y4_end; y++) {
            int d = y - y4_butte;
            uint32_t h = h4_col ^ (uint32_t)(y * 2246822519U);
            Cell *cell = &grid[y * cols + x];
            cell->bg = pal->butte_bg;

            if (d == 0) {
                cell->ch = (fabsf(butte_slope) < 0.04f) ? '=' : (butte_slope < 0.0f ? '/' : '\\');
                cell->fg = pal->butte_lit;
            } else if ((y & 3) == 0) {
                /* Horizontal rock strata use world row `y` so the entire row shares `butte_lit`! */
                static const char stria_g[8] = {'=', '-', ':', '=', '-', '=', '.', ':'};
                cell->ch = (uint32_t)stria_g[(h >> 12) & 7];
                cell->fg = pal->butte_lit;
            } else {
                static const char face_g[8] = {'|', ':', '.', '/', '\\', ' ', ':', '|'};
                cell->ch = (uint32_t)face_g[(h >> 12) & 7];
                cell->fg = pal->butte_shade;
            }
        }

        /* ------------------------------------------------------------------ */
        /* Layer 5 (Speed 21.0 cols/s): Giant Conifer Trees & Forest Ridge    */
        /* ------------------------------------------------------------------ */
        int tree_slot = wx5_i / 24;
        int tree_rx   = (wx5_i % 24 + 24) % 24;
        uint32_t th   = hash2i(tree_slot, 333);
        int max_tree_h = 5 + (int)(th & 7); /* 5..12 rows tall */
        int dist_center = abs(tree_rx - 12);
        int tree_col_h = (dist_center <= 4) ? (max_tree_h - dist_center * 2) : 0;
        if (tree_col_h < 0) tree_col_h = 0;

        int y5_start = y5_forest - tree_col_h;
        if (y5_start < 4) y5_start = 4;
        int y5_end = (y6_cliff < y7_trail) ? y6_cliff : y7_trail;
        if (y5_end > rows) y5_end = rows;

        uint32_t h5_col = hash2i(wx5_i >> 1, 251);
        for (int y = y5_start; y < y5_end; y++) {
            Cell *cell = &grid[y * cols + x];
            if (y < y5_forest) {
                /* Draw tree canopy over the existing backdrop without changing row `bg`! */
                cell->fg = pal->tree_lit;
                if (tree_rx == 12) {
                    cell->ch = (y == y5_start) ? '^' : '|';
                } else if (tree_rx < 12) {
                    cell->ch = '/';
                } else {
                    cell->ch = '\\';
                }
            } else {
                uint32_t h = h5_col ^ (uint32_t)(y * 3266489917U);
                cell->bg = pal->forest_bg;
                static const char pine_slope_g[16] = {
                    '/', '\\', '|', '#', '*', '+', '/', '^',
                    '<', '>', '/', '\\', ':', '#', '|', '.'
                };
                cell->ch = (uint32_t)pine_slope_g[(h >> 12) & 15];
                /* Row-coherent fg color across Layer 5 */
                cell->fg = ((y & 3) == 0) ? pal->tree_lit : (((y & 1) == 0) ? pal->tree_mid : pal->tree_shade);
            }
        }

        /* ------------------------------------------------------------------ */
        /* Layer 6 (Speed 38.0 cols/s): Accent-Rimmed Stepped Cliff Overhangs */
        /* ------------------------------------------------------------------ */
        int y6_end = (y7_trail < rows) ? y7_trail : rows;
        uint32_t h6_col = hash2i(wx6_i >> 2, 401);
        bool is_overhang_void = ((h6_col >> 8) & 7) < 3;
        for (int y = y6_cliff; y < y6_end; y++) {
            int d = y - y6_cliff;
            Cell *cell = &grid[y * cols + x];
            cell->bg = pal->cliff_ink;

            if (d == 0) {
                static const char mesa_rim[8] = {'=', '#', 'X', '=', '=', '<', '>', '#'};
                cell->ch = (uint32_t)mesa_rim[(h6_col + (uint32_t)y) & 7];
                cell->fg = pal->cliff_rim;
            } else if (d >= 2 && d <= 5 && is_overhang_void) {
                cell->ch = ' ';
                cell->fg = pal->cliff_ink;
            } else {
                uint32_t h = h6_col ^ (uint32_t)(y * 668265263U);
                static const char cliff_g[8] = {'#', 'X', '=', '%', '<', '>', ':', 'X'};
                cell->ch = (uint32_t)cliff_g[(h >> 12) & 7];
                cell->fg = ((y & 1) == 0) ? pal->cliff_rock_hi : pal->cliff_rock_dim;
            }
        }

        /* ------------------------------------------------------------------ */
        /* Layer 7 (Speed 64.0 cols/s): Tux's Meadow Trail & Large Landmarks  */
        /* ------------------------------------------------------------------ */
        int landmark_slot = wx7_i / 56;
        int landmark_rx   = (wx7_i % 56 + 56) % 56;
        uint32_t lm_hash  = hash2i(landmark_slot, 777);
        int lm_type       = lm_hash & 3;

        if (lm_type == 0 && landmark_rx >= 16 && landmark_rx <= 24) {
            /* Tall 7-row Shaded Stone Trail Cairn / Lantern (drawn over existing bg) */
            int cw = landmark_rx - 20;
            for (int cy = y7_trail - 7; cy < y7_trail; cy++) {
                if (cy < 2 || cy >= rows) continue;
                int half_w = (cy >= y7_trail - 2) ? 4 : (cy >= y7_trail - 4 ? 3 : (cy >= y7_trail - 6 ? 2 : 1));
                if (abs(cw) <= half_w) {
                    grid[cy * cols + x].ch = (cy == y7_trail - 7) ? '^' : (cw < 0 ? '/' : '#');
                    grid[cy * cols + x].fg = (cy == y7_trail - 5 && abs(cw) <= 1) ? pal->cliff_rim : pal->cliff_rock_hi;
                }
            }
        } else if (lm_type == 1 && landmark_rx >= 18 && landmark_rx <= 25) {
            /* Tall Wooden Trail Signpost with Accent Banner */
            for (int sy = y7_trail - 8; sy < y7_trail; sy++) {
                if (sy < 2 || sy >= rows) continue;
                if (landmark_rx == 20) {
                    grid[sy * cols + x].ch = '|';
                    grid[sy * cols + x].fg = pal->cliff_rim;
                } else if ((sy == y7_trail - 7 || sy == y7_trail - 6) && landmark_rx >= 20) {
                    grid[sy * cols + x].ch = (landmark_rx == 25) ? '>' : '=';
                    grid[sy * cols + x].fg = pal->grass_wind;
                }
            }
        } else if (lm_type == 2 && landmark_rx >= 14 && landmark_rx <= 26) {
            /* Large Shaded Trailside Boulder */
            int bw = landmark_rx - 20;
            for (int by = y7_trail - 4; by < y7_trail; by++) {
                if (by < 2 || by >= rows) continue;
                int max_w = (by <= y7_trail - 3) ? 3 : 6;
                if (abs(bw) <= max_w) {
                    grid[by * cols + x].ch = (bw < 0) ? '/' : '#';
                    grid[by * cols + x].fg = (bw < 0) ? pal->cliff_rock_hi : pal->cliff_rock_dim;
                }
            }
        }

        /* 4-column coherent grass cluster hash for smooth, low-bandwidth 64 cols/s motion */
        uint32_t h7_cluster = hash2i(wx7_i >> 2, 901);
        uint32_t base_slash = (meadow_slope > 0.16f) ? '\\' : '/';
        bool is_step_band = ((h7_cluster >> 6) & 7) == 0;

        for (int y = y7_trail; y < y8_fg; y++) {
            int d = y - y7_trail;
            Cell *cell = &grid[y * cols + x];
            cell->bg = pal->meadow_bg;

            if (d == 0) {
                static const char trail_crest[8] = {'=', '/', '#', '-', '<', '>', '=', '/'};
                cell->ch = (uint32_t)trail_crest[(h7_cluster + (uint32_t)y) & 7];
                cell->fg = pal->cliff_rim;
                continue;
            }

            if (d > 3 && ((y & 3) == 0) && is_step_band) {
                static const char step_g[8] = {'#', 'X', '=', '#', '<', '>', '#', '='};
                cell->ch = (uint32_t)step_g[(h7_cluster + (uint32_t)y) & 7];
                cell->fg = pal->cliff_rock_hi;
                continue;
            }

            /*
             * Wide 24-column diagonal wind bands (`wind_band`) so `fg` only switches
             * 3-4 times across the entire 420-column row while creating sweeping wind gusts!
             */
            int wind_phase = ((wx7_i - wind_scroll + y * 6) >> 4) & 3;
            uint32_t h = h7_cluster ^ (uint32_t)(y * 1274126177U);

            if (wind_phase == 0) {
                static const char gust_g[8] = {'-', '-', '<', '=', '/', '-', '<', '='};
                cell->ch = (uint32_t)gust_g[(h >> 12) & 7];
                cell->fg = pal->grass_wind;
            } else if (wind_phase == 1) {
                static const char breeze_g[8] = {'/', '/', '-', '/', '<', '/', '-', '>'};
                char ch = breeze_g[(h >> 12) & 7];
                cell->ch = (ch == '/') ? base_slash : (uint32_t)ch;
                cell->fg = pal->grass_hi;
            } else {
                static const char calm_g[8] = {'/', '/', '/', '-', '/', ':', '/', '.'};
                char ch = calm_g[(h >> 12) & 7];
                cell->ch = (ch == '/') ? base_slash : (uint32_t)ch;
                cell->fg = pal->grass_mid;
            }
        }

        /* ------------------------------------------------------------------ */
        /* Layer 8 (Speed 110.0 cols/s): Near-Camera Foreground Spires        */
        /* ------------------------------------------------------------------ */
        uint32_t fh_cluster = hash2i(wx8_i >> 2, 1301);
        bool has_reed_shaft = ((fh_cluster >> 4) & 3) == 0;
        int reed_max_d = 4 + (int)((fh_cluster >> 8) & 15);

        for (int y = y8_fg; y < rows; y++) {
            int dist_fg = y - y8_fg;
            Cell *cell = &grid[y * cols + x];
            cell->bg = pal->fg_ink;

            if (dist_fg == 0) {
                static const char spire_tip[8] = {'#', 'X', '|', '#', '/', '\\', '=', '^'};
                cell->ch = (uint32_t)spire_tip[(fh_cluster + (uint32_t)y) & 7];
                cell->fg = pal->fg_rim;
            } else if (has_reed_shaft && dist_fg <= reed_max_d) {
                static const char reed_tex[8] = {'#', '|', 'X', ':', '|', '#', '=', '|'};
                cell->ch = (uint32_t)reed_tex[(fh_cluster + (uint32_t)y) & 7];
                cell->fg = pal->fg_reed;
            } else {
                cell->ch = ' ';
                cell->fg = pal->fg_ink;
            }
        }
    }

    /* ---------------------------------------------------------------------- */
    /* Fast Wind-Blown Leaves / Embers / Seeds Sweeping Across the Scene      */
    /* ---------------------------------------------------------------------- */
    int num_motes = (cols >= 300) ? 24 : 14;
    for (int mi = 0; mi < num_motes; mi++) {
        float m_speed = 55.0f + (float)(mi % 6) * 9.0f;
        int mx = cols - 1 - (((int)(elapsed * m_speed) + mi * 53) % (cols + 30));
        float wave_y = fast_sinf((float)elapsed * 4.5f + (float)mi * 1.7f) * 2.5f;
        int my_base = (int)(rows * 0.44f) + ((mi * 23) % (int)(rows * 0.40f));
        int my = my_base + (int)roundf(wave_y);
        if (mx >= 0 && mx < cols && my >= 2 && my < rows - 4) {
            Cell *mc = &grid[my * cols + mx];
            if (!rgb_eq(mc->bg, pal->cliff_ink) && !rgb_eq(mc->bg, pal->fg_ink)) {
                static const char mote_g[4] = {'~', '\'', '*', '.'};
                mc->ch = (uint32_t)mote_g[(mi + (int)(elapsed * 7.0)) & 3];
                mc->fg = pal->grass_wind;
            }
        }
    }

    /* ---------------------------------------------------------------------- */
    /* High-Definition Multi-Shaded Linux Tux Hiker                           */
    /* ---------------------------------------------------------------------- */
    if (show_tux && cols >= 60 && rows >= 28) {
        int tux_cell_w = TUX_W;
        int tux_cell_h = TUX_H / 2;

        int tux_x = (cols - tux_cell_w) / 2;
        float ground_wx = (float)(tux_x + tux_cell_w / 2 + l7_wx);
        float trail_slope = 0.0f;
        float trail_at_tux = layer7_meadow_trail_height(ground_wx, rows, &trail_slope);

        int meadow_foot_y = (int)floorf(trail_at_tux) + (int)(rows * 0.13f);
        if (meadow_foot_y + 4 >= rows) meadow_foot_y = rows - 5;
        int tux_top_y = meadow_foot_y - tux_cell_h;
        if (tux_top_y < 1) tux_top_y = 1;

        int walk_phase = ((int)(elapsed * 10.0)) & 7;
        bool blinking  = (((int)(elapsed * 10.0)) % 48) == 0;

        /* 1. Discrete elliptical ground contact shadow under Tux's feet */
        for (int sy_off = -1; sy_off <= 1; sy_off++) {
            int sh_y = meadow_foot_y + sy_off;
            if (sh_y < 0 || sh_y >= rows) continue;
            int half_span = (sy_off == 0) ? 15 : 10;
            for (int sx_off = -half_span; sx_off <= half_span; sx_off++) {
                int sh_x = tux_x + 32 + sx_off;
                if (sh_x < 0 || sh_x >= cols) continue;
                Cell *sc = &grid[sh_y * cols + sh_x];
                sc->bg = pal->cliff_ink;
                sc->fg = pal->cliff_rock_dim;
            }
        }

        /* 2. Animated trail dust puffs kicking up behind Tux's webbed feet */
        for (int dp = 0; dp < 5; dp++) {
            int dx = tux_x + 19 - dp * 3 - ((int)(elapsed * 20.0) % 3);
            int dy = meadow_foot_y - 1 - ((dp + walk_phase) & 1);
            if (dx >= 0 && dx < cols && dy >= 0 && dy < rows) {
                static const char dust_g[5] = {'*', ',', '\'', '.', '~'};
                grid[dy * cols + dx].ch = (uint32_t)dust_g[(dp + walk_phase) % 5];
                grid[dy * cols + dx].fg = pal->grass_wind;
            }
        }

        /* 3. Composite multi-shaded Tux subpixels */
        for (int cy = 0; cy < tux_cell_h; cy++) {
            int sy = tux_top_y + cy;
            if (sy < 0 || sy >= rows) continue;

            for (int cx = 0; cx < tux_cell_w; cx++) {
                int sx = tux_x + cx;
                if (sx < 0 || sx >= cols) continue;

                char c_top = sample_tux_hd(cx, cy * 2, walk_phase, blinking);
                char c_bot = sample_tux_hd(cx, cy * 2 + 1, walk_phase, blinking);

                if (c_top == '.' && c_bot == '.') continue;

                Cell *dst = &grid[sy * cols + sx];

                if (c_top == '~' && c_bot == '~') {
                    dst->ch = ' ';
                    dst->fg = dst->bg;
                    continue;
                }

                RGB col_top, col_bot;
                bool has_top = tux_color_lookup(c_top, &col_top);
                bool has_bot = tux_color_lookup(c_bot, &col_bot);

                if (!has_top && !has_bot) {
                    dst->ch = ' ';
                    dst->fg = dst->bg;
                    continue;
                }

                RGB halo_bg = dst->bg;

                if (has_top && has_bot) {
                    if (rgb_eq(col_top, col_bot)) {
                        dst->ch = 0x2588; /* █ */
                        dst->fg = col_top;
                        dst->bg = col_top;
                    } else {
                        dst->ch = 0x2580; /* ▀ */
                        dst->fg = col_top;
                        dst->bg = col_bot;
                    }
                } else if (has_top && !has_bot) {
                    dst->ch = 0x2580; /* ▀ */
                    dst->fg = col_top;
                    dst->bg = halo_bg;
                } else {
                    dst->ch = 0x2584; /* ▄ */
                    dst->fg = col_bot;
                    dst->bg = halo_bg;
                }
            }
        }
    }
}

/* -------------------------------------------------------------------------- */
/* Fast Differential Run-Merged Terminal Emitter                              */
/* -------------------------------------------------------------------------- */

static int encode_utf8(uint32_t cp, char *out) {
    if (cp < 0x80) {
        out[0] = (char)cp;
        return 1;
    } else if (cp < 0x800) {
        out[0] = (char)(0xC0 | (cp >> 6));
        out[1] = (char)(0x80 | (cp & 0x3F));
        return 2;
    } else {
        out[0] = (char)(0xE0 | (cp >> 12));
        out[1] = (char)(0x80 | ((cp >> 6) & 0x3F));
        out[2] = (char)(0x80 | (cp & 0x3F));
        return 3;
    }
}

static inline char *append_u8(char *p, uint8_t v) {
    if (v >= 100) {
        *p++ = (char)('0' + v / 100);
        v %= 100;
        *p++ = (char)('0' + v / 10);
        *p++ = (char)('0' + v % 10);
    } else if (v >= 10) {
        *p++ = (char)('0' + v / 10);
        *p++ = (char)('0' + v % 10);
    } else {
        *p++ = (char)('0' + v);
    }
    return p;
}

static char *append_uint(char *p, int v) {
    char tmp[12];
    int n = 0;
    if (v <= 0) {
        *p++ = '0';
        return p;
    }
    while (v > 0) {
        tmp[n++] = (char)('0' + (v % 10));
        v /= 10;
    }
    while (n > 0) {
        *p++ = tmp[--n];
    }
    return p;
}

static void flush_frame(
    const Cell *grid, Cell *prev_grid, bool force_full,
    int cols, int rows, char *out_buf
) {
    char *p = out_buf;
    memcpy(p, "\033[?2026h", 8);
    p += 8;

    bool has_fg = false, has_bg = false;
    RGB cur_fg = {0, 0, 0}, cur_bg = {0, 0, 0};
    int cur_x = -1, cur_y = -1;

    for (int y = 0; y < rows; y++) {
        const Cell *row = &grid[y * cols];
        Cell *prow = &prev_grid[y * cols];
        int x = 0;
        while (x < cols) {
            if (!force_full && cell_eq(row[x], prow[x])) {
                /*
                 * Smart Run-Merging:
                 * If the cursor is ALREADY at (y, x), check how small the gap of
                 * unchanged cells is. If another changed cell follows within <= 8
                 * columns and the unchanged cells share the current bg/fg, writing
                 * those 1..8 ASCII bytes directly is smaller and much faster for
                 * the terminal VT parser than emitting a 10-byte `\033[row;colH`!
                 */
                if (cur_y == y && cur_x == x && has_bg) {
                    int gap = 0;
                    bool same_colors = true;
                    while (x + gap < cols && gap <= 8 && cell_eq(row[x + gap], prow[x + gap])) {
                        const Cell *gc = &row[x + gap];
                        if (gc->ch != 0x2588 && !rgb_eq(gc->bg, cur_bg)) {
                            same_colors = false;
                            break;
                        }
                        if (gc->ch != ' ' && (!has_fg || !rgb_eq(gc->fg, cur_fg))) {
                            same_colors = false;
                            break;
                        }
                        gap++;
                    }
                    if (!same_colors || gap > 8 || x + gap >= cols) {
                        x += (gap > 0 ? gap : 1);
                        continue;
                    }
                    /* Bridge the short gap directly in the current text stream */
                } else {
                    x++;
                    continue;
                }
            }

            const Cell *c = &row[x];
            prow[x] = *c;

            if (cur_y != y || cur_x != x) {
                *p++ = '\033';
                *p++ = '[';
                p = append_uint(p, y + 1);
                *p++ = ';';
                p = append_uint(p, x + 1);
                *p++ = 'H';
                cur_y = y;
                cur_x = x;
            }

            /* Full block `█` (0x2588) covers the entire cell with `fg`, so `bg` is invisible */
            if (c->ch != 0x2588 && (!has_bg || !rgb_eq(c->bg, cur_bg))) {
                memcpy(p, "\033[48;2;", 7);
                p += 7;
                p = append_u8(p, c->bg.r);
                *p++ = ';';
                p = append_u8(p, c->bg.g);
                *p++ = ';';
                p = append_u8(p, c->bg.b);
                *p++ = 'm';
                cur_bg = c->bg;
                has_bg = true;
            }

            /* Space `' '` covers the entire cell with `bg`, so `fg` is invisible */
            if (c->ch != ' ' && (!has_fg || !rgb_eq(c->fg, cur_fg))) {
                memcpy(p, "\033[38;2;", 7);
                p += 7;
                p = append_u8(p, c->fg.r);
                *p++ = ';';
                p = append_u8(p, c->fg.g);
                *p++ = ';';
                p = append_u8(p, c->fg.b);
                *p++ = 'm';
                cur_fg = c->fg;
                has_fg = true;
            }

            p += encode_utf8(c->ch, p);
            cur_x++;
            x++;
        }
    }

    memcpy(p, "\033[?2026l", 8);
    p += 8;

    size_t total = (size_t)(p - out_buf);
    size_t written = 0;
    while (written < total) {
        ssize_t n = write(STDOUT_FILENO, out_buf + written, total - written);
        if (n <= 0) {
            if (errno == EINTR) continue;
            g_running = 0;
            break;
        }
        written += (size_t)n;
    }
}

/* -------------------------------------------------------------------------- */
/* Built-in PPM Preview Renderer (for visual verification & screenshots)      */
/* -------------------------------------------------------------------------- */

static void dump_ppm_preview(const char *path, const Cell *grid, int cols, int rows) {
    const int cw = 4, ch = 8;
    int img_w = cols * cw;
    int img_h = rows * ch;
    FILE *f = fopen(path, "wb");
    if (!f) return;
    fprintf(f, "P6\n%d %d\n255\n", img_w, img_h);

    uint8_t *row_buf = (uint8_t *)malloc((size_t)img_w * 3);
    if (!row_buf) {
        fclose(f);
        return;
    }

    for (int y = 0; y < rows; y++) {
        for (int py = 0; py < ch; py++) {
            for (int x = 0; x < cols; x++) {
                const Cell *c = &grid[y * cols + x];
                for (int px = 0; px < cw; px++) {
                    RGB out = c->bg;
                    uint32_t cp = c->ch;
                    if (cp == 0x2588) {
                        out = c->fg;
                    } else if (cp == 0x2580) {
                        out = (py < ch / 2) ? c->fg : c->bg;
                    } else if (cp == 0x2584) {
                        out = (py >= ch / 2) ? c->fg : c->bg;
                    } else if (cp == 0x2593) {
                        if (((px + py) & 3) != 0) out = c->fg;
                    } else if (cp == 0x2592) {
                        if (((px + py) & 1) == 0) out = c->fg;
                    } else if (cp == 0x2591) {
                        if (((px + py) & 3) == 0) out = c->fg;
                    } else if (cp == 0x25A0) {
                        if (px >= 1 && px <= 2 && py >= 2 && py <= 5) out = c->fg;
                    } else if (cp == '#' || cp == 'X' || cp == 0x2021) {
                        bool ink = ((px == 1 || px == 2) && py >= 1 && py <= 6) ||
                                   ((py == 2 || py == 5) && px >= 0 && px <= 3);
                        if (ink) out = c->fg;
                    } else if (cp == '/') {
                        if (px == (3 - (py * 3) / ch)) out = c->fg;
                    } else if (cp == '\\') {
                        if (px == (py * 3) / ch) out = c->fg;
                    } else if (cp == '|') {
                        if (px == 2 && py >= 1 && py <= 6) out = c->fg;
                    } else if (cp == '-' || cp == '=' || cp == '~') {
                        if ((py == 4 || (cp == '=' && py == 2)) && px >= 0 && px <= 3) out = c->fg;
                    } else if (cp == 0x2261) {
                        if ((py == 1 || py == 4 || py == 6) && px >= 0 && px <= 3) out = c->fg;
                    } else if (cp == '<' || cp == '>') {
                        int d = abs(py - 4);
                        int tx = (cp == '<') ? (1 + d / 2) : (2 - d / 2);
                        if (px == tx && py >= 1 && py <= 6) out = c->fg;
                    } else if (cp != ' ') {
                        if (px == 1 && py >= 3 && py <= 4) out = c->fg;
                    }
                    int idx = (x * cw + px) * 3;
                    row_buf[idx + 0] = out.r;
                    row_buf[idx + 1] = out.g;
                    row_buf[idx + 2] = out.b;
                }
            }
            fwrite(row_buf, 1, (size_t)img_w * 3, f);
        }
    }
    free(row_buf);
    fclose(f);
}

/* -------------------------------------------------------------------------- */
/* CLI & Main Loop                                                            */
/* -------------------------------------------------------------------------- */

static void get_term_size(int *cols, int *rows) {
    struct winsize ws;
    if (ioctl(STDOUT_FILENO, TIOCGWINSZ, &ws) == 0 && ws.ws_col > 0 && ws.ws_row > 0) {
        *cols = ws.ws_col;
        *rows = ws.ws_row;
        return;
    }
    if (ioctl(STDIN_FILENO, TIOCGWINSZ, &ws) == 0 && ws.ws_col > 0 && ws.ws_row > 0) {
        *cols = ws.ws_col;
        *rows = ws.ws_row;
        return;
    }
    *cols = 420;
    *rows = 115;
}

static double now_sec(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static time_t theme_file_mtime(void) {
    const char *home = getenv("HOME");
    if (!home || !*home) return 0;
    char path[512];
    snprintf(path, sizeof(path), "%s/.local/state/omarchy/current/theme/colors.toml", home);
    struct stat st;
    if (stat(path, &st) == 0) return st.st_mtime;
    return 0;
}

static void print_usage(const char *prog) {
    printf("Usage: %s [options]\n\n"
           "Options:\n"
           "  --theme <omarchy|video|dark>  Color palette (default: omarchy)\n"
           "  --no-tux, --no-traveler       Hide the hiking Tux penguin\n"
           "  --fps <1-120>                 Target frame rate (default: 30)\n"
           "  --speed <float>               Scroll speed multiplier (default: 1.0)\n"
           "  --dump-ppm <file>             Render a 420x115 4K preview frame to PPM and exit\n"
           "  -h, --help                    Show this help message\n",
           prog);
}

int main(int argc, char **argv) {
    ThemeMode theme_mode = THEME_OMARCHY;
    bool show_tux = true;
    int fps = 30;
    double speed_mult = 1.0;
    const char *dump_ppm_path = NULL;
    double dump_time = 2.5;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--theme") == 0 && i + 1 < argc) {
            i++;
            if (strcmp(argv[i], "video") == 0) theme_mode = THEME_VIDEO;
            else if (strcmp(argv[i], "dark") == 0) theme_mode = THEME_DARK;
            else theme_mode = THEME_OMARCHY;
        } else if (strncmp(argv[i], "--theme=", 8) == 0) {
            const char *v = argv[i] + 8;
            if (strcmp(v, "video") == 0) theme_mode = THEME_VIDEO;
            else if (strcmp(v, "dark") == 0) theme_mode = THEME_DARK;
            else theme_mode = THEME_OMARCHY;
        } else if (strcmp(argv[i], "--no-tux") == 0 || strcmp(argv[i], "--no-traveler") == 0) {
            show_tux = false;
        } else if (strcmp(argv[i], "--fps") == 0 && i + 1 < argc) {
            fps = atoi(argv[++i]);
            if (fps < 1) fps = 1;
            if (fps > 120) fps = 120;
        } else if (strcmp(argv[i], "--speed") == 0 && i + 1 < argc) {
            speed_mult = atof(argv[++i]);
            if (speed_mult <= 0.05) speed_mult = 1.0;
        } else if (strcmp(argv[i], "--dump-ppm") == 0 && i + 1 < argc) {
            dump_ppm_path = argv[++i];
        } else if (strcmp(argv[i], "--dump-time") == 0 && i + 1 < argc) {
            dump_time = atof(argv[++i]);
        } else if (strcmp(argv[i], "-h") == 0 || strcmp(argv[i], "--help") == 0) {
            print_usage(argv[0]);
            return 0;
        }
    }

    Palette pal;
    init_palette(&pal, theme_mode);
    time_t last_theme_mtime = theme_file_mtime();

    if (dump_ppm_path) {
        int cols = 420, rows = 115;
        Cell *grid = (Cell *)calloc((size_t)(cols * rows), sizeof(Cell));
        if (!grid) return 1;
        render_scene(grid, cols, rows, dump_time, &pal, show_tux);
        dump_ppm_preview(dump_ppm_path, grid, cols, rows);
        free(grid);
        return 0;
    }

    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = handle_sig;
    sigaction(SIGINT, &sa, NULL);
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGHUP, &sa, NULL);
    sigaction(SIGQUIT, &sa, NULL);

    struct sigaction sa_winch;
    memset(&sa_winch, 0, sizeof(sa_winch));
    sa_winch.sa_handler = handle_winch;
    sigaction(SIGWINCH, &sa_winch, NULL);

    bool interactive_stdin = isatty(STDIN_FILENO);
    setup_terminal(interactive_stdin);
    atexit(restore_terminal);

    int cols = 0, rows = 0;
    Cell *grid = NULL;
    Cell *prev_grid = NULL;
    char *out_buf = NULL;
    bool force_full = true;

    double start_time = now_sec();
    double last_theme_check = start_time;
    int frame_delay_ms = 1000 / fps;

    struct pollfd pfd;
    pfd.fd = STDIN_FILENO;
    pfd.events = POLLIN;

    while (g_running) {
        double frame_start = now_sec();

        /* Live hot-reload if the user changes Omarchy theme */
        if (theme_mode == THEME_OMARCHY && (frame_start - last_theme_check) > 2.0) {
            last_theme_check = frame_start;
            time_t mt = theme_file_mtime();
            if (mt != last_theme_mtime) {
                last_theme_mtime = mt;
                init_palette(&pal, theme_mode);
                force_full = true;
            }
        }

        if (g_resized || !grid) {
            g_resized = 0;
            int nc = 0, nr = 0;
            get_term_size(&nc, &nr);
            if (nc != cols || nr != rows || !grid) {
                cols = nc;
                rows = nr;
                free(grid);
                free(prev_grid);
                free(out_buf);
                grid = (Cell *)calloc((size_t)(cols * rows), sizeof(Cell));
                prev_grid = (Cell *)calloc((size_t)(cols * rows), sizeof(Cell));
                out_buf = (char *)malloc((size_t)(cols * rows) * 64 + 1024);
                if (!grid || !prev_grid || !out_buf) break;
                force_full = true;
            }
        }

        double elapsed = (frame_start - start_time) * speed_mult;
        render_scene(grid, cols, rows, elapsed, &pal, show_tux);
        flush_frame(grid, prev_grid, force_full, cols, rows, out_buf);
        force_full = false;

        double frame_spent_ms = (now_sec() - frame_start) * 1000.0;
        int wait_ms = frame_delay_ms - (int)frame_spent_ms;
        if (wait_ms < 1) wait_ms = 1;

        if (interactive_stdin) {
            int r = poll(&pfd, 1, wait_ms);
            if (r > 0 && (pfd.revents & POLLIN)) {
                char ch;
                if (read(STDIN_FILENO, &ch, 1) > 0) {
                    break;
                }
            }
        } else {
            struct timespec req;
            req.tv_sec = wait_ms / 1000;
            req.tv_nsec = (long)(wait_ms % 1000) * 1000000L;
            nanosleep(&req, NULL);
        }
    }

    free(grid);
    free(prev_grid);
    free(out_buf);
    return 0;
}
