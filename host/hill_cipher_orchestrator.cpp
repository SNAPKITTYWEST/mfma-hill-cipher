// ==============================================================================
// hill_cipher_orchestrator.cpp
// Host Orchestration: Async Pipeline (Encrypt → Reduce → Decrypt)
// ==============================================================================
#include <hip/hip_runtime.h>
#include <hip/hip_fp16.h>
#include <vector>
#include <cstdint>
#include <iostream>
#include <cassert>

extern "C" void mfma_encrypt_launch(const __half* d_p, const __half* d_k_enc, const float* d_iv, float* d_c, hipStream_t stream);
extern "C" void mfma_decrypt_launch_fp16(const __half* d_c_reduced, const __half* d_k_dec, float* d_p_out, hipStream_t stream);
extern "C" void mfma_decrypt_launch_fp32(const float* d_c_reduced, const __half* d_k_dec, float* d_p_out, hipStream_t stream);

class HillCipherPipeline {
    __half *d_p_, *d_k_enc_, *d_k_dec_;
    float *d_iv_, *d_c_, *d_c_reduced_f32_, *d_p_out_;
    __half *d_c_reduced_f16_;

    hipStream_t stream_compute_, stream_reduce_;
    hipEvent_t evt_encrypt_done_, evt_reduce_done_;

    const bool use_fp16_decrypt_path_;

public:
    HillCipherPipeline(uint32_t field_prime = 4194301u)
        : use_fp16_decrypt_path_(field_prime < 2048)
    {
        size_t sz_f16 = 256 * sizeof(__half);
        size_t sz_f32 = 256 * sizeof(float);

        hipMalloc(&d_p_, sz_f16);
        hipMalloc(&d_k_enc_, sz_f16);
        hipMalloc(&d_k_dec_, sz_f16);
        hipMalloc(&d_iv_, sz_f32);
        hipMalloc(&d_c_, sz_f32);
        hipMalloc(&d_c_reduced_f32_, sz_f32);
        hipMalloc(&d_p_out_, sz_f32);

        if (use_fp16_decrypt_path_) {
            hipMalloc(&d_c_reduced_f16_, sz_f16);
        } else {
            d_c_reduced_f16_ = nullptr;
        }

        hipStreamCreate(&stream_compute_);
        hipStreamCreate(&stream_reduce_);
        hipEventCreate(&evt_encrypt_done_);
        hipEventCreate(&evt_reduce_done_);
    }

    ~HillCipherPipeline() {
        hipFree(d_p_); hipFree(d_k_enc_); hipFree(d_k_dec_);
        hipFree(d_iv_); hipFree(d_c_); hipFree(d_c_reduced_f32_); hipFree(d_p_out_);
        if (d_c_reduced_f16_) hipFree(d_c_reduced_f16_);
        hipStreamDestroy(stream_compute_);
        hipStreamDestroy(stream_reduce_);
        hipEventDestroy(evt_encrypt_done_);
        hipEventDestroy(evt_reduce_done_);
    }

    void encrypt(const std::vector<__half>& h_p, const std::vector<__half>& h_k_enc, const std::vector<float>& h_iv) {
        hipMemcpyAsync(d_p_, h_p.data(), 256*sizeof(__half), hipMemcpyHostToDevice, stream_compute_);
        hipMemcpyAsync(d_k_enc_, h_k_enc.data(), 256*sizeof(__half), hipMemcpyHostToDevice, stream_compute_);
        hipMemcpyAsync(d_iv_, h_iv.data(), 256*sizeof(float), hipMemcpyHostToDevice, stream_compute_);
        mfma_encrypt_launch(d_p_, d_k_enc_, d_iv_, d_c_, stream_compute_);
        hipEventRecord(evt_encrypt_done_, stream_compute_);
    }

    void decrypt(std::vector<float>& h_p_out) {
        hipStreamWaitEvent(stream_reduce_, evt_encrypt_done_, 0);

        if (use_fp16_decrypt_path_) {
            hipLaunchKernelGGL(decrypt_repack_kernel, 1, 256, 0, stream_reduce_,
                               d_c_, d_iv_, d_c_reduced_f16_);
            hipEventRecord(evt_reduce_done_, stream_reduce_);
            hipStreamWaitEvent(stream_compute_, evt_reduce_done_, 0);
            mfma_decrypt_launch_fp16(d_c_reduced_f16_, d_k_dec_, d_p_out_, stream_compute_);
        } else {
            hipLaunchKernelGGL(decrypt_repack_fp32_kernel, 1, 256, 0, stream_reduce_,
                               d_c_, d_iv_, d_c_reduced_f32_);
            hipEventRecord(evt_reduce_done_, stream_reduce_);
            hipStreamWaitEvent(stream_compute_, evt_reduce_done_, 0);
            mfma_decrypt_launch_fp32(d_c_reduced_f32_, d_k_dec_, d_p_out_, stream_compute_);
        }

        hipMemcpyAsync(h_p_out.data(), d_p_out_, 256*sizeof(float), hipMemcpyDeviceToHost, stream_compute_);
        hipStreamSynchronize(stream_compute_);
    }

    void capture_graph(int batch_count) {
        hipStreamBeginCapture(stream_compute_, hipStreamCaptureModeGlobal);

        for (int i = 0; i < batch_count; ++i) {
            mfma_encrypt_launch(d_p_, d_k_enc_, d_iv_, d_c_, stream_compute_);
            if (use_fp16_decrypt_path_) {
                hipLaunchKernelGGL(decrypt_repack_kernel, 1, 256, 0, stream_compute_,
                                   d_c_, d_iv_, d_c_reduced_f16_);
                mfma_decrypt_launch_fp16(d_c_reduced_f16_, d_k_dec_, d_p_out_, stream_compute_);
            } else {
                hipLaunchKernelGGL(decrypt_repack_fp32_kernel, 1, 256, 0, stream_compute_,
                                   d_c_, d_iv_, d_c_reduced_f32_);
                mfma_decrypt_launch_fp32(d_c_reduced_f32_, d_k_dec_, d_p_out_, stream_compute_);
            }
        }

        hipGraph_t graph;
        hipStreamEndCapture(stream_compute_, &graph);
        hipGraphExec_t graph_exec;
        hipGraphInstantiate(&graph_exec, graph, NULL, NULL, 0);
        hipGraphDestroy(graph);
        hipGraphLaunch(graph_exec, stream_compute_);
        hipGraphExecDestroy(graph_exec);
    }
};
