shader_type canvas_item;
render_mode unshaded;

// The ground of a snow map (jul theme): one continuous field of snow in world
// space, no hex-shaped images. Flat bands of white and blue shadow in 2px
// blocks (hard pixels, no soft ramps), with a few bright sparkles.
uniform vec4 snow : source_color = vec4(0.9, 0.93, 0.96, 1.0);
uniform vec4 shadow : source_color = vec4(0.76, 0.83, 0.9, 1.0);
varying vec2 ground_position;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { ground_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
    vec2 p = floor(ground_position / 2.0) * 2.0;
    // Long drifts lying across the land, wider than they are tall.
    float drift = noise(p / vec2(260.0, 150.0)) * 0.6 + noise(p / vec2(80.0, 46.0) + 17.0) * 0.4;
    // Ragged band edges: a checker dither one step wide instead of a gradient.
    float dither = (mod(floor(p.x / 2.0) + floor(p.y / 2.0), 2.0) - 0.5) * 0.03;
    float lit = step(0.44, drift + dither) * 0.55 + step(0.6, drift + dither) * 0.45;
    vec3 colour = mix(shadow.rgb, snow.rgb, lit);
    if (hash(p) > 0.9965 && lit > 0.5) colour = vec3(1.0);
    COLOR = vec4(colour, 1.0);
}
