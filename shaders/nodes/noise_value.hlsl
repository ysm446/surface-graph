// noise.value: 値ノイズの FBM。
// params: int scale; int octaves; float gain; int scaleY (0 なら scale と同じ); int autoRange
#include "sg_noise.hlsli"

// 1 オクターブだけのときの、出力の平均と標準偏差（実測した値）。
static const float2 kOctaveStats = float2(0.491, 0.2112);
// 揃えたあとの標準偏差。±3σ がおおよそ 0〜1 に収まる（端に張り付く画素がほとんど出ない）。
static const float kNormalizedSigma = 0.16;

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    const float2 uv = sg_uv(id.xy);
    float sum = 0.0, amplitude = 1.0, total = 0.0, total2 = 0.0;
    int2 period = int2(max(scale, 1), (scaleY > 0) ? scaleY : max(scale, 1)) * sg_aspect_i();
    for (int o = 0; o < octaves; ++o) {
        sum += sg_value_noise(uv * float2(period), period, sgSeed + uint(o) * 7919u) * amplitude;
        total += amplitude;
        total2 += amplitude * amplitude;
        amplitude *= gain;
        period *= 2;
    }
    float value = sum / max(total, 1e-5);
    if (autoRange != 0) {
        // 独立なオクターブを重ねると、標準偏差は sqrt(Σa²) / Σa 倍に縮む。そのぶんを戻して幅を揃える。
        const float sigma = kOctaveStats.y * sqrt(max(total2, 1e-10)) / max(total, 1e-5);
        value = 0.5 + (value - kOctaveStats.x) * (kNormalizedSigma / sigma);
    }
    sg_write_gray(id.xy, saturate(value));
}
