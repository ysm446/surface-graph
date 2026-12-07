// shape.gradient: グラデーション。
// params: int mode (0 線形 / 1 往復 / 2 放射 / 3 角錐); float rotation;
//         int profile (0 直線 / 1 なめらか / 2 丸み / 3 尖り); float size; int sides
#include "sg_common.hlsli"

// 放射と角錐: 中央が 1、中心からの距離が reach で 0。
float CenterValue(float2 p, float reach) {
    if (mode == 2) return saturate(1.0 - length(p) / reach);
    // 正多角形の中心からの距離（辺に垂直な向きで測る）。辺ごとに平らな面になる。
    const float segment = SG_TAU / float(max(sides, 3));
    const float angle = atan2(p.x, p.y);
    const float distance = cos(floor(0.5 + angle / segment) * segment - angle) * length(p);
    return saturate(1.0 - distance / reach);
}

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    const float2 local = sg_tile_uv(sg_uv(id.xy)) - 0.5;
    float value;
    if (mode == 2 || mode == 3) {
        const float reach = max(size, 1e-3) * 0.5;  // タイルの半分を 1 とする
        // 隣のタイルの形がはみ出してくるぶんも拾う（角錐の角や、サイズが 1 を超えたとき）。繋ぎ目が出ない。
        value = 0.0;
        for (int dy = -1; dy <= 1; ++dy) {
            for (int dx = -1; dx <= 1; ++dx) {
                value = max(value, CenterValue(sg_rotate(local + float2(dx, dy), rotation), reach));
            }
        }
    } else {
        const float2 p = sg_rotate(local, rotation);
        value = (mode == 1) ? 1.0 - abs(2.0 * frac(p.x + 0.5) - 1.0) : saturate(p.x + 0.5);
    }
    if (profile == 1) value = smoothstep(0.0, 1.0, value);
    else if (profile == 2) value = sqrt(saturate(1.0 - (1.0 - value) * (1.0 - value)));
    else if (profile == 3) value = value * value;
    sg_write_gray(id.xy, value);
}
