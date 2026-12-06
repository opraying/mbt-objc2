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
#define OBJC2_HAS_AUDIO_UNIT 1
#include <AudioToolbox/AudioToolbox.h>
#include <dispatch/dispatch.h>
#include <pthread.h>
#else
#define OBJC2_HAS_AUDIO_UNIT 0
#endif
#else
#define OBJC2_HAS_AUDIO_UNIT 0
#endif

extern int32_t objc2_pcm_audio_session_ensure_active(void);
extern void *objc2_pcm_session_attach_observers(
    void *inner, void (*retain_fn)(void *), void (*release_fn)(void *),
    void (*on_interruption)(void *, int32_t, int32_t),
    void (*on_media_reset)(void *));
extern void objc2_pcm_session_detach_observers(void *observer_box);

enum {
  OBJC2_PCM_IDLE = 0,
  OBJC2_PCM_RUNNING = 1,
  OBJC2_PCM_SUSPENDED = 2,
  OBJC2_PCM_CLOSED = 3,
};

typedef struct {
  _Atomic int32_t refs;
  double sample_rate;
  uint32_t channels;
  uint32_t frames_per_buffer;
  uint32_t ring_frames;
  uint32_t ring_mask;
  float *ring;
  _Atomic uint64_t write_frame;
  _Atomic uint64_t read_frame;
  _Atomic uint64_t frames_rendered;
  _Atomic uint64_t underrun_frames;
  _Atomic uint64_t interruption_count;
  _Atomic uint64_t media_reset_count;
  _Atomic int32_t state;
  int32_t offline;
#if OBJC2_HAS_AUDIO_UNIT
  /* Control-plane mutex serializing start/suspend/close/latency/session hooks
   * on `au`. NEVER locked inside the real-time `objc2_pcm_render_cb`. */
  pthread_mutex_t ctrl_mu;
  AudioComponentInstance au;
  void *session_obs;
  int32_t interrupted_was_running;
  int32_t teardown_was_running;
#endif
} objc2_pcm_inner_t;

static void objc2_pcm_inner_retain(void *raw) {
  objc2_pcm_inner_t *s = (objc2_pcm_inner_t *)raw;
  if (s != NULL) {
    atomic_fetch_add_explicit(&s->refs, 1, memory_order_relaxed);
  }
}

static void objc2_pcm_inner_release(void *raw) {
  objc2_pcm_inner_t *s = (objc2_pcm_inner_t *)raw;
  if (s == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&s->refs, 1, memory_order_acq_rel) != 1) {
    return;
  }
#if OBJC2_HAS_AUDIO_UNIT
  pthread_mutex_destroy(&s->ctrl_mu);
#endif
  free(s->ring);
  s->ring = NULL;
  free(s);
}

typedef struct {
  objc2_pcm_inner_t *inner;
} objc2_pcm_handle_t;

static inline objc2_pcm_inner_t *objc2_pcm_get(void *handle) {
  objc2_pcm_handle_t *h = (objc2_pcm_handle_t *)handle;
  return h != NULL ? h->inner : NULL;
}

static uint32_t objc2_pcm_next_pow2(uint32_t v) {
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

static uint32_t objc2_pcm_ring_drain(objc2_pcm_inner_t *s, float *dst,
                                     uint32_t nframes) {
  if (s == NULL || dst == NULL || nframes == 0u || s->ring == NULL) {
    return 0u;
  }
  uint32_t ch = s->channels;
  uint64_t rd = atomic_load_explicit(&s->read_frame, memory_order_relaxed);
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_acquire);
  uint64_t avail = wr >= rd ? (wr - rd) : 0ull;
  uint32_t to_read =
      avail >= (uint64_t)nframes ? nframes : (uint32_t)avail;

  if (to_read > 0u) {
    uint32_t start = (uint32_t)(rd & (uint64_t)s->ring_mask);
    uint32_t first = s->ring_frames - start;
    if (first > to_read) {
      first = to_read;
    }
    memcpy(dst, s->ring + (size_t)start * ch,
           (size_t)first * ch * sizeof(float));
    uint32_t rem = to_read - first;
    if (rem > 0u) {
      memcpy(dst + (size_t)first * ch, s->ring,
             (size_t)rem * ch * sizeof(float));
    }
    atomic_store_explicit(&s->read_frame, rd + (uint64_t)to_read,
                          memory_order_release);
  }

  if (to_read < nframes) {
    uint32_t missing = nframes - to_read;
    memset(dst + (size_t)to_read * ch, 0,
           (size_t)missing * ch * sizeof(float));
    atomic_fetch_add_explicit(&s->underrun_frames, (uint64_t)missing,
                              memory_order_relaxed);
  }
  atomic_fetch_add_explicit(&s->frames_rendered, (uint64_t)nframes,
                            memory_order_release);
  return to_read;
}

