shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// TESTE (15/12, 2ª): a tela da sonda de profundidade (ecobatímetro), deitada no painel como os relógios.
// Tela de LCD colorido de sonda de pesca: o perfil corre da direita (agora) para a esquerda (~19 s atrás), em
// pixels grandes (96 colunas, uma por amostra). Água azul com o "chuvisco" da superfície, o fundo como eco em faixas
// (linha clara, núcleo vermelho-laranja que engrossa no fundo duro, rabo marrom), o eco duplo no raso, peixes como
// arcos amarelos. No canto de cima a leitura em dígitos de 7 segmentos (com os segmentos apagados aparecendo de
// leve); na direita a escala (0 e o máximo) e linhas pontilhadas de 1/4 em 1/4. Raso (< 2,5 m): leitura e borda
// piscam em vermelho. Por cima, o brilho do vidro e um pouco de vinheta.
// "historico": 1 linha RGBA, R = profundidade (m), G e A = altura de cada peixe (fração do fundo), B = dureza do fundo.

uniform sampler2D historico : filter_nearest, repeat_disable;
uniform float escala = 30.0;          // metros na altura toda do gráfico
uniform float raso = 0.0;             // 1 = alarme de raso
uniform float leitura = 0.0;          // a profundidade mostrada nos dígitos (m)
uniform vec2 tamanho = vec2(0.0736, 0.0546);   // tamanho da tela (escala do modelo): mantém os dígitos proporcionais

const float COLS = 96.0;
const float LINHAS = 70.0;
const int DIGITOS[10] = int[10](63, 6, 91, 79, 102, 109, 125, 7, 127, 111);
const vec4 SEG[7] = vec4[7](
    vec4(0.10, 0.00, 0.44, 0.00),     // a (em cima)
    vec4(0.54, 0.07, 0.54, 0.43),     // b
    vec4(0.54, 0.57, 0.54, 0.93),     // c
    vec4(0.10, 1.00, 0.44, 1.00),     // d (embaixo)
    vec4(0.00, 0.57, 0.00, 0.93),     // e
    vec4(0.00, 0.07, 0.00, 0.43),     // f
    vec4(0.10, 0.50, 0.44, 0.50));    // g (meio)

