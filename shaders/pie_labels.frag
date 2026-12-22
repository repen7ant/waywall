varying vec2 f_src_pos;

uniform sampler2D u_texture;
uniform vec2 u_src_size;

// ==== THRESHOLD ====
const float threshold = 1.5 / 255.0;

// ==== OUTLINE ====
const float outline_width = 0.2;        // in source pixels
const float outline_darkness = 0.5;

vec3 texel(vec2 px) {
    return texture2D(u_texture, (floor(px) + 0.5) / u_src_size).rgb;
}

bool matches(vec3 color, vec3 target) {
    return all(lessThan(abs(color - target), vec3(threshold)));
}

// each channel of a pie color is (x & 0xAA) + 0x44, the text is drawn at 252/255 of it
bool pie_channel(float c) {
    for (int i = 0; i < 16; i++) {
        float n = float(i);
        float v = 68.0 + 2.0 * mod(n, 2.0) + 8.0 * mod(floor(n / 2.0), 2.0)
            + 32.0 * mod(floor(n / 4.0), 2.0) + 128.0 * floor(n / 8.0);
        if ( abs(c - v * 252.0 / 65025.0) < threshold ) {
            return true;
        }
    }
    return false;
}

// filters out the world: a text pixel has its shadow (a quarter of its color) diagonally below it
vec4 key(vec2 pos) {
    vec2 px = pos * u_src_size;
    vec3 color = texel(px);
    if ( !pie_channel(color.r) || !pie_channel(color.g) || !pie_channel(color.b) ) {
        return vec4(0.0);
    }
    // subtitles are pure gray, no pie category is
    if ( matches(color, vec3(color.r)) ) {
        return vec4(0.0);
    }

    for (int i = 1; i <= 8; i++) {
        vec3 next = texel(px + float(i));
        if ( matches(next, color * 0.25) ) {
            return vec4(color, 1.0);
        }
        if ( !matches(next, color) ) {
            break;
        }
    }
    return vec4(0.0);
}

void main() {
    vec4 color = key(f_src_pos);
    if ( color.a > 0.0 ) {
        gl_FragColor = color;
        return;
    }

    vec2 offset = outline_width / u_src_size;
    for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
            color = key(f_src_pos + vec2(float(x), float(y)) * offset);
            if ( color.a > 0.0 ) {
                gl_FragColor = vec4(color.rgb * outline_darkness, 1.0);
                return;
            }
        }
    }

    gl_FragColor = vec4(0.0);
}

// vim:ft=glsl