#if OBJC2_HAS_AUDIO_UNIT
static OSStatus objc2_pcm_render_cb(void *inRefCon,
                                    AudioUnitRenderActionFlags *ioActionFlags,
                                    const AudioTimeStamp *inTimeStamp,
                                    UInt32 inBusNumber, UInt32 inNumberFrames,
                                    AudioBufferList *ioData) {
  (void)ioActionFlags;
  (void)inTimeStamp;
  (void)inBusNumber;
  objc2_pcm_inner_t *s = (objc2_pcm_inner_t *)inRefCon;
  if (s == NULL || ioData == NULL || ioData->mNumberBuffers == 0u) {
    return noErr;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  size_t frame_bytes = (size_t)s->channels * sizeof(float);
  size_t requested_bytes = (size_t)inNumberFrames * frame_bytes;
  for (UInt32 b = 0; b < ioData->mNumberBuffers; b++) {
    AudioBuffer *buf = &ioData->mBuffers[b];
    if (buf->mData == NULL) {
      continue;
    }
    size_t cap_bytes = (size_t)buf->mDataByteSize;
    size_t write_bytes =
        requested_bytes <= cap_bytes ? requested_bytes : cap_bytes;
    if (b == 0u && st == OBJC2_PCM_RUNNING && frame_bytes > 0u) {
      uint32_t max_frames = (uint32_t)(write_bytes / frame_bytes);
      if (max_frames > 0u) {
        objc2_pcm_ring_drain(s, (float *)buf->mData, max_frames);
      }
      size_t drained_bytes = (size_t)max_frames * frame_bytes;
      if (write_bytes > drained_bytes) {
        memset((uint8_t *)buf->mData + drained_bytes, 0,
               write_bytes - drained_bytes);
      }
    } else if (write_bytes > 0u) {
      memset(buf->mData, 0, write_bytes);
    }
    buf->mDataByteSize = (UInt32)write_bytes;
  }
  return noErr;
}

static OSStatus objc2_pcm_build_audio_unit(objc2_pcm_inner_t *s,
                                           AudioComponentInstance *out_au) {
  if (out_au != NULL) {
    *out_au = NULL;
  }
  AudioComponentDescription desc = {
      kAudioUnitType_Output,
#if TARGET_OS_OSX
      kAudioUnitSubType_DefaultOutput,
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
                             kAudioUnitScope_Input, 0, &asbd, sizeof(asbd));
  if (err == noErr) {
    /* Floor at 4096 frames so Bluetooth (AirPods) / HDMI / wake buffer
     * switches never fail with kAudioUnitErr_TooManyFramesToProcess. */
    UInt32 max_frames = (UInt32)s->frames_per_buffer;
    if (max_frames < 4096u) {
      max_frames = 4096u;
    }
    (void)AudioUnitSetProperty(
        au, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0,
        &max_frames, sizeof(max_frames));
    AURenderCallbackStruct cb = {objc2_pcm_render_cb, s};
    err = AudioUnitSetProperty(au, kAudioUnitProperty_SetRenderCallback,
                               kAudioUnitScope_Input, 0, &cb, sizeof(cb));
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

static inline void objc2_pcm_store_state_if_open(objc2_pcm_inner_t *s,
                                                 int32_t next) {
  int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
  while (cur != OBJC2_PCM_CLOSED) {
    if (atomic_compare_exchange_weak_explicit(&s->state, &cur, next,
                                              memory_order_acq_rel,
                                              memory_order_acquire)) {
      return;
    }
  }
}

static void objc2_pcm_on_interruption(void *raw, int32_t began,
                                      int32_t should_resume) {
  objc2_pcm_inner_t *s = (objc2_pcm_inner_t *)raw;
  if (s == NULL || s->offline) {
    return;
  }
  pthread_mutex_lock(&s->ctrl_mu);
  int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
  if (cur != OBJC2_PCM_CLOSED && s->au != NULL) {
    if (began != 0) {
      atomic_fetch_add_explicit(&s->interruption_count, 1ull,
                                memory_order_relaxed);
      if (cur == OBJC2_PCM_RUNNING) {
        s->interrupted_was_running = 1;
        (void)AudioOutputUnitStop(s->au);
        objc2_pcm_store_state_if_open(s, OBJC2_PCM_SUSPENDED);
      }
    } else if (should_resume != 0 && s->interrupted_was_running != 0 &&
               cur == OBJC2_PCM_SUSPENDED) {
      s->interrupted_was_running = 0;
      (void)objc2_pcm_audio_session_ensure_active();
      objc2_pcm_store_state_if_open(s, OBJC2_PCM_RUNNING);
      if (AudioOutputUnitStart(s->au) != noErr) {
        objc2_pcm_store_state_if_open(s, OBJC2_PCM_SUSPENDED);
      }
    } else {
      s->interrupted_was_running = 0;
    }
  }
  pthread_mutex_unlock(&s->ctrl_mu);
}

static void objc2_pcm_on_media_reset(void *raw) {
  objc2_pcm_inner_t *s = (objc2_pcm_inner_t *)raw;
  if (s == NULL || s->offline) {
    return;
  }
  pthread_mutex_lock(&s->ctrl_mu);
  int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
  if (cur != OBJC2_PCM_CLOSED) {
    atomic_fetch_add_explicit(&s->media_reset_count, 1ull,
                              memory_order_relaxed);
    int32_t was_running =
        (cur == OBJC2_PCM_RUNNING || s->interrupted_was_running != 0) ? 1 : 0;
    s->interrupted_was_running = 0;
    if (s->au != NULL) {
      if (cur == OBJC2_PCM_RUNNING) {
        (void)AudioOutputUnitStop(s->au);
      }
      (void)AudioUnitUninitialize(s->au);
      (void)AudioComponentInstanceDispose(s->au);
      s->au = NULL;
    }
    AudioComponentInstance fresh = NULL;
    if (objc2_pcm_build_audio_unit(s, &fresh) == noErr && fresh != NULL) {
      s->au = fresh;
      if (was_running != 0) {
        (void)objc2_pcm_audio_session_ensure_active();
        objc2_pcm_store_state_if_open(s, OBJC2_PCM_RUNNING);
        if (AudioOutputUnitStart(s->au) != noErr) {
          objc2_pcm_store_state_if_open(s, OBJC2_PCM_SUSPENDED);
        }
      } else if (cur == OBJC2_PCM_RUNNING) {
        objc2_pcm_store_state_if_open(s, OBJC2_PCM_SUSPENDED);
      }
    } else {
      objc2_pcm_store_state_if_open(s, OBJC2_PCM_SUSPENDED);
    }
  }
  pthread_mutex_unlock(&s->ctrl_mu);
}

static void objc2_pcm_async_dispose(void *raw) {
  objc2_pcm_inner_t *s = (objc2_pcm_inner_t *)raw;
  if (s == NULL) {
    return;
  }
  pthread_mutex_lock(&s->ctrl_mu);
  atomic_store_explicit(&s->state, OBJC2_PCM_CLOSED, memory_order_release);
  AudioComponentInstance au = s->au;
  void *obs = s->session_obs;
  s->au = NULL;
  s->session_obs = NULL;
  if (au != NULL) {
    (void)AudioOutputUnitStop(au);
    AudioUnitUninitialize(au);
    AudioComponentInstanceDispose(au);
  }
  pthread_mutex_unlock(&s->ctrl_mu);
  /* Detach NSNotificationCenter observers OUTSIDE ctrl_mu to avoid lock-order
   * inversion with interruption/reset callbacks that acquire ctrl_mu. */
  if (obs != NULL) {
    objc2_pcm_session_detach_observers(obs);
  }
  objc2_pcm_inner_release(s);
}
#endif

static void objc2_pcm_cleanup(objc2_pcm_inner_t *s) {
  if (s == NULL) {
    return;
  }
  int32_t prev = atomic_exchange_explicit(&s->state, OBJC2_PCM_CLOSED,
                                          memory_order_acq_rel);
  if (prev == OBJC2_PCM_CLOSED) {
    return;
  }
#if OBJC2_HAS_AUDIO_UNIT
  {
    /* Release GIL BEFORE acquiring ctrl_mu to keep lock order consistent. */
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&s->ctrl_mu);
    atomic_store_explicit(&s->state, OBJC2_PCM_CLOSED, memory_order_release);
    AudioComponentInstance au = s->au;
    void *obs = s->session_obs;
    s->au = NULL;
    s->session_obs = NULL;
    if (au != NULL) {
      (void)AudioOutputUnitStop(au);
      AudioUnitUninitialize(au);
      AudioComponentInstanceDispose(au);
    }
    pthread_mutex_unlock(&s->ctrl_mu);
    if (obs != NULL) {
      objc2_pcm_session_detach_observers(obs);
    }
  }
#endif
  float *ring = s->ring;
  s->ring = NULL;
  free(ring);
}

static void objc2_pcm_finalize(void *p) {
  objc2_pcm_handle_t *h = (objc2_pcm_handle_t *)p;
  if (h == NULL || h->inner == NULL) {
    return;
  }
  objc2_pcm_inner_t *s = h->inner;
  h->inner = NULL;
  int32_t prev = atomic_exchange_explicit(&s->state, OBJC2_PCM_CLOSED,
                                          memory_order_acq_rel);
#if OBJC2_HAS_AUDIO_UNIT
  if (prev != OBJC2_PCM_CLOSED && (s->au != NULL || s->session_obs != NULL)) {
    /* Never release the MoonBit GIL inside a GC finalizer; detach observers
     * and dispose the AudioUnit asynchronously on a utility queue, then drop
     * the handle's refcount on `s`. */
    s->teardown_was_running = (prev == OBJC2_PCM_RUNNING) ? 1 : 0;
    dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), s,
                     objc2_pcm_async_dispose);
    return;
  }
#else
  (void)prev;
#endif
  objc2_pcm_inner_release(s);
}

