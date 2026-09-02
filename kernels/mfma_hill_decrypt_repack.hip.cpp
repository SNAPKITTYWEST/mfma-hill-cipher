// ==============================================================================
// mfma_hill_decrypt_repack.hip.cpp
// Device Kernel: Barrett Reduction & FP16/FP32 Repack for CDNA 3 (gfx942)
// ==============================================================================
#include <hip/hip_runtime.h>
#include <hip/hip_fp16.h>
#include <cstdint>

constexpr uint32_t P = 4194301u;
constexpr uint64_t MU = 4194305ull;
constexpr uint32_t MAX_ACC = 4177936u;

__device__ __forceinline__ uint32_t barrett_reduce(uint32_t x) {
    uint64_t prod = static_cast<uint64_t>(x) * MU;
    uint32_t q = static_cast<uint32_t>(prod >> 44);
    uint32_t r = x - q * P;
    uint32_t mask = -static_cast<int32_t>(r >= P);
    r -= P & mask;
    return r;
}

// FP16 path — ONLY valid when P < 2048
__global__ void decrypt_repack_kernel(
    const float* __restrict__ d_ciphertext,
    const float* __restrict__ d_iv,
    __half* __restrict__ d_packed_f16
) {
    const uint32_t tid = threadIdx.x;
    if (tid >= 256) return;

    float c_f32 = d_ciphertext[tid];
    float iv_f32 = d_iv[tid];
    int32_t c_int = __float2int_rz(c_f32);
    int32_t iv_int = __float2int_rz(iv_f32);
    int32_t diff = c_int - iv_int;
    if (diff < 0) diff += static_cast<int32_t>(P);
    uint32_t x = static_cast<uint32_t>(diff);
    uint32_t r = barrett_reduce(x);
    d_packed_f16[tid] = __float2half_rn(static_cast<float>(r));
}

// FP32 path — Standard for P = 4194301
__global__ void decrypt_repack_fp32_kernel(
    const float* __restrict__ d_ciphertext,
    const float* __restrict__ d_iv,
    float* __restrict__ d_reduced_f32
) {
    const uint32_t tid = threadIdx.x;
    if (tid >= 256) return;

    float c_f32 = d_ciphertext[tid];
    float iv_f32 = d_iv[tid];
    int32_t c_int = __float2int_rz(c_f32);
    int32_t iv_int = __float2int_rz(iv_f32);
    int32_t diff = c_int - iv_int;
    if (diff < 0) diff += static_cast<int32_t>(P);
    uint32_t x = static_cast<uint32_t>(diff);
    uint32_t r = barrett_reduce(x);
    d_reduced_f32[tid] = static_cast<float>(r);
}
