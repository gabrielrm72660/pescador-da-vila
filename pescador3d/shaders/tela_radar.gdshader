shader_type spatial;
render_mode unshaded, cull_back;
// TESTE: a telinha do radar no painel da cabine: fundo verde-escuro, anéis e o feixe girando (como a antena no teto).
void fragment() {
    vec2 p = (UV - 0.5) * vec2(1.5, 1.0);
    float r = length(p);
    float a = atan(p.y, p.x);
    float feixe = fract((a / 6.2831853) + TIME * 0.35);
    float rastro = pow(1.0 - feixe, 6.0) * step(r, 0.46);
    float aneis = (1.0 - smoothstep(0.0, 0.012, abs(fract(r * 6.0) - 0.5) * 0.17)) * step(r, 0.46) * 0.35;
    vec3 c = vec3(0.02, 0.08, 0.05) + vec3(0.15, 0.85, 0.45) * (rastro * 0.7 + aneis);
    c *= 1.0 - smoothstep(0.42, 0.5, r) * 0.6;
    ALBEDO = c;
}