MOONBIT_FFI_EXPORT
void *objc2_pcm_create(double sample_rate, int32_t channels,
                       int32_t frames_per_buffer, int32_t ring_capacity_frames,
                       int32_t offline, int32_t *out_status) {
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
  uint32_t ring_frames = objc2_pcm_next_pow2(want_ring);
  if (ring_frames == 0u ||
      (size_t)ring_frames > SIZE_MAX / (size_t)channels / sizeof(float)) {
    if (out_status != NULL) {
      *out_status = -50;
    }
    return NULL;
  }

  objc2_pcm_handle_t *h = (objc2_pcm_handle_t *)moonbit_make_external_object(
      objc2_pcm_finalize, sizeof(objc2_pcm_handle_t));
  if (h == NULL) {
    if (out_status != NULL) {
      *out_status = -108; /* memFullErr */
    }
    return NULL;
  }
  h->inner = NULL;

  objc2_pcm_inner_t *s =
      (objc2_pcm_inner_t *)calloc(1, sizeof(objc2_pcm_inner_t));
  if (s == NULL) {
    moonbit_decref(h);
    if (out_status != NULL) {
      *out_status = -108; /* memFullErr */
    }
    return NULL;
  }
  atomic_init(&s->refs, 1);
  s->sample_rate = sample_rate;
  s->channels = (uint32_t)channels;
  s->frames_per_buffer = (uint32_t)frames_per_buffer;
  s->ring_frames = ring_frames;
  s->ring_mask = ring_frames - 1u;
  s->offline = offline ? 1 : 0;
  atomic_init(&s->write_frame, 0ull);
  atomic_init(&s->read_frame, 0ull);
  atomic_init(&s->frames_rendered, 0ull);
  atomic_init(&s->underrun_frames, 0ull);
  atomic_init(&s->interruption_count, 0ull);
  atomic_init(&s->media_reset_count, 0ull);
  atomic_init(&s->state, OBJC2_PCM_IDLE);
#if OBJC2_HAS_AUDIO_UNIT
  pthread_mutex_init(&s->ctrl_mu, NULL);
#endif

  s->ring = (float *)calloc((size_t)ring_frames * (size_t)channels, sizeof(float));
  if (s->ring == NULL) {
    objc2_pcm_inner_release(s);
    moonbit_decref(h);
    if (out_status != NULL) {
      *out_status = -108;
    }
    return NULL;
  }

  if (!s->offline) {
#if OBJC2_HAS_AUDIO_UNIT
    OSStatus err = noErr;
    AudioComponentInstance au = NULL;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      err = objc2_pcm_build_audio_unit(s, &au);
    }
    if (err != noErr || au == NULL) {
      objc2_pcm_inner_release(s);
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
          s, objc2_pcm_inner_retain, objc2_pcm_inner_release,
          objc2_pcm_on_interruption, objc2_pcm_on_media_reset);
    }
