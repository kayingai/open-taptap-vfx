shader_type spatial;
render_mode shading_model_unlit, cull_disabled;

// Night-stage backdrop: deep indigo vertical gradient, an accent halo that
// follows the selected effect's palette, soft vignette and a sparse star field.
// The quad is sized in Lua to match the viewport, so UV 0..1 covers the screen
// (slightly oversized by 1.2x to stay safe under sway/aspect changes).
uniform vec4 color_top = vec4(0.012, 0.018, 0.06, 1.0);
uniform vec4 color_mid = vec4(0.03, 0.035, 0.11, 1.0);
uniform vec4 color_bottom = vec4(0.006, 0.008, 0.025, 1.0);
uniform vec4 accent = vec4(0.3, 0.55, 1.0, 1.0);
uniform float halo = 0.22;
uniform float aspect = 1.0;

float star_hash(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
    vec2 uv = UV;
    vec3 col = mix(color_bottom.rgb, color_mid.rgb, smoothstep(0.0, 0.55, uv.y));
    col = mix(col, color_top.rgb, smoothstep(0.45, 1.0, uv.y));

    vec2 d = (uv - 0.5) * vec2(aspect, 1.0);
    float r = length(d);
    float glow = exp(-r * r * 11.0);
    col += accent.rgb * halo * glow * 0.42;

    float vig = smoothstep(0.32, 0.95, r);
    col *= 1.0 - 0.5 * vig;

    // sparse twinkling stars on a fixed screen-space grid
    vec2 grid = vec2((uv.x - 0.5) * aspect, uv.y - 0.5) * 80.0;
    vec2 cell = floor(grid);
    vec2 f = fract(grid) - 0.5;
    float h = star_hash(cell);
    vec2 jitter = (vec2(star_hash(cell + 3.1), star_hash(cell + 7.7)) - 0.5) * 0.55;
    float core = smoothstep(0.075, 0.0, length(f + jitter));
    float twinkle = 0.55 + 0.45 * sin(TIME * (0.6 + h * 2.2) + h * 31.0);
    col += vec3(0.72, 0.84, 1.0) * step(0.965, h) * core * twinkle * 0.5;

    ALBEDO = col;
    ALPHA = 1.0;
}
