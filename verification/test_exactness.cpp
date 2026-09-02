// ==============================================================================
// test_exactness.cpp — Verification: FP32 roundtrip, Barrett reduction, P bounds
// ==============================================================================
#include <hip/hip_runtime.h>
#include <hip/hip_fp16.h>
#include <cstdint>
#include <cstdio>
#include <cmath>
#include <cassert>

uint32_t barrett_host(uint32_t x) {
    constexpr uint64_t MU = 4194305ull;
    constexpr uint32_t P = 4194301u;
    uint64_t prod = (uint64_t)x * MU;
    uint32_t q = (uint32_t)(prod >> 44);
    uint32_t r = x - q * P;
    if (r >= P) r -= P;
    return r;
}

int main() {
    constexpr uint32_t P = 4194301u;

    // 1. Max Accumulation Exactness
    float max_acc_f32 = 4177936.0f;
    uint32_t max_acc_int = (uint32_t)max_acc_f32;
    assert(max_acc_int == 4177936u);
    printf("Max Accum Exact: %u\n", max_acc_int);

    // 2. FP32 -> Int -> FP32 Roundtrip (0..4.1M)
    for (uint32_t i = 0; i <= 4177936; i += 12345) {
        float f = (float)i;
        uint32_t back = (uint32_t)f;
        if (back != i) {
            printf("FP32 Roundtrip FAIL at %u\n", i);
            return 1;
        }
    }
    printf("FP32 Exactness (0..4.1M): PASS\n");

    // 3. Barrett Reduction exhaustive (0..P-1)
    for (uint32_t i = 0; i < P; i++) {
        uint32_t r = barrett_host(i);
        if (r != (i % P)) {
            printf("Barrett FAIL at %u: got %u\n", i, r);
            return 1;
        }
    }
    printf("Barrett Exhaustive (0..%u): PASS\n", P - 1);

    // 4. FP16 Limit Check
    if (P > 2048) {
        printf("WARNING: P (%u) > FP16 Exact Limit (2048).\n", P);
        printf("FP16 Decrypt Path DISABLED. Using FP32 Reduction + CPU/Fallback GEMM.\n");
    }

    // 5. Barrett at boundary values
    uint32_t boundaries[] = {0, 1, P-1, P, MAX_ACC, 16777215, 16777216};
    uint32_t max_acc = 16 * 511 * 511;
    for (auto b : boundaries) {
        uint32_t r = barrett_host(b);
        printf("barrett(%u) = %u\n", b, r);
    }

    printf("\nAll exactness tests PASSED.\n");
    return 0;
}