#else
    objc2_pcm_inner_release(s);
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
int32_t objc2_pcm_start(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return -50;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_CLOSED) {
    return -50;
  }
  if (st == OBJC2_PCM_RUNNING) {
    return 0;
  }
#if OBJC2_HAS_AUDIO_UNIT
  if (!s->offline) {
    OSStatus err = noErr;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      pthread_mutex_lock(&s->ctrl_mu);
      int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
      if (cur == OBJC2_PCM_CLOSED || s->au == NULL) {
        err = -50;
      } else if (cur != OBJC2_PCM_RUNNING) {
        s->interrupted_was_running = 0;
        (void)objc2_pcm_audio_session_ensure_active();
        atomic_store_explicit(&s->state, OBJC2_PCM_RUNNING,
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
  atomic_store_explicit(&s->state, OBJC2_PCM_RUNNING, memory_order_release);
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_suspend(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return -50;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_CLOSED) {
    return -50;
  }
  if (st != OBJC2_PCM_RUNNING) {
    return 0;
  }
#if OBJC2_HAS_AUDIO_UNIT
  if (!s->offline) {
    OSStatus err = noErr;
    {
      OBJC2_GIL_RELEASE_SCOPE;
      pthread_mutex_lock(&s->ctrl_mu);
      int32_t cur = atomic_load_explicit(&s->state, memory_order_acquire);
      if (cur == OBJC2_PCM_CLOSED || s->au == NULL) {
        err = -50;
      } else if (cur == OBJC2_PCM_RUNNING) {
        s->interrupted_was_running = 0;
        err = AudioOutputUnitStop(s->au);
        if (err == noErr) {
          atomic_store_explicit(&s->state, OBJC2_PCM_SUSPENDED,
                                memory_order_release);
        }
      }
      pthread_mutex_unlock(&s->ctrl_mu);
    }
    return (int32_t)err;
  }
#endif
  atomic_store_explicit(&s->state, OBJC2_PCM_SUSPENDED, memory_order_release);
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_resume(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return -50;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_CLOSED) {
    return -50;
  }
  if (st == OBJC2_PCM_RUNNING) {
    return 0;
  }
  return objc2_pcm_start(handle);
}

MOONBIT_FFI_EXPORT
void objc2_pcm_close(void *handle) {
  objc2_pcm_cleanup(objc2_pcm_get(handle));
}

MOONBIT_FFI_EXPORT
void objc2_pcm_clear_buffer(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL || s->ring == NULL) {
    return;
  }
  if (atomic_load_explicit(&s->state, memory_order_acquire) ==
      OBJC2_PCM_RUNNING) {
    return;
  }
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_acquire);
  atomic_store_explicit(&s->read_frame, wr, memory_order_release);
}

