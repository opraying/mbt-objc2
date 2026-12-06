/* Zero-GIL real-time PCM audio capture stream (AudioUnit + lock-free SPSC
 * ring buffer) for macOS (AUHAL) and iOS / tvOS / visionOS / Mac Catalyst
 * (RemoteIO).
 *
 * The CoreAudio input callback (`objc2_pcm_in_input_cb`) runs on Apple's
 * real-time audio I/O thread without ever acquiring `objc2_gil`, taking a
 * mutex, or calling `malloc`. It renders into a pre-allocated scratch buffer
 * and pushes interleaved float32 frames into a lock-free SPSC ring buffer.
 *
 * Lifecycle mirrors `pcm_output_stub.c`: an external GC `handle` owns a `+1`
 * ref on a heap-allocated `inner` struct with atomic `refs` and a control-plane
 * `pthread_mutex_t ctrl_mu` (never locked in the RT callback). Unclosed
 * hardware AudioUnits dropped by GC are torn down asynchronously on
 * `QOS_CLASS_UTILITY` so GC finalizers never block or release the MoonBit GIL.
 */

#include <TargetConditionals.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if !TARGET_OS_WATCH && defined(__has_include)
#if __has_include(<AudioToolbox/AudioUnit.h>)
#define OBJC2_PCM_IN_HAS_AU 1
#include <AudioToolbox/AudioToolbox.h>
#include <dispatch/dispatch.h>
#include <pthread.h>
#if TARGET_OS_OSX
#include <CoreAudio/CoreAudio.h>
#endif
#else
#define OBJC2_PCM_IN_HAS_AU 0
#endif
#else
#define OBJC2_PCM_IN_HAS_AU 0
#endif

extern int32_t objc2_pcm_audio_session_ensure_active(void);
extern void *objc2_pcm_session_attach_observers(
    void *inner, void (*retain_fn)(void *), void (*release_fn)(void *),
    void (*on_interruption)(void *, int32_t, int32_t),
    void (*on_media_reset)(void *));
extern void objc2_pcm_session_detach_observers(void *observer_box);

enum {
  OBJC2_PCM_IN_IDLE = 0,
  OBJC2_PCM_IN_RUNNING = 1,
  OBJC2_PCM_IN_SUSPENDED = 2,
  OBJC2_PCM_IN_CLOSED = 3,
};

typedef struct {
  _Atomic int32_t refs;
  double sample_rate;
  uint32_t channels;
  uint32_t frames_per_buffer;
  uint32_t ring_frames;
  uint32_t ring_mask;
  uint32_t scratch_frames;
  float *ring;
  float *scratch;
  _Atomic uint64_t write_frame;
  _Atomic uint64_t read_frame;
  _Atomic uint64_t frames_captured;
  _Atomic uint64_t overrun_frames;
  _Atomic uint64_t interruption_count;
  _Atomic uint64_t media_reset_count;
  _Atomic int32_t state;
  int32_t offline;
#if OBJC2_PCM_IN_HAS_AU
  /* Control-plane mutex serializing start/suspend/close/session hooks on `au`.
   * NEVER locked inside the real-time `objc2_pcm_in_input_cb`. */
  pthread_mutex_t ctrl_mu;
  AudioComponentInstance au;
  void *session_obs;
  int32_t interrupted_was_running;
#endif
} objc2_pcm_in_inner_t;

typedef struct {
  objc2_pcm_in_inner_t *inner;
} objc2_pcm_in_handle_t;

static inline objc2_pcm_in_inner_t *objc2_pcm_in_get(void *handle) {
  objc2_pcm_in_handle_t *h = (objc2_pcm_in_handle_t *)handle;
  return h != NULL ? h->inner : NULL;
}

static uint32_t objc2_pcm_in_next_pow2(uint32_t v) {
  if (v <= 1u) {
    return 1u;
  }
  v--;
  v |= v >> 1;
  v |= v >> 2;
  v |= v >> 4;
  v |= v >> 8;
  v |= v >> 16;
  return v + 1u;
}

static void objc2_pcm_in_inner_retain(void *raw) {
  objc2_pcm_in_inner_t *s = (objc2_pcm_in_inner_t *)raw;
  if (s != NULL) {
    atomic_fetch_add_explicit(&s->refs, 1, memory_order_relaxed);
  }
}

