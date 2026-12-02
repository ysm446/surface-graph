// filter.highpass: 入力からぼかしを引いて、細部だけを 0.5 を中心に残す。
// パス 0 は横のぼかし、パス 1 は縦のぼかしと引き算（ぼかしは filter.blur と同じガウス）。
// params: float radius; float contrast
#include "sg_common.hlsli"

[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID) {
    const float2 uv = sg_uv(id.xy);
    const bool vertical = (sgPass == 1u);
    // 片側のタップ数。半径がピクセル数より大きいときは間隔を広げる（線形補間で拾う）。
    const int taps = clamp(int(ceil(radius * sg_short_side())), 0, 48);
    const float stepUv = (taps > 0) ? radius / float(taps) : 0.0;
    const float2 direction = sg_offset(vertical ? float2(0.0, stepUv) : float2(stepUv, 0.0));
    const float sigma = max(float(taps) * 0.5, 1e-3);
    float4 sum = 0.0;
    float total = 0.0;
    for (int i = -taps; i <= taps; ++i) {
        const float weight = exp(-0.5 * float(i * i) / (sigma * sigma));
        const float2 p = uv + direction * float(i);
        float4 v;
        if (vertical) v = sg_prev(p);
        else v = sg_sample(0, p);
        sum += v * weight;
        total += weight;
    }
    const float4 blurred = sum / total;
    if (!vertical) {
        sg_write(id.xy, blurred);
        return;
    }
    const float4 source = sg_load(0, int2(id.xy));
    sg_write(id.xy, float4(saturate(0.5 + (source.rgb - blurred.rgb) * contrast), source.a));
}
