// noise.perlin: 周期付き勾配ノイズの FBM。
// params: int scale; int octaves; float gain; int mode (0 FBM / 1 Ridged / 2 Billow); int scaleY (0 なら scale と同じ);
//         int autoRange
#include "sg_noise.hlsli"

// 1 オクターブだけのときの、出力の平均と標準偏差（種類ごとに実測した値）。
static const float2 kOctaveStats[3] = {float2(0.5, 0.1516), float2(0.592, 0.2406), float2(0.25, 0.1717)};
// 揃えたあとの標準偏差。±3σ がおおよそ 0〜1 に収まる（端に張り付く画素がほとんど出ない）。
static const float kNormalizedSigma = 0.16;

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    const float2 uv = sg_uv(id.xy);
    float sum = 0.0, amplitude = 1.0, total = 0.0, total2 = 0.0;
    // 格子は正方形に保つ（長い辺の分割を縦横比のぶん増やす）。
    int2 period = int2(max(scale, 1), (scaleY > 0) ? scaleY : max(scale, 1)) * sg_aspect_i();
    for (int o = 0; o < octaves; ++o) {
        // 1.41421 を掛けて -1〜1 に広げる。
        float n = sg_perlin(uv * float2(period), period, sgSeed + uint(o) * 7919u) * 1.41421;
        if (mode == 1) {
            n = 1.0 - abs(n);
            n *= n;
        } else if (mode == 2) {
            n = abs(n);
        }
        sum += n * amplitude;
        total += amplitude;
        total2 += amplitude * amplitude;
        amplitude *= gain;
        period *= 2;
    }
    float value = sum / max(total, 1e-5);
    if (mode == 0) value = value * 0.5 + 0.5;
    if (autoRange != 0) {
        // 独立なオクターブを重ねると、標準偏差は sqrt(Σa²) / Σa 倍に縮む。そのぶんを戻して幅を揃える。
        const float2 stats = kOctaveStats[clamp(mode, 0, 2)];
        const float sigma = stats.y * sqrt(max(total2, 1e-10)) / max(total, 1e-5);
        value = 0.5 + (value - stats.x) * (kNormalizedSigma / sigma);
    }
    sg_write_gray(id.xy, saturate(value));
}
