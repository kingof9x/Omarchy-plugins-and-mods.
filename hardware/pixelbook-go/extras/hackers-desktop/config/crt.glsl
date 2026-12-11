// Cheap CRT look for the Hackers desktop: scanlines, slight phosphor glow,
// faint RGB fringe and a vignette. One pass, a handful of texture reads.
void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;

    // Faint chromatic fringe, like a cheap 90s monitor
    float px = 1.0 / iResolution.x;
    vec3 col;
    col.r = texture(iChannel0, uv + vec2(px, 0.0)).r;
    col.g = texture(iChannel0, uv).g;
    col.b = texture(iChannel0, uv - vec2(px, 0.0)).b;

    // Soft glow: tiny neighbourhood sample, added on top
    vec3 glow = texture(iChannel0, uv + vec2(0.0, 2.0 / iResolution.y)).rgb
              + texture(iChannel0, uv - vec2(0.0, 2.0 / iResolution.y)).rgb;
    col += glow * 0.12;

    // Scanlines every 3 device pixels (4K panel)
    float line = mod(fragCoord.y, 3.0);
    col *= (line < 1.0) ? 0.72 : 1.0;

    // Vignette
    vec2 d = uv - 0.5;
    col *= 1.0 - dot(d, d) * 0.55;

    fragColor = vec4(col, 1.0);
}
