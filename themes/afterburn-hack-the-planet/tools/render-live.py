"""Live loop for the Hack the Planet wallpaper: pulses of light run along the circuit traces (traffic in the
circuit city) and some building windows twinkle now and then. Seamless loop.

Usage: render.py SRC OUT.mp4 [--preview DIR]   (with --preview: six PNG stills, no video)
Made 2026-12-12 by a Claude Code session, asked by kingof9x, for the afterburn-hack-the-planet theme.
"""
import collections
import subprocess
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

SRC, OUT = sys.argv[1], sys.argv[2]
PREVIEW = sys.argv[4] if len(sys.argv) > 4 and sys.argv[3] == "--preview" else None
W, H = 2560, 1440
FPS, P = 30, 12.0                     # frames a second, loop length in seconds
N = int(FPS * P)
CX, CY = 0.578 * W, 0.403 * H         # the CPU: most traffic leaves from here
rng = np.random.default_rng(1995)     # Hackers came out in 1995

base = np.asarray(Image.open(SRC).convert("RGB").resize((W, H), Image.LANCZOS), dtype=np.float32) / 255
R, G, B = base[..., 0], base[..., 1], base[..., 2]

# ---- traces: thin bright orange lines (top-hat keeps structures narrower than 9 px) ----
tophat = R - ndi.grey_opening(R, size=(9, 9))
orange = (tophat > 0.12) & (R > 0.45) & (R - B > 0.25) & (G < 0.9 * R)
lab, n = ndi.label(orange, structure=np.ones((3, 3)))
objs = ndi.find_objects(lab)
ext = np.array([max(s[0].stop - s[0].start, s[1].stop - s[1].start) for s in objs])
trace_ids = np.where(ext >= 70)[0] + 1
weight_img = np.clip((tophat - 0.06) / 0.25, 0, 1)

NB = [(-1, -1, 1.414), (-1, 0, 1), (-1, 1, 1.414), (0, -1, 1), (0, 1, 1), (1, -1, 1.414), (1, 0, 1), (1, 1, 1.414)]
t_idx, t_d, t_comp = [], [], []
for cid in trace_ids:
    sl = objs[cid - 1]
    sub = lab[sl] == cid
    ys, xs = np.nonzero(sub)
    gy, gx = ys + sl[0].start, xs + sl[1].start
    seed = int(np.argmin((gx - CX) ** 2 + (gy - CY) ** 2))
    # geodesic distance inside the component (Dijkstra on the pixel grid)
    dist = np.full(sub.shape, np.inf)
    dist[ys[seed], xs[seed]] = 0
    import heapq
    heap = [(0.0, ys[seed], xs[seed])]
    while heap:
        d, y, x = heapq.heappop(heap)
        if d > dist[y, x]:
            continue
        for dy, dx, w in NB:
            yy, xx = y + dy, x + dx
            if 0 <= yy < sub.shape[0] and 0 <= xx < sub.shape[1] and sub[yy, xx] and d + w < dist[yy, xx]:
                dist[yy, xx] = d + w
                heapq.heappush(heap, (d + w, yy, xx))
    dd = dist[ys, xs]
    t_idx.append(gy * W + gx)
    t_d.append(dd)
    t_comp.append(np.full(len(dd), len(t_comp)))
t_idx = np.concatenate(t_idx)
t_d = np.concatenate(t_d)
t_comp = np.concatenate(t_comp)
nc = len(trace_ids)
maxd = np.array([t_d[t_comp == c].max() for c in range(nc)])
inward = rng.random(nc) < 0.3                      # some traces carry traffic back to the CPU
t_d = np.where(inward[t_comp], maxd[t_comp] - t_d, t_d)
speed = rng.uniform(140, 320, nc)                  # px a second
m = np.maximum(1, np.round(speed * P / rng.uniform(260, 720, nc))).astype(int)
L = speed * P / m                                  # pulse spacing; speed * P is a whole number of spacings: seamless
off = rng.uniform(0, 1, nc) * L
gate = [rng.random(k) < 0.45 for k in m]           # which pulse slots carry a pulse (the same every loop)
violet = [rng.random(k) < 0.15 for k in m]
TAIL = 46.0
t_w = weight_img.reshape(-1)[t_idx] * 1.0
print(f"traces: {nc} lines, {len(t_idx)} px", flush=True)

