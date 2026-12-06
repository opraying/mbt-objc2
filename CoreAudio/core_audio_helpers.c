#include <TargetConditionals.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdatomic.h>
#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#include <CoreAudio/CoreAudio.h>
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <os/lock.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
  _Atomic int32_t refs;
  _Atomic int32_t active;
  int32_t on_main;
  AudioObjectID object_id;
  AudioObjectPropertyAddress addr;
  _Atomic(void *) box;
  void *teardown_box;
  void (*invoke)(void *box, void *addrs, int32_t count);
} objc2_ca_listener_inner_t;

typedef struct {
  objc2_ca_listener_inner_t *inner;
} objc2_ca_listener_handle_t;

typedef struct {
  objc2_ca_listener_inner_t *inner;
  uint32_t count;
  AudioObjectPropertyAddress addrs[];
} objc2_ca_main_ctx_t;

static int objc2_ca_listener_inner_try_retain(
    objc2_ca_listener_inner_t *inner) {
  if (inner == NULL) {
    return 0;
  }
  int32_t cur = atomic_load_explicit(&inner->refs, memory_order_acquire);
  while (cur > 0) {
    if (atomic_compare_exchange_weak_explicit(
            &inner->refs, &cur, cur + 1, memory_order_acq_rel,
            memory_order_acquire)) {
      return 1;
    }
  }
  return 0;
}

static void objc2_ca_listener_inner_release(objc2_ca_listener_inner_t *inner) {
  if (inner == NULL) {
    return;
  }
  if (atomic_fetch_sub_explicit(&inner->refs, 1, memory_order_acq_rel) == 1) {
    free(inner);
  }
}

static void objc2_ca_main_trampoline(void *raw_ctx) {
  objc2_ca_main_ctx_t *ctx = (objc2_ca_main_ctx_t *)raw_ctx;
  if (ctx == NULL) {
    return;
  }
  objc2_ca_listener_inner_t *inner = ctx->inner;
  if (inner != NULL &&
      atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
    OBJC2_GIL_HOLD_SCOPE;
    if (atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
      void *box = atomic_load_explicit(&inner->box, memory_order_acquire);
      if (box != NULL && inner->invoke != NULL) {
        moonbit_incref(box);
        inner->invoke(box, (void *)ctx->addrs, (int32_t)ctx->count);
        moonbit_decref(box);
      }
    }
  }
  objc2_ca_listener_inner_release(inner);
  free(ctx);
}

static OSStatus objc2_ca_prop_listener(
    AudioObjectID inObjectID, UInt32 inNumberAddresses,
    const AudioObjectPropertyAddress *inAddresses, void *inClientData) {
  (void)inObjectID;
  objc2_ca_listener_inner_t *inner = (objc2_ca_listener_inner_t *)inClientData;
  if (!objc2_ca_listener_inner_try_retain(inner)) {
    return noErr;
  }
  if (atomic_load_explicit(&inner->active, memory_order_acquire) == 0) {
    objc2_ca_listener_inner_release(inner);
    return noErr;
  }
  if (inner->on_main) {
    size_t n = (size_t)inNumberAddresses;
    objc2_ca_main_ctx_t *ctx = (objc2_ca_main_ctx_t *)malloc(
        sizeof(objc2_ca_main_ctx_t) + n * sizeof(AudioObjectPropertyAddress));
    if (ctx == NULL) {
      objc2_ca_listener_inner_release(inner);
      return noErr;
    }
    /* Transfer our retained ref on inner to ctx; never touch MoonBit GC here. */
    ctx->inner = inner;
    ctx->count = (uint32_t)n;
    if (n > 0 && inAddresses != NULL) {
      memcpy(ctx->addrs, inAddresses, n * sizeof(AudioObjectPropertyAddress));
    }
    dispatch_async_f(dispatch_get_main_queue(), ctx, objc2_ca_main_trampoline);
    return noErr;
  }
  {
    OBJC2_GIL_HOLD_SCOPE;
    if (atomic_load_explicit(&inner->active, memory_order_acquire) != 0) {
      void *box = atomic_load_explicit(&inner->box, memory_order_acquire);
      if (box != NULL && inner->invoke != NULL) {
        moonbit_incref(box);
        inner->invoke(box, (void *)inAddresses, (int32_t)inNumberAddresses);
        moonbit_decref(box);
      }
    }
  }
  objc2_ca_listener_inner_release(inner);
  return noErr;
}

static void objc2_ca_listener_async_teardown(void *raw) {
  objc2_ca_listener_inner_t *inner = (objc2_ca_listener_inner_t *)raw;
  if (inner == NULL) {
    return;
  }
  void *box = inner->teardown_box;
  inner->teardown_box = NULL;
  AudioObjectRemovePropertyListener(inner->object_id, &inner->addr,
                                    objc2_ca_prop_listener, inner);
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
  objc2_ca_listener_inner_release(inner);
}

