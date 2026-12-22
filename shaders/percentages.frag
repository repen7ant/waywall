varying vec2 f_src_pos;

uniform sampler2D u_texture;
uniform vec2 u_src_size;

// ==== THRESHOLD ====
const float threshold = 0.005;

// ==== OUTLINE ====
const float outline_width = 0.2;        // in source pixels
const float outline_darkness = 0.5;

// ==== SRC COLORS ====
#if SLOT == 1
const vec3 src_color = vec3(0.914, 0.427, 0.302);       // #E96D4D blockentities
const vec4 out_color = percent1_color;
#else
const vec3 src_color = vec3(0.271, 0.796, 0.396);       // #45CB65 unspecified
const vec4 out_color = percent2_color;
#endif

// ==== SRC AREA ====
// the integer part of the percentage ends 80px from the right, the first line starts 221px from the bottom
const float decimal_point = 80.0;
const float first_line = 221.0;

bool key(vec2 pos) {
    vec2 px = pos * u_src_size;
    float top = u_src_size.y - first_line + 8.0 * float(LINE);

    // skip the decimal point and the neighbouring lines
    if ( px.x >= u_src_size.x - decimal_point || px.y < top || px.y >= top + 9.0 ) {
        return false;
    }

    vec3 color = texture2D(u_texture, pos).rgb;
    return all(lessThan(abs(color - src_color), vec3(threshold)));
}

void main() {
    if ( key(f_src_pos) ) {
        gl_FragColor = out_color;
        return;
    }

    vec2 offset = outline_width / u_src_size;
    for (int x = -1; x <= 1; x++) {
        for (int y = -1; y <= 1; y++) {
            if ( key(f_src_pos + vec2(float(x), float(y)) * offset) ) {
                gl_FragColor = vec4(out_color.rgb * outline_darkness, 1.0);
                return;
            }
        }
    }

    gl_FragColor = vec4(0.0);
}

// vim:ft=glsl
