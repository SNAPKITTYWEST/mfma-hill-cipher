cmake_minimum_required(VERSION 3.20)
project(mfma_hill_cipher LANGUAGES CXX C)

find_package(HIP REQUIRED COMPONENTS hip_runtime)

add_library(mfma_hill_cipher SHARED
    kernels/mfma_hill_decrypt_repack.hip.cpp
    kernels/mfma_decrypt_fp32_kernel.hip.cpp
    host/hill_cipher_orchestrator.cpp
)

target_compile_options(mfma_hill_cipher PRIVATE
    -std=c++17
    -O3
    -march=gfx942
    -fgpu-rdc
    -D__HIP_PLATFORM_AMD__
)

target_link_libraries(mfma_hill_cipher PUBLIC
    AMD::hip
)

set_target_properties(mfma_hill_cipher PROPERTIES
    HIP_ARCHITECTURES "gfx942"
)

# Exactness Test
add_executable(test_exactness verification/test_exactness.cpp)
target_link_libraries(test_exactness PRIVATE mfma_hill_cipher)