static void objc2_pcm_in_inner_release(void *raw) {
  objc2_pcm_in_inner_t *s = (objc2_pcm_in_inner_t *)raw;
  if (s == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&s->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
#if OBJC2_PCM_IN_HAS_AU
  pthread_mutex_destroy(&s->ctrl_mu);
#endif
  free(s->scratch);
  s->scratch = NULL;
  free(s->ring);
  s->ring = NULL;
  free(s);
}

/* Lock-free SPSC ring push (producer: RT audio callback or offline test push). */
static uint32_t objc2_pcm_in_ring_push(objc2_pcm_in_inner_t *s,
                                       const float *src, uint32_t nframes) {
  if (s == NULL || src == NULL || nframes == 0u || s->ring == NULL) {
    return 0u;
  }
  uint32_t ch = s->channels;
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_relaxed);
  uint64_t rd = atomic_load_explicit(&s->read_frame, memory_order_acquire);
  uint64_t used = wr >= rd ? (wr - rd) : 0ull;
  uint64_t free_frames = (uint64_t)s->ring_frames > used
                             ? ((uint64_t)s->ring_frames - used)
                             : 0ull;
  uint32_t to_write =
      (uint64_t)nframes <= free_frames ? nframes : (uint32_t)free_frames;

  if (to_write > 0u) {
    uint32_t start = (uint32_t)(wr & (uint64_t)s->ring_mask);
    uint32_t first = s->ring_frames - start;
    if (first > to_write) {
      first = to_write;
    }
    memcpy(s->ring + (size_t)start * ch, src,
           (size_t)first * ch * sizeof(float));
    uint32_t rem = to_write - first;
    if (rem > 0u) {
      memcpy(s->ring, src + (size_t)first * ch,
             (size_t)rem * ch * sizeof(float));
    }
    atomic_store_explicit(&s->write_frame, wr + (uint64_t)to_write,
                          memory_order_release);
  }
  if (to_write < nframes) {
    atomic_fetch_add_explicit(&s->overrun_frames,
                              (uint64_t)(nframes - to_write),
                              memory_order_relaxed);
  }
  atomic_fetch_add_explicit(&s->frames_captured, (uint64_t)to_write,
                            memory_order_release);
  return to_write;
}

/* Lock-free SPSC ring drain (consumer: MoonBit thread). */
static uint32_t objc2_pcm_in_ring_pull(objc2_pcm_in_inner_t *s, float *dst,
                                       uint32_t max_frames) {
  if (s == NULL || dst == NULL || max_frames == 0u || s->ring == NULL) {
    return 0u;
  }
  uint32_t ch = s->channels;
  uint64_t rd = atomic_load_explicit(&s->read_frame, memory_order_relaxed);
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_acquire);
  uint64_t avail = wr >= rd ? (wr - rd) : 0ull;
  uint32_t to_read =
      avail >= (uint64_t)max_frames ? max_frames : (uint32_t)avail;
  if (to_read == 0u) {
    return 0u;
  }
  uint32_t start = (uint32_t)(rd & (uint64_t)s->ring_mask);
  uint32_t first = s->ring_frames - start;
  if (first > to_read) {
    first = to_read;
  }
  memcpy(dst, s->ring + (size_t)start * ch, (size_t)first * ch * sizeof(float));
  uint32_t rem = to_read - first;
  if (rem > 0u) {
    memcpy(dst + (size_t)first * ch, s->ring, (size_t)rem * ch * sizeof(float));
  }
  atomic_store_explicit(&s->read_frame, rd + (uint64_t)to_read,
                        memory_order_release);
  return to_read;
}