static int32_t objc2_pcm_push_raw(objc2_pcm_inner_t *s, const float *src,
                                  int32_t frame_count) {
  if (s == NULL || src == NULL || frame_count <= 0 || s->ring == NULL) {
    return 0;
  }
  if (atomic_load_explicit(&s->state, memory_order_acquire) ==
      OBJC2_PCM_CLOSED) {
    return 0;
  }
  uint32_t ch = s->channels;
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_relaxed);
  uint64_t rd = atomic_load_explicit(&s->read_frame, memory_order_acquire);
  uint64_t used = wr >= rd ? (wr - rd) : 0ull;
  uint64_t free_frames =
      (uint64_t)s->ring_frames > used ? ((uint64_t)s->ring_frames - used) : 0ull;
  uint32_t to_write = (uint64_t)frame_count <= free_frames
                          ? (uint32_t)frame_count
                          : (uint32_t)free_frames;
  if (to_write == 0u) {
    return 0;
  }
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
  return (int32_t)to_write;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_push_f32_samples(void *handle, float *samples,
                                   int32_t frame_count) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL || samples == NULL || frame_count <= 0) {
    return 0;
  }
  int32_t total_floats = Moonbit_array_length(samples);
  int32_t max_frames = total_floats / (int32_t)s->channels;
  int32_t n = frame_count < max_frames ? frame_count : max_frames;
  return objc2_pcm_push_raw(s, samples, n);
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_push_f32_bytes(void *handle, moonbit_bytes_t bytes,
                                 int32_t offset, int32_t frame_count) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL || bytes == NULL || offset < 0 || frame_count <= 0) {
    return 0;
  }
  int32_t total_bytes = Moonbit_array_length(bytes);
  if (offset > total_bytes) {
    return 0;
  }
  int32_t frame_bytes = (int32_t)s->channels * (int32_t)sizeof(float);
  int32_t max_frames = (total_bytes - offset) / frame_bytes;
  int32_t n = frame_count < max_frames ? frame_count : max_frames;
  if (n <= 0) {
    return 0;
  }
  const uint8_t *src_bytes = (const uint8_t *)bytes + offset;
  if (((uintptr_t)src_bytes & 3u) == 0u) {
    return objc2_pcm_push_raw(s, (const float *)src_bytes, n);
  }
  int32_t written_total = 0;
  float tmp[512];
  int32_t chunk_cap = 512 / (int32_t)s->channels;
  if (chunk_cap <= 0) {
    return 0;
  }
  while (written_total < n) {
    int32_t chunk = n - written_total;
    if (chunk > chunk_cap) {
      chunk = chunk_cap;
    }
    memcpy(tmp, src_bytes + (size_t)written_total * (size_t)frame_bytes,
           (size_t)chunk * (size_t)frame_bytes);
    int32_t w = objc2_pcm_push_raw(s, tmp, chunk);
    written_total += w;
    if (w < chunk) {
      break;
    }
  }
  return written_total;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_render_offline_f32(void *handle, float *out,
                                     int32_t frame_count) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL || out == NULL || frame_count <= 0) {
    return 0;
  }
  int32_t st = atomic_load_explicit(&s->state, memory_order_acquire);
  if (st == OBJC2_PCM_CLOSED || (!s->offline && st == OBJC2_PCM_RUNNING)) {
    return 0;
  }
  int32_t out_floats = Moonbit_array_length(out);
  int32_t max_frames = out_floats / (int32_t)s->channels;
  int32_t n = frame_count < max_frames ? frame_count : max_frames;
  if (n <= 0) {
    return 0;
  }
  return (int32_t)objc2_pcm_ring_drain(s, out, (uint32_t)n);
}

