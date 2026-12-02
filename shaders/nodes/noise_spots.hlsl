// noise.spots: 白と黒の斑点。白の割合を直接決められる。
// params: int scale; int octaves; float roughness; float coverage; float softness
//
// 勾配ノイズの FBM を、重ねたぶんの縮みを戻して標準正規分布に近い値 z にし、
// 白の割合が coverage になる位置（正規分布の分位点）で切る。
#include "sg_noise.hlsli"

// 1 オクターブの勾配ノイズ（-1〜1 に広げたもの）の標準偏差（実測した値）。
static const float kOctaveSigma = 0.3032;

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    const float2 uv = sg_uv(id.xy);
    float sum = 0.0, amplitude = 1.0, total2 = 0.0;
    // 格子は正方形に保つ（長い辺の分割を縦横比のぶん増やす）。
    int2 period = int2(max(scale, 1), max(scale, 1)) * sg_aspect_i();
    for (int o = 0; o < octaves; ++o) {
        sum += sg_perlin(uv * float2(period), period, sgSeed + uint(o) * 7919u) * 1.41421 * amplitude;
        total2 += amplitude * amplitude;
        amplitude *= roughness;
        period *= 2;
    }
    // 平均 0、標準偏差 1 に揃える。
    const float z = sum / (kOctaveSigma * sqrt(max(total2, 1e-10)));

    // 白の割合が coverage になる切りどころ。正規分布の累積をロジスティックで近似する
    // （Φ(z) ≈ 1 / (1 + exp(-1.702 z))）。
    const float p = clamp(coverage, 1e-4, 1.0 - 1e-4);
    const float threshold = log((1.0 - p) / p) / 1.702;
    // 縁の幅（標準偏差の単位）。0 でもわずかに幅を残して、縁のギザギザを抑える。
    const float width = max(softness * 2.0, 0.02);
    float value = smoothstep(threshold - width, threshold + width, z);
    if (coverage <= 0.0) value = 0.0;
    if (coverage >= 1.0) value = 1.0;
    sg_write_gray(id.xy, value);
}
