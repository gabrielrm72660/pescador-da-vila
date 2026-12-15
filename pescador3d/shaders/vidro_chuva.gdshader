shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
// TESTE (cabine): vidro das janelas por dentro. Quase invisível com tempo bom; na chuva, gotas que aparecem e somem
// e fios d'água escorrendo. No vidro do meio da frente o limpador passa e leva as gotas, que voltam aos poucos.
uniform float chuva : hint_range(0.0, 1.0) = 0.0;
uniform vec2 tamanho = vec2(0.455, 0.52);        // metros do vidro (para as gotas terem o mesmo tamanho em todos)
uniform float tem_limpador = 0.0;
uniform float fase_limpador = 0.0;               // fase do movimento (rad); ângulo = abertura·sen(fase)
uniform float vel_limpador = 2.2;                // rad de fase por segundo
uniform float abertura = 1.22;                   // ±70°
uniform float braco = 0.46;                      // comprimento da palheta (m)

vec2 hash2(vec2 p) {
    return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// uma camada de gotas paradas: uma por célula, nasce, cresce e some; devolve a força e o "desvio" (para o brilho)
float gotas(vec2 p, float cel, float t, out vec2 dv) {
    vec2 c = floor(p / cel);
    vec2 f = fract(p / cel);
    vec2 r = hash2(c);
    vec2 centro = 0.2 + 0.6 * hash2(c + 7.3);
    float vida = fract(t * (0.06 + 0.10 * r.x) + r.y * 7.0);
    float raio = (0.10 + 0.20 * r.y) * smoothstep(0.0, 0.12, vida) * (1.0 - smoothstep(0.80, 1.0, vida));
    vec2 d = f - centro;
    d.y *= 0.85;
    float g = 1.0 - smoothstep(raio * 0.7, raio, length(d));
    dv = d / max(raio, 0.001) * g;
    return g * step(0.25, r.x);
}

// fios d'água: colunas estreitas com uma cabeça descendo e um rastro fino acima
float escorre(vec2 p, float t) {
    float col = floor(p.x / 0.018);
    vec2 h = hash2(vec2(col, 3.1));
    if (h.x < 0.72) { return 0.0; }
    float x = fract(p.x / 0.018) - 0.5 + 0.25 * sin(p.y * 31.0 + h.y * 6.0);
    float y = fract(-p.y / 0.7 + t * (0.10 + 0.20 * h.y) + h.x * 5.0);
    float cabeca = (1.0 - smoothstep(0.0, 0.05, y)) * (1.0 - smoothstep(0.12, 0.30, abs(x)));
    float rastro = smoothstep(0.0, 0.05, y) * (1.0 - smoothstep(0.05, 0.6, y)) * (1.0 - smoothstep(0.04, 0.12, abs(x))) * 0.5;
    return max(cabeca, rastro);
}

void fragment() {
    vec2 p = vec2(UV.x, 1.0 - UV.y) * tamanho;      // metros, y para cima
    float t = TIME;
    vec2 dv1; vec2 dv2;
    float g = gotas(p, 0.034, t, dv1) + 0.8 * gotas(p + 0.013, 0.021, t * 1.3, dv2);
    g = clamp(g, 0.0, 1.0);
    float e = escorre(p, t) * smoothstep(0.35, 0.8, chuva);
    // o limpador: tempo desde a última passada da palheta por este ângulo; as gotas voltam em ~2,5 s
    float limpo = 1.0;
    if (tem_limpador > 0.5) {
        vec2 q = p - vec2(tamanho.x * 0.5, 0.0);
        float r = length(q);
        if (r < braco) {
            float th = atan(q.x, q.y);                           // 0 = em pé; + para a direita
            float tn = clamp(th / abertura, -1.0, 1.0);
            float a1 = asin(tn);
            float a2 = 3.14159265 - a1;
            float desde = min(mod(fase_limpador - a1, 6.2831853), mod(fase_limpador - a2, 6.2831853)) / vel_limpador;
            limpo = smoothstep(0.0, 2.5, desde);
        }
    }
    float agua = max(g, e) * chuva * limpo;
    vec2 dv = dv1 + dv2;
    ALBEDO = mix(vec3(0.62, 0.72, 0.76), vec3(0.95, 0.98, 1.0), clamp(0.5 + dv.y * 0.6, 0.0, 1.0));
    ALPHA = 0.06 + agua * 0.62;
    ROUGHNESS = mix(0.10, 0.02, agua);
    SPECULAR = 0.6;
}