#if OBJC2_PCM_IN_HAS_AU
static OSStatus objc2_pcm_in_input_cb(
    void *inRefCon, AudioUnitRenderActionFlags *ioActionFlags,
    const AudioTimeStamp *inTimeStamp, UInt32 inBusNumber,
    UInt32 inNumberFrames, AudioBufferList *ioData) {
  (void)inBusNumber;
  (void)ioData;
  objc2_pcm_in_inner_t *s = (objc2_pcm_in_inner_t *)inRefCon;
  if (s == NULL || inNumberFrames == 0u) {
    return noErr;
  }
  if (atomic_load_explicit(&s->state, memory_order_acquire) !=
      OBJC2_PCM_IN_RUNNING) {
    return noErr;
  }
  AudioComponentInstance au = s->au;
  if (s->scratch == NULL || au == NULL) {
    return noErr;
  }
  uint32_t cap_frames = s->scratch_frames;
  uint32_t render_frames =
      inNumberFrames <= cap_frames ? (uint32_t)inNumberFrames : cap_frames;
  if (inNumberFrames > cap_frames) {
    atomic_fetch_add_explicit(&s->overrun_frames,
                              (uint64_t)(inNumberFrames - cap_frames),
                              memory_order_relaxed);
  }
  AudioBufferList abl;
  abl.mNumberBuffers = 1u;
  abl.mBuffers[0].mNumberChannels = s->channels;
  abl.mBuffers[0].mData = s->scratch;
  abl.mBuffers[0].mDataByteSize =
      render_frames * s->channels * (UInt32)sizeof(float);

  OSStatus err = AudioUnitRender(au, ioActionFlags, inTimeStamp, 1u,
                                 render_frames, &abl);
  if (err == noErr && abl.mBuffers[0].mData != NULL) {
    size_t frame_bytes = (size_t)s->channels * sizeof(float);
    uint32_t got_frames =
        frame_bytes > 0u ? (uint32_t)(abl.mBuffers[0].mDataByteSize / frame_bytes)
                         : 0u;
    if (got_frames > render_frames) {
      got_frames = render_frames;
    }
    if (got_frames > 0u) {
      objc2_pcm_in_ring_push(s, (const float *)abl.mBuffers[0].mData,
                             got_frames);
    }
  }
  return noErr;
}

static OSStatus objc2_pcm_in_build_audio_unit(objc2_pcm_in_inner_t *s,
                                              AudioComponentInstance *out_au) {
  if (out_au != NULL) {
    *out_au = NULL;
  }
  AudioComponentDescription desc = {
      kAudioUnitType_Output,
#if TARGET_OS_OSX
      kAudioUnitSubType_HALOutput,
#else
      kAudioUnitSubType_RemoteIO,
#endif
      kAudioUnitManufacturer_Apple,
      0,
      0,
  };
  AudioComponent comp = AudioComponentFindNext(NULL, &desc);
  if (comp == NULL) {
    return -3000; /* invalidComponentID */
  }
  AudioComponentInstance au = NULL;
  OSStatus err = AudioComponentInstanceNew(comp, &au);
  if (err != noErr || au == NULL) {
    return err != noErr ? err : -3000;
  }

  UInt32 enable_in = 1u;
  UInt32 enable_out = 0u;
  err = AudioUnitSetProperty(au, kAudioOutputUnitProperty_EnableIO,
                             kAudioUnitScope_Input, 1u, &enable_in,
                             sizeof(enable_in));
  if (err == noErr) {
    err = AudioUnitSetProperty(au, kAudioOutputUnitProperty_EnableIO,
                               kAudioUnitScope_Output, 0u, &enable_out,
                               sizeof(enable_out));
  }

#if TARGET_OS_OSX
  if (err == noErr) {
    AudioDeviceID dev_id = kAudioObjectUnknown;
    UInt32 dev_size = sizeof(dev_id);
    AudioObjectPropertyAddress addr = {
        kAudioHardwarePropertyDefaultInputDevice,
        kAudioObjectPropertyScopeGlobal,
        kAudioObjectPropertyElementMain,
    };
    err = AudioObjectGetPropertyData(kAudioObjectSystemObject, &addr, 0u, NULL,
                                     &dev_size, &dev_id);
    if (err == noErr && dev_id == kAudioObjectUnknown) {
      err = -3000;
    }
    if (err == noErr) {
      err = AudioUnitSetProperty(au, kAudioOutputUnitProperty_CurrentDevice,
                                 kAudioUnitScope_Global, 0u, &dev_id,
                                 sizeof(dev_id));
    }
  }
#endif

  if (err == noErr) {
    AudioStreamBasicDescription asbd;
    memset(&asbd, 0, sizeof(asbd));
    asbd.mSampleRate = s->sample_rate;
    asbd.mFormatID = kAudioFormatLinearPCM;
    asbd.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
    asbd.mBytesPerPacket = s->channels * (UInt32)sizeof(float);
    asbd.mFramesPerPacket = 1u;
    asbd.mBytesPerFrame = s->channels * (UInt32)sizeof(float);
    asbd.mChannelsPerFrame = s->channels;
    asbd.mBitsPerChannel = 32u;
    err = AudioUnitSetProperty(au, kAudioUnitProperty_StreamFormat,
                               kAudioUnitScope_Output, 1u, &asbd, sizeof(asbd));
  }

  if (err == noErr) {
    UInt32 max_frames = s->scratch_frames;
    (void)AudioUnitSetProperty(
        au, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global,
        0u, &max_frames, sizeof(max_frames));
    AURenderCallbackStruct cb = {objc2_pcm_in_input_cb, s};
    err = AudioUnitSetProperty(au, kAudioOutputUnitProperty_SetInputCallback,
                               kAudioUnitScope_Global, 0u, &cb, sizeof(cb));
  }

  if (err == noErr) {
    err = AudioUnitInitialize(au);
  }
  if (err != noErr) {
    AudioComponentInstanceDispose(au);
    return err;
  }
  if (out_au != NULL) {
    *out_au = au;
  }
  return noErr;
}

