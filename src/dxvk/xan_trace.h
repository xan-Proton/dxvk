#pragma once
#include <atomic>
#include <chrono>
#include <charconv>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <mutex>
#include "dxvk_stats.h"

namespace dxvk::xan {
  enum Slot { CacheRead, CacheWrite, Pipeline, Submit, QueuePresent, Acquire,
              FrameWait, Flush, Resource, Chunk, Upload, Hit, Miss, MapCall,
              BlendSkip, ViewSkip, ScissorSkip, Count };
  inline const bool enabled = std::getenv("XAN_TRACE_DIR") != nullptr;
  using Clock = std::chrono::steady_clock;
  inline uint64_t now() {
    return std::chrono::duration_cast<std::chrono::nanoseconds>(
      Clock::now().time_since_epoch()).count();
  }
  struct alignas(64) Metric {
    std::atomic<uint64_t> calls{0}, ns{0};
  };
  inline Metric metrics[Count];
  inline void count(Slot slot) {
    if (enabled) metrics[slot].calls.fetch_add(1, std::memory_order_relaxed);
  }
  struct Timer {
    Slot slot;
    uint64_t start;
    explicit Timer(Slot s) : slot(s), start(enabled ? now() : 0) { }
    ~Timer() {
      if (start) {
        metrics[slot].ns.fetch_add(now()-start, std::memory_order_relaxed);
        count(slot);
      }
    }
  };
  inline void frame(const void* chain, uint64_t begin, int32_t status, const DxvkStatCounters& stats) {
    if (!enabled) return;
    static std::mutex guard;
    std::lock_guard<std::mutex> lock(guard);
    static FILE* file = [] {
      char path[1024];
      int n=std::snprintf(path,sizeof(path),"%s\\frames-%lu.csv",std::getenv("XAN_TRACE_DIR"),
        static_cast<unsigned long>(GetCurrentProcessId()));
      if (n<=0 || size_t(n)>=sizeof(path)) return static_cast<FILE*>(nullptr);
      FILE* f=std::fopen(path,"wb");
      if (f) {
        std::setvbuf(f,nullptr,_IOFBF,65536);
        std::fputs("chain,start_ns,present_ns,status",f);
        for (auto s: {"cache_read","cache_write","pipeline","submit","queue_present","acquire",
                      "frame_wait","flush","resource","chunk","upload"})
          std::fprintf(f,",%s_count,%s_ns",s,s);
        std::fputs(",hits,misses,maps,blend_skips,viewport_skips,scissor_skips,draws,merged,dispatches,passes,barriers,tasks_done,tasks_total,cs_wait_us,gpu_wait_us,submits\n",f);
      }
      return f;
    }();
    if (!file) return;
    static unsigned serial=0;
    if (serial >= 180000) return;
    // Keep swapchain addresses local. One contiguous write per frame.
    static const void* ids[16] = {};
    unsigned id=0;
    while (id<16 && ids[id] && ids[id]!=chain) ++id;
    if (id<16) ids[id]=chain;
    char row[2048];
    char* out=row;
    auto field = [&] (auto value) {
      if (out > row+sizeof(row)-24) return;
      if (out!=row) *out++=',';
      out=std::to_chars(out,out+21,value).ptr;
    };
    field(id+1);
    field(begin);
    field(now()-begin);
    field(status);
    for (int i=0;i<Count;i++) {
      field(metrics[i].calls.load(std::memory_order_relaxed));
      if (i<Hit) field(metrics[i].ns.load(std::memory_order_relaxed));
    }
    using C=DxvkStatCounter;
    for (C c:{C::CmdDrawCalls,C::CmdDrawsMerged,C::CmdDispatchCalls,C::CmdRenderPassCount,
              C::CmdBarrierCount,C::PipeTasksDone,C::PipeTasksTotal,C::CsSyncTicks,C::GpuSyncTicks,C::QueueSubmitCount})
      field(stats.getCtr(c));
    if (out >= row+sizeof(row)) return;
    *out++='\n';
    std::fwrite(row,1,out-row,file);
    if (++serial%60==0 || serial==1) std::fflush(file);
  }
}
