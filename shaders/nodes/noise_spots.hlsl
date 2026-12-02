// noise.spots: 白と黒の斑点。白の割合を直接決められる。
// params: int scale; int octaves; float roughness; float coverage; float softness
//
// 勾配ノイズの FBM を、重ねたぶんの縮みを戻して標準正規分布に近い値 z にし、
// 白の割合が coverage になる位置（正規分布の分位点）で切る。
//
// 解像度によって見た目が変わらないように、2 つの手当てをしている。
// - ピクセルより細かいオクターブは足さない（マスが 2 → 1 ピクセルの間で弱めて 0 にする）。
//   z の大きさを揃える割り算は全オクターブぶんで行うので、低い解像度では細部が抜けるだけで、大きな形は変わらない。
// - 白黒の境目は、最低でも半ピクセルぶんの幅でぼかす（隣のピクセルとの z の差から幅を決める）。
#include "sg_noise.hlsli"

// 1 オクターブの勾配ノイズ（-1〜1 に広げたもの）の標準偏差（実測した値）。
static const float kOctaveSigma = 0.3032;

// 平均 0、標準偏差 1 に揃えた FBM。
float SpotsField(float2 uv) {
    float sum = 0.0, amplitude = 1.0, total2 = 0.0;
    // 格子は正方形に保つ（長い辺の分割を縦横比のぶん増やす）。
    int2 period = int2(max(scale, 1), max(scale, 1)) * sg_aspect_i();
    float cells = float(max(scale, 1));  // 単位タイル（短い辺）あたりのマスの数
    for (int o = 0; o < octaves; ++o) {
        const float cellPixels = sg_short_side() / cells;
        const float weight = saturate(cellPixels - 1.0);
        if (weight > 0.0) {
            sum += sg_perlin(uv * float2(period), period, sgSeed + uint(o) * 7919u) * 1.41421 * amplitude * weight;
        }
        total2 += amplitude * amplitude;
        amplitude *= roughness;
        period *= 2;
        cells *= 2.0;
    }
    return sum / (kOctaveSigma * sqrt(max(total2, 1e-10)));
}

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    const float2 uv = sg_uv(id.xy);
    const float2 pixel = 1.0 / sg_size();
    const float z = SpotsField(uv);
    // 1 ピクセルあたりの z の変化。境目の幅をこの半分より狭くしない（ギザギザを抑えつつ、粒は残す）。
    const float zPerPixel = length(float2(SpotsField(uv + float2(pixel.x, 0.0)) - z,
                                          SpotsField(uv + float2(0.0, pixel.y)) - z));

    // 白の割合が coverage になる切りどころ。正規分布の累積をロジスティックで近似する
    // （Φ(z) ≈ 1 / (1 + exp(-1.702 z))）。
    const float p = clamp(coverage, 1e-4, 1.0 - 1e-4);
    const float threshold = log((1.0 - p) / p) / 1.702;
    // 縁の幅（標準偏差の単位）。
    const float width = max(max(softness * 2.0, 0.02), zPerPixel * 0.5);
    float value = smoothstep(threshold - width, threshold + width, z);
    if (coverage <= 0.0) value = 0.0;
    if (coverage >= 1.0) value = 1.0;
    sg_write_gray(id.xy, value);
}
