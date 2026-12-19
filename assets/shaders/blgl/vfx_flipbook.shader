shader_type spatial;
render_mode shading_model_unlit, blend_mix, cull_disabled, depth_draw_never;

// Eteru-ThreeJS-VFX baked flipbook player (normal alpha blend).
// The atlas PNG is sRGB + straight alpha, tile 0 at the top-left,
// row-major grid of columns x rows frames.
uniform sampler2D atlas_tex : source_color, filter_linear, repeat_disable;
uniform float columns = 8.0;
uniform float rows = 8.0;
uniform float frames = 64.0;
uniform float duration = 4.0;
uniform float age_seconds = 0.0;
uniform float loop = 0.0;
uniform float interpolate = 1.0;
uniform float gain = 1.0;
uniform float saturation = 1.0;
uniform float hue_shift = 0.0;
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 1.0);
uniform float mirror = 0.0;

// Plane UV is v-up (0,0 bottom-left), textures sample v-down (0,0 top-left),
// and atlas tile row 0 sits at the top: flip V inside the tile.
vec4 read_tile(float index, vec2 uv) {
    float col = mod(index, columns);
    float row = floor(index / columns);
    vec2 cell = vec2(col + uv.x, row + (1.0 - uv.y)) / vec2(columns, rows);
    return texture(atlas_tex, cell);
}

vec3 hue_rotate(vec3 c, float a) {
    vec3 axis = vec3(0.57735026919, 0.57735026919, 0.57735026919);
    float ca = cos(a);
    float sa = sin(a);
    vec3 cr = vec3(axis.y * c.z - axis.z * c.y,
                   axis.z * c.x - axis.x * c.z,
                   axis.x * c.y - axis.y * c.x);
    return c * ca + cr * sa + axis * dot(axis, c) * (1.0 - ca);
}

vec4 sample_sheet(vec2 uv) {
    float t = max(0.0, age_seconds) / max(0.0001, duration);
    float cursor = loop > 0.5 ? fract(t) * frames : clamp(t, 0.0, 1.0) * (frames - 1.0);
    float i0 = min(floor(cursor), frames - 1.0);
    float w = fract(cursor);
    vec4 a = read_tile(i0, uv);
    if (interpolate < 0.5) return a;
    float j = loop > 0.5 ? mod(i0 + 1.0, frames) : min(i0 + 1.0, frames - 1.0);
    vec4 b = read_tile(j, uv);
    float opacity = mix(a.a, b.a, w);
    vec3 energy = mix(a.rgb * a.a, b.rgb * b.a, w);
    return vec4(energy / max(0.0001, opacity), opacity);
}

void fragment() {
    vec2 uv = UV;
    if (mirror > 0.5) uv.x = 1.0 - uv.x;
    vec4 frame = sample_sheet(uv);
    vec3 col = frame.rgb;
    float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
    col = mix(vec3(luma), col, saturation);
    col = hue_rotate(col, hue_shift * 6.28318530718);
    col *= tint.rgb * gain;
    ALBEDO = col;
    ALPHA = frame.a;
}