float h21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float capsula(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

// um dígito de 7 segmentos com altura 1 (y para baixo) e largura 0,54; devolve (aceso, apagado)
vec2 digito(vec2 q, int mascara) {
    q.x -= (1.0 - q.y) * 0.10;                          // inclinado, como os mostradores de verdade
    float aa = max(fwidth(q.y), 1e-4) * 1.2;
    float aceso = 0.0;
    float apagado = 0.0;
    for (int i = 0; i < 7; i++) {
        vec4 sg = SEG[i];
        float d = capsula(q, sg.xy, sg.zw) - 0.062;
        float cob = 1.0 - smoothstep(-aa, aa, d);
        if (((mascara >> i) & 1) == 1) {
            aceso = max(aceso, cob);
        } else {
            apagado = max(apagado, cob);
        }
    }
    return vec2(aceso, apagado);
}

// escreve um número de até dois algarismos com o canto de cima-esquerda em "o" e altura "h" (unidades da tela)
vec2 numero2(vec2 p, vec2 o, float h, int v) {
    vec2 r = vec2(0.0);
    int dez = v / 10;
    int un = v - dez * 10;
    float passo = h * 0.74;
    vec2 q;
    if (dez > 0) {
        q = (p - o) / h;
        r = max(r, digito(q, DIGITOS[dez]) * vec2(1.0, 0.0));
        o.x += passo;
    }
    q = (p - o) / h;
    r = max(r, digito(q, DIGITOS[un]) * vec2(1.0, 0.0));
    return r;
}

float caixa_redonda(vec2 p, vec2 a, vec2 b, float raio) {
    vec2 c = (a + b) * 0.5;
    vec2 m = (b - a) * 0.5 - vec2(raio);
    vec2 d = abs(p - c) - m;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - raio;
}

void fragment() {
    vec2 uv = UV;                                       // (0,0) em cima à esquerda; em cima = a superfície
    vec2 p = uv * tamanho;                              // em unidades do modelo
    float pisca = step(0.5, fract(TIME * 2.0));
    // ---- o perfil, em pixels grandes
    float col = min(floor(uv.x * COLS), COLS - 1.0);
    float lin = min(floor(uv.y * LINHAS), LINHAS - 1.0);
    float yq = (lin + 0.5) / LINHAS;
    vec4 dat = texelFetch(historico, ivec2(int(col), 0), 0);
    float fundo = dat.r / escala;
    float quadro = floor(TIME * 5.0);                   // o chuvisco muda junto com as amostras
    vec3 c = mix(vec3(0.07, 0.24, 0.42), vec3(0.015, 0.07, 0.17), smoothstep(0.0, 1.0, yq));
    // chuvisco da superfície e ruído solto na água
    float chuv = 0.045 + 0.035 * h21(vec2(col, quadro));
    if (yq < chuv) {
        c = mix(c, vec3(0.35, 0.78, 0.92), 0.15 + 0.35 * h21(vec2(col * 1.7, lin + quadro)));
    }
    if (h21(vec2(col + quadro * 7.0, lin * 3.1)) > 0.988 && yq < fundo) {
        c = mix(c, vec3(0.30, 0.62, 0.86), 0.55);
    }
    // linhas pontilhadas de 1/4 em 1/4
    for (int k = 1; k < 4; k++) {
        float nivel = float(k) * 0.25;
        if (abs(yq - nivel) < 0.5 / LINHAS && mod(col, 3.0) < 1.0 && yq < fundo) {
            c = mix(c, vec3(0.55, 0.78, 0.88), k == 2 ? 0.45 : 0.28);
        }
    }
    // peixes: arcos amarelos com borda laranja
    for (int i = 0; i < 2; i++) {
        float alt = i == 0 ? dat.g : dat.a;
        if (alt > 0.001) {
            float d = abs(yq - alt * fundo) * LINHAS;
            if (d < 0.75) {
                c = vec3(1.0, 0.93, 0.36);
            } else if (d < 1.75) {
                c = mix(c, vec3(0.96, 0.52, 0.16), 0.85);
            }
        }
    }
    // o fundo: linha clara, núcleo vermelho-laranja (grosso no fundo duro) e o rabo marrom que some
    float t = (yq - fundo) * LINHAS;
    if (t >= 0.0) {
        float grosso = 2.0 + 5.0 * dat.b;
        float gr = h21(vec2(col * 0.37, lin * 1.3));
        if (t < 1.0) {
            c = vec3(1.0, 0.90, 0.58);
        } else if (t < grosso) {
            c = mix(vec3(0.98, 0.30, 0.12), vec3(0.98, 0.58, 0.14), gr * 0.7);
        } else {
            float f = clamp((t - grosso) / 14.0, 0.0, 1.0);
            c = mix(vec3(0.62, 0.27, 0.12), vec3(0.13, 0.07, 0.06), f) * (0.85 + 0.3 * gr);
        }
    }
    // eco duplo no raso (o som bate no fundo, volta à superfície e bate de novo): uma linha fraca dentro do fundo
    float t2 = (yq - fundo * 2.0) * LINHAS;
    if (fundo * 2.0 < 1.0 && t2 >= 0.0 && t2 < 1.5) {
        c = mix(c, vec3(0.98, 0.62, 0.32), 0.45);
    }
    // a coluna de agora, um pouco mais clara
    if (col == COLS - 1.0) {
        c = mix(c, vec3(0.75, 0.95, 1.0), 0.18);
    }
    // os pixels do LCD (some de longe, para não tremer)
    vec2 celula = fract(uv * vec2(COLS, LINHAS));
    float tam_px = max(fwidth(uv.x * COLS), fwidth(uv.y * LINHAS));
    float vao = max(smoothstep(0.86, 1.0, celula.x), smoothstep(0.86, 1.0, celula.y));
    c *= 1.0 - 0.22 * vao * (1.0 - smoothstep(0.25, 0.6, tam_px));
    // ---- a escala, à direita: 0 em cima e o máximo embaixo
    vec3 cor_num = vec3(0.86, 0.97, 1.0);
    float hs = tamanho.y * 0.085;
    vec2 esc0 = numero2(p, vec2(tamanho.x - hs * 0.95, tamanho.y * 0.025), hs, 0);
    int emax = int(escala + 0.5);
    float larg_max = emax >= 10 ? hs * 1.36 : hs * 0.62;
    vec2 base_max = vec2(tamanho.x - larg_max - hs * 0.4, tamanho.y - hs * 1.25);
    float fundo_max = caixa_redonda(p, base_max - vec2(hs * 0.3), base_max + vec2(larg_max + hs * 0.25, hs * 1.15), hs * 0.25);
    c = mix(c, vec3(0.02, 0.05, 0.09), 0.78 * (1.0 - smoothstep(0.0, 0.0004, fundo_max)));
    vec2 escm = numero2(p, base_max, hs, emax);
    c = mix(c, cor_num * 0.9, max(esc0.x, escm.x));
    // ---- a leitura em cima, à esquerda, num fundo escuro
    vec2 ca = vec2(tamanho.x * 0.035, tamanho.y * 0.035);
    vec2 cb = vec2(tamanho.x * 0.385, tamanho.y * 0.42);
    float painel = caixa_redonda(p, ca, cb, tamanho.y * 0.035);
    c = mix(c, vec3(0.012, 0.035, 0.07), 0.92 * (1.0 - smoothstep(0.0, 0.0004, painel)));
    c = mix(c, vec3(0.25, 0.45, 0.55), 0.6 * (1.0 - smoothstep(0.0, 0.00035, abs(painel + 0.0002) - 0.00012)));
    float hd = tamanho.y * 0.19;
    vec2 o = vec2(ca.x + tamanho.y * 0.05, ca.y + tamanho.y * 0.17);
    int dec = int(floor(clamp(leitura, 0.0, 99.9) * 10.0 + 0.5));
    int dez = dec / 100;
    int un = (dec / 10) - dez * 10;
    int dc = dec - (dec / 10) * 10;
    float passo = hd * 0.74;
    vec2 d1 = digito((p - o) / hd, dez > 0 ? DIGITOS[dez] : 0);
    vec2 d2 = digito((p - o - vec2(passo, 0.0)) / hd, DIGITOS[un]);
    vec2 pq = (p - o - vec2(passo * 2.0 - hd * 0.02, 0.0)) / hd;
    float ponto = 1.0 - smoothstep(0.06, 0.06 + max(fwidth(pq.y), 1e-4) * 1.2, length(pq - vec2(0.0, 0.97)));
    vec2 d3 = digito((p - o - vec2(passo * 2.0 + hd * 0.16, 0.0)) / hd, DIGITOS[dc]);
    float aceso = max(max(d1.x, d2.x), max(d3.x, ponto));
    float apagado = max(max(d1.y, d2.y), d3.y);
    vec3 cor_dig = mix(vec3(0.80, 0.97, 1.0), vec3(1.0, 0.25, 0.18), raso);
    cor_dig *= mix(1.0, 0.35 + 0.65 * pisca, raso);
    c = mix(c, cor_dig * 0.12, apagado * 0.32);
    c = mix(c, cor_dig, aceso);
    // ---- borda (vermelha piscando no raso), vinheta e o brilho do vidro
    vec2 bd = min(uv, 1.0 - uv) * tamanho;
    float borda = 1.0 - smoothstep(0.0006, 0.0013, min(bd.x, bd.y));
    c = mix(c, mix(vec3(0.02, 0.05, 0.07), vec3(0.95, 0.12, 0.08), raso * pisca), borda);
    vec2 v = uv - 0.5;
    c *= 1.0 - 0.28 * pow(clamp(length(v * vec2(1.0, 1.2)) * 1.25, 0.0, 1.0), 3.0);
    float reflexo = smoothstep(0.55, 0.0, length((uv - vec2(0.18, 0.08)) * vec2(0.9, 1.6)));
    reflexo += 0.5 * (1.0 - smoothstep(0.0, 0.05, abs(uv.x * 0.8 + uv.y - 0.55))) * smoothstep(0.9, 0.2, uv.y);
    c += vec3(0.85, 0.92, 1.0) * reflexo * 0.07;
    ALBEDO = clamp(c, 0.0, 1.0);
}