static inline void objc2_pcm_in_store_state_if_open(objc2_pcm_in_inner_t *s,
                                                    int32_t next) {
  int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
  while (cur != OBJC2_PCM_IN_CLOSED) {
    if (atomic_compare_exchange_weak_explicit(&s->state, &cur, next,
                                              memory_order_acq_rel,
                                              memory_order_acquire)) {
      return;
    }
  }
}

static void objc2_pcm_in_on_interruption(void *raw, int32_t began,
                                         int32_t should_resume) {
  objc2_pcm_in_inner_t *s = (objc2_pcm_in_inner_t *)raw;
  if (s == NULL || s->offline) {
    return;
  }
  pthread_mutex_lock(&s->ctrl_mu);
  int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
  if (cur != OBJC2_PCM_IN_CLOSED && s->au != NULL) {
    if (began != 0) {
      atomic_fetch_add_explicit(&s->interruption_count, 1ull,
                                memory_order_relaxed);
      if (cur == OBJC2_PCM_IN_RUNNING) {
        s->interrupted_was_running = 1;
        (void)AudioOutputUnitStop(s->au);
        objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_SUSPENDED);
      }
    } else if (should_resume != 0 && s->interrupted_was_running != 0 &&
               cur == OBJC2_PCM_IN_SUSPENDED) {
      s->interrupted_was_running = 0;
      (void)objc2_pcm_audio_session_ensure_active();
      objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_RUNNING);
      if (AudioOutputUnitStart(s->au) != noErr) {
        objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_SUSPENDED);
      }
    } else {
      s->interrupted_was_running = 0;
    }
  }
  pthread_mutex_unlock(&s->ctrl_mu);
}

static void objc2_pcm_in_on_media_reset(void *raw) {
  objc2_pcm_in_inner_t *s = (objc2_pcm_in_inner_t *)raw;
  if (s == NULL || s->offline) {
    return;
  }
  pthread_mutex_lock(&s->ctrl_mu);
  int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
  if (cur != OBJC2_PCM_IN_CLOSED) {
    atomic_fetch_add_explicit(&s->media_reset_count, 1ull,
                              memory_order_relaxed);
    int32_t was_running =
        (cur == OBJC2_PCM_IN_RUNNING || s->interrupted_was_running != 0) ? 1
                                                                         : 0;
    s->interrupted_was_running = 0;
    if (s->au != NULL) {
      (void)AudioOutputUnitStop(s->au);
      (void)AudioUnitUninitialize(s->au);
      (void)AudioComponentInstanceDispose(s->au);
      s->au = NULL;
    }
    AudioComponentInstance fresh = NULL;
    if (objc2_pcm_in_build_audio_unit(s, &fresh) == noErr && fresh != NULL) {
      s->au = fresh;
      if (was_running != 0) {
        (void)objc2_pcm_audio_session_ensure_active();
        objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_RUNNING);
        if (AudioOutputUnitStart(s->au) != noErr) {
          objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_SUSPENDED);
        }
      } else if (cur == OBJC2_PCM_IN_RUNNING) {
        objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_SUSPENDED);
      }
    } else {
      objc2_pcm_in_store_state_if_open(s, OBJC2_PCM_IN_SUSPENDED);
    }
  }
  pthread_mutex_unlock(&s->ctrl_mu);
}

