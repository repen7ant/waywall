varying vec2 f_src_pos;

uniform sampler2D u_texture;
uniform vec2 u_src_size;

// ==== THRESHOLD ====
const float threshold = 0.005;

// ==== SRC COLORS ====
const vec3 entities         = vec3(0.894, 0.275, 0.769);        // #E446C4

const vec3 unspecified      = vec3(0.275, 0.808, 0.400);        // #46CE66
const vec3 destroyProgress  = vec3(0.800, 0.424, 0.275);        // #CC6C46
const vec3 prepare          = vec3(0.275, 0.298, 0.275);        // #464C46

const vec3 blockentities    = vec3(0.925, 0.431, 0.306);        // #EC6E4E

bool matches(vec3 color, vec3 target) {
    return all(lessThan(abs(color - target), vec3(threshold)));
}

vec4 key(vec2 pos) {
    vec3 color = texture2D(u_texture, pos).rgb;

    if ( matches(color, blockentities) ) {
        return pie1_color;
    }
    else if ( matches(color, unspecified) || matches(color, destroyProgress) || matches(color, prepare) ) {
        return pie2_color;
    }
    else if ( matches(color, entities) ) {
        return pie3_color;
    }
    return vec4(0.0);
}

vec4 premultiply(vec4 color) {
    return vec4(color.rgb * color.a, color.a);
}

// blends the 4 nearest source pixels to smooth out the jagged edges
void main() {
    vec2 pos = f_src_pos * u_src_size - 0.5;
    vec2 f = fract(pos);
    vec2 base = (floor(pos) + 0.5) / u_src_size;
    vec2 d = 1.0 / u_src_size;

    vec4 color = mix(
        mix(premultiply(key(base)), premultiply(key(base + vec2(d.x, 0.0))), f.x),
        mix(premultiply(key(base + vec2(0.0, d.y))), premultiply(key(base + d)), f.x),
        f.y
    );

    if ( color.a <= 0.0 ) {
        gl_FragColor = vec4(0.0);
        return;
    }
    gl_FragColor = vec4(color.rgb / color.a, smoothstep(0.25, 0.75, color.a));
}

// vim:ft=glsl