MOONBIT_FFI_EXPORT
double objc2_pcm_sample_rate(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  return s != NULL ? s->sample_rate : 0.0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_channels(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  return s != NULL ? (int32_t)s->channels : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_frames_per_buffer(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  return s != NULL ? (int32_t)s->frames_per_buffer : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_ring_capacity_frames(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  return s != NULL ? (int32_t)s->ring_frames : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_buffered_frames(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return 0;
  }
  uint64_t wr = atomic_load_explicit(&s->write_frame, memory_order_acquire);
  uint64_t rd = atomic_load_explicit(&s->read_frame, memory_order_acquire);
  return wr >= rd ? (int32_t)(wr - rd) : 0;
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_frames_rendered(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->frames_rendered,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_underrun_frames(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->underrun_frames,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
double objc2_pcm_output_latency_seconds(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL || s->offline) {
    return 0.0;
  }
#if OBJC2_HAS_AUDIO_UNIT
  double out = 0.0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&s->ctrl_mu);
    if (s->au != NULL) {
      Float64 latency = 0.0;
      UInt32 size = sizeof(latency);
      if (AudioUnitGetProperty(s->au, kAudioUnitProperty_Latency,
                               kAudioUnitScope_Global, 0, &latency,
                               &size) == noErr) {
        out = (double)latency;
      }
    }
    pthread_mutex_unlock(&s->ctrl_mu);
  }
  return out;
#else
  return 0.0;
#endif
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_interruption_count(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->interruption_count,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int64_t objc2_pcm_media_reset_count(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return 0;
  }
  return (int64_t)atomic_load_explicit(&s->media_reset_count,
                                       memory_order_acquire);
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_state(void *handle) {
  objc2_pcm_inner_t *s = objc2_pcm_get(handle);
  if (s == NULL) {
    return OBJC2_PCM_CLOSED;
  }
  return atomic_load_explicit(&s->state, memory_order_acquire);
}