static void objc2_ca_listener_cleanup(objc2_ca_listener_inner_t *inner,
                                      int from_finalizer) {
  if (inner == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&inner->active, 0, memory_order_acq_rel) == 0) {
    return;
  }
  void *box = atomic_exchange_explicit(&inner->box, NULL, memory_order_acq_rel);
  if (from_finalizer) {
    /* Never release the MoonBit GIL inside a GC finalizer. */
    inner->teardown_box = box;
    dispatch_async_f(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), inner,
                     objc2_ca_listener_async_teardown);
    return;
  }
  {
    OBJC2_GIL_RELEASE_SCOPE;
    AudioObjectRemovePropertyListener(inner->object_id, &inner->addr,
                                      objc2_ca_prop_listener, inner);
  }
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
  objc2_ca_listener_inner_release(inner);
}

static void objc2_ca_listener_finalize(void *p) {
  objc2_ca_listener_handle_t *h = (objc2_ca_listener_handle_t *)p;
  if (h != NULL && h->inner != NULL) {
    objc2_ca_listener_inner_t *inner = h->inner;
    h->inner = NULL;
    objc2_ca_listener_cleanup(inner, 1);
    objc2_ca_listener_inner_release(inner);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_ca_add_property_listener(uint32_t object_id, uint32_t selector,
                                     uint32_t scope, uint32_t element,
                                     int32_t on_main, void *box,
                                     void (*invoke)(void *, void *, int32_t)) {
  if (box == NULL || invoke == NULL) {
    return NULL;
  }
  objc2_ca_listener_handle_t *h =
      (objc2_ca_listener_handle_t *)moonbit_make_external_object(
          objc2_ca_listener_finalize, sizeof(objc2_ca_listener_handle_t));
  if (h == NULL) {
    return NULL;
  }
  h->inner = NULL;

  objc2_ca_listener_inner_t *inner = (objc2_ca_listener_inner_t *)calloc(
      1, sizeof(objc2_ca_listener_inner_t));
  if (inner == NULL) {
    moonbit_decref(h);
    return NULL;
  }
  /* 1 ref for GC handle + 1 ref for CoreAudio listener registration. */
  atomic_init(&inner->refs, 2);
  atomic_init(&inner->active, 1);
  inner->on_main = on_main ? 1 : 0;
  inner->object_id = (AudioObjectID)object_id;
  inner->addr.mSelector = (AudioObjectPropertySelector)selector;
  inner->addr.mScope = (AudioObjectPropertyScope)scope;
  inner->addr.mElement = (AudioObjectPropertyElement)element;
  atomic_init(&inner->box, box);
  inner->invoke = invoke;
  objc2_callback_box_acquire(box);

  OSStatus st = noErr;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    st = AudioObjectAddPropertyListener(inner->object_id, &inner->addr,
                                        objc2_ca_prop_listener, inner);
  }
  if (st != noErr) {
    atomic_store_explicit(&inner->active, 0, memory_order_release);
    void *b = atomic_exchange_explicit(&inner->box, NULL, memory_order_acq_rel);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    objc2_ca_listener_inner_release(inner);
    objc2_ca_listener_inner_release(inner);
    moonbit_decref(h);
    return NULL;
  }
  h->inner = inner;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
void objc2_ca_remove_property_listener(void *handle) {
  objc2_ca_listener_handle_t *h = (objc2_ca_listener_handle_t *)handle;
  if (h != NULL && h->inner != NULL) {
    objc2_ca_listener_cleanup(h->inner, 0);
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_ca_get_property_u32(uint32_t object_id, uint32_t selector,
                                  uint32_t scope, uint32_t element,
                                  uint32_t *out_val) {
  AudioObjectPropertyAddress addr = {
      .mSelector = (AudioObjectPropertySelector)selector,
      .mScope = (AudioObjectPropertyScope)scope,
      .mElement = (AudioObjectPropertyElement)element,
  };
  UInt32 val = 0;
  UInt32 size = (UInt32)sizeof(UInt32);
  OSStatus st = noErr;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    st = AudioObjectGetPropertyData((AudioObjectID)object_id, &addr, 0, NULL,
                                    &size, &val);
  }
  if (st == noErr && out_val != NULL) {
    *out_val = (uint32_t)val;
  }
  return (int32_t)st;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ca_set_property_u32(uint32_t object_id, uint32_t selector,
                                  uint32_t scope, uint32_t element,
                                  uint32_t val) {
  AudioObjectPropertyAddress addr = {
      .mSelector = (AudioObjectPropertySelector)selector,
      .mScope = (AudioObjectPropertyScope)scope,
      .mElement = (AudioObjectPropertyElement)element,
  };
  UInt32 v = (UInt32)val;
  OSStatus st = noErr;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    st = AudioObjectSetPropertyData((AudioObjectID)object_id, &addr, 0, NULL,
                                    (UInt32)sizeof(UInt32), &v);
  }
  return (int32_t)st;
}

#define OBJC2_CA_ASYNC_SLOTS 32

typedef struct {
  uint32_t object_id;
  uint32_t selector;
  uint32_t scope;
  uint32_t element;
  uint32_t val;
  int occupied;
} objc2_ca_async_slot_t;

static os_unfair_lock g_ca_async_lock = OS_UNFAIR_LOCK_INIT;
static objc2_ca_async_slot_t g_ca_async_slots[OBJC2_CA_ASYNC_SLOTS];
static int g_ca_async_scheduled = 0;
static dispatch_queue_t g_ca_async_queue = NULL;
static dispatch_once_t g_ca_async_once = 0;

static void objc2_ca_async_init_queue(void *ctx) {
  (void)ctx;
  dispatch_queue_attr_t attr = dispatch_queue_attr_make_with_qos_class(
      DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0);
  g_ca_async_queue =
      dispatch_queue_create("opraying.objc2.coreaudio.propwrite", attr);
}

static void objc2_ca_async_drain(void *ctx) {
  (void)ctx;
  for (;;) {
    objc2_ca_async_slot_t job;
    int found = 0;
    os_unfair_lock_lock(&g_ca_async_lock);
    for (int i = 0; i < OBJC2_CA_ASYNC_SLOTS; i++) {
      if (g_ca_async_slots[i].occupied) {
        job = g_ca_async_slots[i];
        g_ca_async_slots[i].occupied = 0;
        found = 1;
        break;
      }
    }
    if (!found) {
      g_ca_async_scheduled = 0;
      os_unfair_lock_unlock(&g_ca_async_lock);
      return;
    }
    os_unfair_lock_unlock(&g_ca_async_lock);

    AudioObjectPropertyAddress addr = {
        .mSelector = (AudioObjectPropertySelector)job.selector,
        .mScope = (AudioObjectPropertyScope)job.scope,
        .mElement = (AudioObjectPropertyElement)job.element,
    };
    UInt32 v = (UInt32)job.val;
    (void)AudioObjectSetPropertyData((AudioObjectID)job.object_id, &addr, 0,
                                     NULL, (UInt32)sizeof(UInt32), &v);
  }
}

MOONBIT_FFI_EXPORT
void objc2_ca_set_property_u32_async(uint32_t object_id, uint32_t selector,
                                     uint32_t scope, uint32_t element,
                                     uint32_t val) {
  dispatch_once_f(&g_ca_async_once, NULL, objc2_ca_async_init_queue);
  int should_dispatch = 0;
  os_unfair_lock_lock(&g_ca_async_lock);
  int free_idx = -1;
  int match_idx = -1;
  for (int i = 0; i < OBJC2_CA_ASYNC_SLOTS; i++) {
    if (g_ca_async_slots[i].occupied) {
      if (g_ca_async_slots[i].object_id == object_id &&
          g_ca_async_slots[i].selector == selector &&
          g_ca_async_slots[i].scope == scope &&
          g_ca_async_slots[i].element == element) {
        match_idx = i;
        break;
      }
    } else if (free_idx < 0) {
      free_idx = i;
    }
  }
  int idx = match_idx >= 0 ? match_idx : (free_idx >= 0 ? free_idx : 0);
  g_ca_async_slots[idx].object_id = object_id;
  g_ca_async_slots[idx].selector = selector;
  g_ca_async_slots[idx].scope = scope;
  g_ca_async_slots[idx].element = element;
  g_ca_async_slots[idx].val = val;
  g_ca_async_slots[idx].occupied = 1;
  if (!g_ca_async_scheduled) {
    g_ca_async_scheduled = 1;
    should_dispatch = 1;
  }
  os_unfair_lock_unlock(&g_ca_async_lock);
  if (should_dispatch && g_ca_async_queue != NULL) {
    dispatch_async_f(g_ca_async_queue, NULL, objc2_ca_async_drain);
  }
}

MOONBIT_FFI_EXPORT
int32_t *objc2_ca_get_property_u32_array(uint32_t object_id,
                                                      uint32_t selector,
                                                      uint32_t scope,
                                                      uint32_t element) {
  AudioObjectPropertyAddress addr = {
      .mSelector = (AudioObjectPropertySelector)selector,
      .mScope = (AudioObjectPropertyScope)scope,
      .mElement = (AudioObjectPropertyElement)element,
  };
  UInt32 size = 0;
  uint32_t *tmp = NULL;
  int32_t count = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (AudioObjectGetPropertyDataSize((AudioObjectID)object_id, &addr, 0, NULL,
                                       &size) == noErr &&
        size >= (UInt32)sizeof(uint32_t)) {
      tmp = (uint32_t *)malloc(size);
      if (tmp != NULL) {
        if (AudioObjectGetPropertyData((AudioObjectID)object_id, &addr, 0, NULL,
                                       &size, tmp) == noErr) {
          count = (int32_t)(size / (UInt32)sizeof(uint32_t));
        } else {
          free(tmp);
          tmp = NULL;
        }
      }
    }
  }
  int32_t *out = moonbit_make_int32_array(count, 0);
  if (tmp != NULL) {
    if (count > 0) {
      memcpy(out, tmp, (size_t)count * sizeof(uint32_t));
    }
    free(tmp);
  }
  return out;
}

MOONBIT_FFI_EXPORT
moonbit_string_t objc2_ca_get_property_string(uint32_t object_id,
                                              uint32_t selector,
                                              uint32_t scope,
                                              uint32_t element,
                                              int32_t *out_ok) {
  AudioObjectPropertyAddress addr = {
      .mSelector = (AudioObjectPropertySelector)selector,
      .mScope = (AudioObjectPropertyScope)scope,
      .mElement = (AudioObjectPropertyElement)element,
  };
  CFStringRef cf = NULL;
  UInt32 size = (UInt32)sizeof(CFStringRef);
  OSStatus st = noErr;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    st = AudioObjectGetPropertyData((AudioObjectID)object_id, &addr, 0, NULL,
                                    &size, &cf);
  }
  if (st != noErr || cf == NULL) {
    if (out_ok != NULL) {
      *out_ok = 0;
    }
    return moonbit_make_string_raw(0);
  }
  CFIndex len = CFStringGetLength(cf);
  if (len < 0 || len > INT32_MAX) {
    CFRelease(cf);
    if (out_ok != NULL) {
      *out_ok = 0;
    }
    return moonbit_make_string_raw(0);
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)len);
  if (len > 0) {
    CFStringGetCharacters(cf, CFRangeMake(0, len), (UniChar *)out);
  }
  CFRelease(cf);
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ca_get_stream_channel_count(uint32_t device_id, uint32_t scope) {
  AudioObjectPropertyAddress addr = {
      .mSelector = kAudioDevicePropertyStreamConfiguration,
      .mScope = (AudioObjectPropertyScope)scope,
      .mElement = kAudioObjectPropertyElementMain,
  };
  int32_t channels = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize((AudioObjectID)device_id, &addr, 0, NULL,
                                       &size) == noErr &&
        size > 0) {
      AudioBufferList *list = (AudioBufferList *)malloc(size);
      if (list != NULL) {
        if (AudioObjectGetPropertyData((AudioObjectID)device_id, &addr, 0, NULL,
                                       &size, list) == noErr) {
          for (UInt32 i = 0; i < list->mNumberBuffers; i++) {
            channels += (int32_t)list->mBuffers[i].mNumberChannels;
          }
        }
        free(list);
      }
    }
  }
  return channels;
}
#else
MOONBIT_FFI_EXPORT
void *objc2_ca_add_property_listener(uint32_t object_id, uint32_t selector,
                                     uint32_t scope, uint32_t element,
                                     int32_t on_main, void *box,
                                     void (*invoke)(void *, void *, int32_t)) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  (void)on_main;
  (void)box;
  (void)invoke;
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_ca_remove_property_listener(void *handle) { (void)handle; }

