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

typedef struct {
  _Atomic int32_t active;
  AudioObjectID object_id;
  AudioObjectPropertyAddress addr;
  void *box;
  void (*invoke)(void *box, void *addrs, int32_t count);
} objc2_ca_listener_t;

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
                                     void *box,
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
#else
MOONBIT_FFI_EXPORT
void *objc2_ca_add_property_listener(uint32_t object_id, uint32_t selector,
                                     uint32_t scope, uint32_t element,
                                     void *box,
                                     void (*invoke)(void *, void *, int32_t)) {
  (void)object_id;
  (void)selector;
  (void)scope;
  (void)element;
  (void)box;
  (void)invoke;
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_ca_remove_property_listener(void *handle) { (void)handle; }
#endif