static void objc2_pcm_in_async_dispose(void *raw) {
  objc2_pcm_in_inner_t *s = (objc2_pcm_in_inner_t *)raw;
  if (s == NULL) {
    return;
  }
  pthread_mutex_lock(&s->ctrl_mu);
  atomic_store_explicit(&s->state, OBJC2_PCM_IN_CLOSED, memory_order_release);
  AudioComponentInstance au = s->au;
  void *obs = s->session_obs;
  s->session_obs = NULL;
  if (au != NULL) {
    (void)AudioOutputUnitStop(au);
    s->au = NULL;
    AudioUnitUninitialize(au);
    AudioComponentInstanceDispose(au);
  } else {
    s->au = NULL;
  }
  pthread_mutex_unlock(&s->ctrl_mu);
  if (obs != NULL) {
    objc2_pcm_session_detach_observers(obs);
  }
  objc2_pcm_in_inner_release(s);
}
#endif

static void objc2_pcm_in_cleanup(objc2_pcm_in_inner_t *s) {
  if (s == NULL) {
    return;
  }
  int32_t prev = atomic_exchange_explicit(&s->state, OBJC2_PCM_IN_CLOSED,
                                          memory_order_acq_rel);
  if (prev == OBJC2_PCM_IN_CLOSED) {
    return;
  }
#if OBJC2_PCM_IN_HAS_AU
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&s->ctrl_mu);
    atomic_store_explicit(&s->state, OBJC2_PCM_IN_CLOSED, memory_order_release);
    AudioComponentInstance au = s->au;
    void *obs = s->session_obs;
    s->session_obs = NULL;
    if (au != NULL) {
      (void)AudioOutputUnitStop(au);
      s->au = NULL;
      AudioUnitUninitialize(au);
      AudioComponentInstanceDispose(au);
    } else {
      s->au = NULL;
    }
    pthread_mutex_unlock(&s->ctrl_mu);
    if (obs != NULL) {
      objc2_pcm_session_detach_observers(obs);
    }
  }
#endif
}

static void objc2_pcm_in_finalize(void *p) {
  objc2_pcm_in_handle_t *h = (objc2_pcm_in_handle_t *)p;
  if (h == NULL || h->inner == NULL) {
    return;
  }
  objc2_pcm_in_inner_t *s = h->inner;
  h->inner = NULL;
  int32_t prev = atomic_exchange_explicit(&s->state, OBJC2_PCM_IN_CLOSED,
                                          memory_order_acq_rel);
#if OBJC2_PCM_IN_HAS_AU
  if (prev != OBJC2_PCM_IN_CLOSED && (s->au != NULL || s->session_obs != NULL)) {
    /* Never release GIL or block synchronously in a GC finalizer. */
    dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), s,
                     objc2_pcm_in_async_dispose);
    return;
  }
#else
  (void)prev;
#endif
  objc2_pcm_in_inner_release(s);
}