MOONBIT_FFI_EXPORT
int32_t objc2_ca_get_property_u32(uint32_t object_id, uint32_t selector,
                                  uint32_t scope, uint32_t element,
                                  uint32_t *out_val) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  (void)out_val;
  return -1;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ca_set_property_u32(uint32_t object_id, uint32_t selector,
                                  uint32_t scope, uint32_t element,
                                  uint32_t val) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  (void)val;
  return -1;
}

MOONBIT_FFI_EXPORT
void objc2_ca_set_property_u32_async(uint32_t object_id, uint32_t selector,
                                     uint32_t scope, uint32_t element,
                                     uint32_t val) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  (void)val;
}

MOONBIT_FFI_EXPORT
int32_t *objc2_ca_get_property_u32_array(uint32_t object_id,
                                                      uint32_t selector,
                                                      uint32_t scope,
                                                      uint32_t element) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  return moonbit_make_int32_array(0, 0);
}

MOONBIT_FFI_EXPORT
moonbit_string_t objc2_ca_get_property_string(uint32_t object_id,
                                              uint32_t selector,
                                              uint32_t scope,
                                              uint32_t element,
                                              int32_t *out_ok) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  if (out_ok != NULL) {
    *out_ok = 0;
  }
  return moonbit_make_string_raw(0);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ca_get_stream_channel_count(uint32_t device_id, uint32_t scope) {
  (void)device_id;
  (void)scope;
  return 0;
}
#endif