# ---- window lights: small bright warm blobs on dark building faces, away from the traces ----
small = (lab > 0) & ~np.isin(lab, trace_ids)
local = ndi.uniform_filter(R, 21)
near_trace = ndi.binary_dilation(np.isin(lab, trace_ids), iterations=10)
llab, ln = ndi.label(small & (local < 0.32) & ~near_trace, structure=np.ones((3, 3)))
lobjs = ndi.find_objects(llab)
lext = np.array([max(s[0].stop - s[0].start, s[1].stop - s[1].start) for s in lobjs])
lcy = np.array([(s[0].start + s[0].stop) / 2 / H for s in lobjs])
keep = np.zeros(ln + 1, bool)
keep[1:] = (lext <= 12) & (lcy < 0.66)
llab = np.where(keep[llab], llab, 0)
halo = ndi.grey_dilation(llab, size=(5, 5))         # the light's glow dims and flares with it
l_idx = np.flatnonzero(halo)
l_lab = halo.reshape(-1)[l_idx]
print(f"lights: {int(keep.sum())}", flush=True)
# events: kind 1 = goes dark for a while, 2 = flares, 3 = flickers; 0 = steady
kind = np.zeros(ln + 1, int)
r = rng.random(ln + 1)
kind[(r < 0.16)] = 1
kind[(r >= 0.16) & (r < 0.24)] = 2
kind[(r >= 0.24) & (r < 0.29)] = 3
start = rng.uniform(0, P, ln + 1)
dur = np.where(kind == 1, rng.uniform(0.6, 3.0, ln + 1), np.where(kind == 2, rng.uniform(0.25, 0.9, ln + 1),
               rng.uniform(0.5, 1.2, ln + 1)))
EDGE = 0.18


def light_factor(t):
    a = (t - start) % P                                # time since the event started, wrapped: seamless
    inside = np.clip(np.minimum(a, dur - a) / EDGE, 0, 1) * (a < dur)
    f = np.ones(ln + 1)
    f = np.where(kind == 1, 1 - 0.85 * inside, f)
    f = np.where(kind == 2, 1 + 0.9 * inside, f)
    flick = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 9 * a + start * 7))
    f = np.where(kind == 3, 1 - 0.75 * inside * flick, f)
    return f


HOT = np.array([1.0, 0.82, 0.55], np.float32)
VIO = np.array([0.80, 0.50, 1.00], np.float32)


def frame(i):
    t = i / FPS
    out = base.copy().reshape(-1, 3)
    # lights
    f = light_factor(t)[l_lab][:, None]
    px = out[l_idx]
    out[l_idx] = np.where(f < 1, px * f, 1 - (1 - px) * (1 - np.clip(px * (f - 1), 0, 1)))
    # pulses
    pos = (t_d - speed[t_comp] * t - off[t_comp]) % L[t_comp]
    q = (L[t_comp] - pos) % L[t_comp]                  # distance behind the head
    k = (np.floor((t_d - speed[t_comp] * t - off[t_comp]) / L[t_comp]).astype(int) + 1)
    slot = k % m[t_comp]
    g = np.zeros(len(t_idx), bool)
    v = np.zeros(len(t_idx), bool)
    for c in range(nc):                                # per line: look up its slots
        sel = t_comp == c
        g[sel] = gate[c][slot[sel]]
        v[sel] = violet[c][slot[sel]]
    inten = np.exp(-q / TAIL) * np.clip((L[t_comp] - q) / 3.0, 0, 1) * g * t_w
    col = np.where(v[:, None], VIO, HOT) * inten[:, None]
    layer = np.zeros((H * W, 3), np.float32)
    layer[t_idx] = col
    layer = layer.reshape(H, W, 3)
    small_l = layer.reshape(H // 2, 2, W // 2, 2, 3).mean(axis=(1, 3))
    glow = ndi.gaussian_filter(small_l, sigma=(4, 4, 0))
    glow = np.repeat(np.repeat(glow, 2, axis=0), 2, axis=1)
    add = np.clip(layer * 1.1 + glow * 2.2, 0, 1)
    img = out.reshape(H, W, 3)
    img = 1 - (1 - img) * (1 - add)                    # screen blend
    return (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)




if PREVIEW:
    for j, i in enumerate((0, 45, 90, 180, 270, N - 1)):
        Image.fromarray(frame(i)).save(f"{PREVIEW}/frame{j}.png")
    sys.exit(0)

ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                       "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "slow", "-crf", "21", "-tune", "animation",
                       "-pix_fmt", "yuv420p", "-g", str(FPS * 2), "-movflags", "+faststart", OUT], stdin=subprocess.PIPE)
for i in range(N):
    ff.stdin.write(frame(i).tobytes())
    if i % 30 == 0:
        print(f"frame {i}/{N}", flush=True)
ff.stdin.close()
sys.exit(ff.wait())