MOONBIT_FFI_EXPORT
void *objc2_pcm_in_create(double sample_rate, int32_t channels,
                          int32_t frames_per_buffer,
                          int32_t ring_capacity_frames, int32_t offline,
                          int32_t *out_status) {
  if (out_status != NULL) {
    *out_status = 0;
  }
  if (sample_rate <= 0.0 || channels <= 0 || channels > 32 ||
      frames_per_buffer <= 0) {
    if (out_status != NULL) {
      *out_status = -50; /* paramErr */
    }
    return NULL;
  }

  uint32_t min_ring = (uint32_t)frames_per_buffer * 8u;
  if (min_ring < 2048u && ring_capacity_frames <= 0) {
    min_ring = 2048u;
  }
  uint32_t want_ring = ring_capacity_frames > 0
                           ? (uint32_t)ring_capacity_frames
                           : min_ring;
  if (want_ring < (uint32_t)frames_per_buffer) {
    want_ring = (uint32_t)frames_per_buffer;
  }
  uint32_t ring_frames = objc2_pcm_in_next_pow2(want_ring);
  uint32_t scratch_frames = (uint32_t)frames_per_buffer;
  if (scratch_frames < 4096u) {
    scratch_frames = 4096u;
  }
  if (ring_frames == 0u ||
      (size_t)ring_frames > SIZE_MAX / (size_t)channels / sizeof(float) ||
      (size_t)scratch_frames > SIZE_MAX / (size_t)channels / sizeof(float)) {
    if (out_status != NULL) {
      *out_status = -50;
    }
    return NULL;
  }

  objc2_pcm_in_handle_t *h =
      (objc2_pcm_in_handle_t *)moonbit_make_external_object(
          objc2_pcm_in_finalize, sizeof(objc2_pcm_in_handle_t));
  if (h == NULL) {
    if (out_status != NULL) {
      *out_status = -108;
    }
    return NULL;
  }
  h->inner = NULL;

  objc2_pcm_in_inner_t *s =
      (objc2_pcm_in_inner_t *)calloc(1, sizeof(objc2_pcm_in_inner_t));
  if (s == NULL) {
    moonbit_decref(h);
    if (out_status != NULL) {
      *out_status = -108;
    }
    return NULL;
  }
  atomic_init(&s->refs, 1);
  s->sample_rate = sample_rate;
  s->channels = (uint32_t)channels;
  s->frames_per_buffer = (uint32_t)frames_per_buffer;
  s->ring_frames = ring_frames;
  s->ring_mask = ring_frames - 1u;
  s->scratch_frames = scratch_frames;
  s->offline = offline ? 1 : 0;
  atomic_init(&s->write_frame, 0ull);
  atomic_init(&s->read_frame, 0ull);
  atomic_init(&s->frames_captured, 0ull);
  atomic_init(&s->overrun_frames, 0ull);
  atomic_init(&s->interruption_count, 0ull);
  atomic_init(&s->media_reset_count, 0ull);
  atomic_init(&s->state, OBJC2_PCM_IN_IDLE);
#if OBJC2_PCM_IN_HAS_AU
  pthread_mutex_init(&s->ctrl_mu, NULL);
#endif

  s->ring = (float *)calloc((size_t)ring_frames * (size_t)channels, sizeof(float));
  s->scratch =
      (float *)calloc((size_t)scratch_frames * (size_t)channels, sizeof(float));
  if (s->ring == NULL || s->scratch == NULL) {
    objc2_pcm_in_inner_release(s);
    moonbit_decref(h);
    if (out_status != NULL) {
      *out_status = -108;
    }
    return NULL;
  }

  if (!s->offline) {
#if OBJC2_PCM_IN_HAS_AU
    OSStatus err = noErr;
    AudioComponentInstance au = NULL;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      err = objc2_pcm_in_build_audio_unit(s, &au);
    }
    if (err != noErr || au == NULL) {
      objc2_pcm_in_inner_release(s);
      moonbit_decref(h);
      if (out_status != NULL) {
        *out_status = (int32_t)err;
      }
      return NULL;
    }
    s->au = au;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      s->session_obs = objc2_pcm_session_attach_observers(
          s, objc2_pcm_in_inner_retain, objc2_pcm_in_inner_release,
          objc2_pcm_in_on_interruption, objc2_pcm_in_on_media_reset);
    }
#else
    objc2_pcm_in_inner_release(s);
    moonbit_decref(h);
    if (out_status != NULL) {
      *out_status = -4; /* unimpErr on watchOS */
    }
    return NULL;
#endif
  }

  h->inner = s;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_start(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return -50;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_IN_CLOSED) {
    return -50;
  }
  if (st == OBJC2_PCM_IN_RUNNING) {
    return 0;
  }
#if OBJC2_PCM_IN_HAS_AU
  if (!s->offline) {
    OSStatus err = noErr;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      pthread_mutex_lock(&s->ctrl_mu);
      int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
      if (cur == OBJC2_PCM_IN_CLOSED || s->au == NULL) {
        err = -50;
      } else if (cur != OBJC2_PCM_IN_RUNNING) {
        s->interrupted_was_running = 0;
        (void)objc2_pcm_audio_session_ensure_active();
        atomic_store_explicit(&s->state, OBJC2_PCM_IN_RUNNING,
                              memory_order_release);
        err = AudioOutputUnitStart(s->au);
        if (err != noErr) {
          atomic_store_explicit(&s->state, cur, memory_order_release);
        }
      }
      pthread_mutex_unlock(&s->ctrl_mu);
    }
    return (int32_t)err;
  }
