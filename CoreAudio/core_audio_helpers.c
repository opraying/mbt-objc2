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
#include <stdlib.h>
#include <string.h>

typedef struct {
  _Atomic int32_t active;
  int32_t on_main;
  AudioObjectID object_id;
  AudioObjectPropertyAddress addr;
  void *box;
  void (*invoke)(void *box, void *addrs, int32_t count);
} objc2_ca_listener_t;

typedef struct {
  objc2_ca_listener_t *listener;
  uint32_t count;
  AudioObjectPropertyAddress addrs[];
} objc2_ca_main_ctx_t;

static void objc2_ca_main_trampoline(void *raw_ctx) {
  objc2_ca_main_ctx_t *ctx = (objc2_ca_main_ctx_t *)raw_ctx;
  if (ctx == NULL) {
    return;
  }
  objc2_ca_listener_t *l = ctx->listener;
  {
    OBJC2_GIL_HOLD_SCOPE;
    if (l != NULL &&
        atomic_load_explicit(&l->active, memory_order_acquire) != 0) {
      void *box = __atomic_load_n(&l->box, __ATOMIC_ACQUIRE);
      if (box != NULL && l->invoke != NULL) {
        moonbit_incref(box);
        l->invoke(box, (void *)ctx->addrs, (int32_t)ctx->count);
        moonbit_decref(box);
      }
    }
    if (l != NULL) {
      moonbit_decref(l);
    }
  }
  free(ctx);
}

static OSStatus objc2_ca_prop_listener(
    AudioObjectID inObjectID, UInt32 inNumberAddresses,
    const AudioObjectPropertyAddress *inAddresses, void *inClientData) {
  (void)inObjectID;
  objc2_ca_listener_t *l = (objc2_ca_listener_t *)inClientData;
  if (l == NULL ||
      atomic_load_explicit(&l->active, memory_order_acquire) == 0) {
    return noErr;
  }
  OBJC2_GIL_HOLD_SCOPE;
  if (atomic_load_explicit(&l->active, memory_order_acquire) == 0) {
    return noErr;
  }
  if (l->on_main) {
    size_t n = (size_t)inNumberAddresses;
    objc2_ca_main_ctx_t *ctx = (objc2_ca_main_ctx_t *)malloc(
        sizeof(objc2_ca_main_ctx_t) + n * sizeof(AudioObjectPropertyAddress));
    if (ctx == NULL) {
      return noErr;
    }
    moonbit_incref(l);
    ctx->listener = l;
    ctx->count = (uint32_t)n;
    if (n > 0 && inAddresses != NULL) {
      memcpy(ctx->addrs, inAddresses, n * sizeof(AudioObjectPropertyAddress));
    }
    dispatch_async_f(dispatch_get_main_queue(), ctx, objc2_ca_main_trampoline);
    return noErr;
  }
  void *box = __atomic_load_n(&l->box, __ATOMIC_ACQUIRE);
  if (box == NULL || l->invoke == NULL) {
    return noErr;
  }
  moonbit_incref(box);
  l->invoke(box, (void *)inAddresses, (int32_t)inNumberAddresses);
  moonbit_decref(box);
  return noErr;
}

static void objc2_ca_listener_cleanup(objc2_ca_listener_t *l) {
  if (l == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&l->active, 0, memory_order_acq_rel) == 0) {
    return;
  }
  {
    OBJC2_GIL_RELEASE_SCOPE;
    AudioObjectRemovePropertyListener(l->object_id, &l->addr,
                                      objc2_ca_prop_listener, l);
  }
  void *box = __atomic_exchange_n(&l->box, NULL, __ATOMIC_ACQ_REL);
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
}

static void objc2_ca_listener_finalize(void *p) {
  objc2_ca_listener_cleanup((objc2_ca_listener_t *)p);
}

MOONBIT_FFI_EXPORT
void *objc2_ca_add_property_listener(uint32_t object_id, uint32_t selector,
                                     uint32_t scope, uint32_t element,
                                     int32_t on_main, void *box,
                                     void (*invoke)(void *, void *, int32_t)) {
  if (box == NULL || invoke == NULL) {
    return NULL;
  }
  objc2_ca_listener_t *l = (objc2_ca_listener_t *)moonbit_make_external_object(
      objc2_ca_listener_finalize, sizeof(objc2_ca_listener_t));
  if (l == NULL) {
    return NULL;
  }
  atomic_init(&l->active, 1);
  l->on_main = on_main ? 1 : 0;
  l->object_id = (AudioObjectID)object_id;
  l->addr.mSelector = (AudioObjectPropertySelector)selector;
  l->addr.mScope = (AudioObjectPropertyScope)scope;
  l->addr.mElement = (AudioObjectPropertyElement)element;
  l->box = box;
  l->invoke = invoke;
  objc2_callback_box_acquire(box);

  OSStatus st = noErr;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    st = AudioObjectAddPropertyListener(l->object_id, &l->addr,
                                        objc2_ca_prop_listener, l);
  }
  if (st != noErr) {
    atomic_store_explicit(&l->active, 0, memory_order_release);
    void *b = __atomic_exchange_n(&l->box, NULL, __ATOMIC_ACQ_REL);
    if (b != NULL) {
      objc2_callback_box_release(b);
    }
    moonbit_decref(l);
    return NULL;
  }
  return (void *)l;
}

MOONBIT_FFI_EXPORT
void objc2_ca_remove_property_listener(void *handle) {
  objc2_ca_listener_cleanup((objc2_ca_listener_t *)handle);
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