#endif
  atomic_store_explicit(&s->state, OBJC2_PCM_IN_RUNNING, memory_order_release);
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_suspend(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return -50;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_IN_CLOSED) {
    return -50;
  }
  if (st != OBJC2_PCM_IN_RUNNING) {
    return 0;
  }
#if OBJC2_PCM_IN_HAS_AU
  if (!s->offline) {
    OSStatus err = noErr;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      pthread_mutex_lock(&s->ctrl_mu);
      int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
      if (cur == OBJC2_PCM_IN_CLOSED || s->au == NULL) {
        err = -50;
      } else if (cur == OBJC2_PCM_IN_RUNNING) {
        s->interrupted_was_running = 0;
        err = AudioOutputUnitStop(s->au);
        if (err == noErr) {
          atomic_store_explicit(&s->state, OBJC2_PCM_IN_SUSPENDED,
                                memory_order_release);
        }
      }
      pthread_mutex_unlock(&s->ctrl_mu);
    }
    return (int32_t)err;
  }
#endif
  atomic_store_explicit(&s->state, OBJC2_PCM_IN_SUSPENDED,
                        memory_order_release);
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_resume(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return -50;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_IN_CLOSED) {
    return -50;
  }
  if (st == OBJC2_PCM_IN_RUNNING) {
    return 0;
  }
  return objc2_pcm_in_start(handle);
}

MOONBIT_FFI_EXPORT
void objc2_pcm_in_close(void *handle) {
  objc2_pcm_in_cleanup(objc2_pcm_in_get(handle));
}

MOONBIT_FFI_EXPORT
void objc2_pcm_in_clear_buffer(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL || s->ring == NULL) {
    return;
  }
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_acquire);
  atomic_store_explicit(&s->read_frame, wr, memory_order_release);
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_pull_f32_samples(void *handle, float *dst,
                                      int32_t max_frames) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL || dst == NULL || max_frames <= 0) {
    return 0;
  }
  if (atomic_load_explicit(&s->state, memory_order_acquire) ==
      OBJC2_PCM_IN_CLOSED) {
    return 0;
  }
  /* Strictly clamp to destination FixedArray[Float] length. */
  int32_t dst_floats = Moonbit_array_length(dst);
  int32_t cap_frames = dst_floats / (int32_t)s->channels;
  int32_t n = max_frames < cap_frames ? max_frames : cap_frames;
  if (n <= 0) {
    return 0;
  }
  return (int32_t)objc2_pcm_in_ring_pull(s, dst, (uint32_t)n);
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_push_offline_f32(void *handle, float *samples,
                                      int32_t frame_count) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL || samples == NULL || frame_count <= 0) {
    return 0;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_IN_CLOSED || (!s->offline && st == OBJC2_PCM_IN_RUNNING)) {
    return 0;
  }
  int32_t total_floats = Moonbit_array_length(samples);
  int32_t max_frames = total_floats / (int32_t)s->channels;
  int32_t n = frame_count < max_frames ? frame_count : max_frames;
  if (n <= 0) {
    return 0;
  }
  return (int32_t)objc2_pcm_in_ring_push(s, samples, (uint32_t)n);
}

MOONBIT_FFI_EXPORT
double objc2_pcm_in_sample_rate(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  return s != NULL ? s->sample_rate : 0.0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_channels(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  return s != NULL ? (int32_t)s->channels : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_frames_per_buffer(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  return s != NULL ? (int32_t)s->frames_per_buffer : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_ring_capacity_frames(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  return s != NULL ? (int32_t)s->ring_frames : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_available_frames(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return 0;
  }
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_acquire);
  uint64_t rd = atomic_load_explicit(&s->read_frame, memory_order_acquire);
  return wr >= rd ? (int32_t)(wr - rd) : 0;
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_in_frames_captured(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->frames_captured,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_in_overrun_frames(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->overrun_frames,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_in_interruption_count(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->interruption_count,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_in_media_reset_count(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->media_reset_count,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_in_state(void *handle) {
  objc2_pcm_in_inner_t *s = objc2_pcm_in_get(handle);
  if (s == NULL) {
    return OBJC2_PCM_IN_CLOSED;
  }
  return atomic_load_explicit(&s->state, memory_order_acquire);
}
