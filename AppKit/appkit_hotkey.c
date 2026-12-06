#include <TargetConditionals.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdint.h>
#include <stdlib.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#include <Carbon/Carbon.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <pthread.h>
#include <stdatomic.h>

static const OSType OBJC2_HOTKEY_SIG = 0x4F423248u; /* 'OB2H' */

typedef EventTargetRef (*objc2_hk_get_app_target_fn)(void);
typedef OSStatus (*objc2_hk_install_handler_fn)(EventTargetRef, EventHandlerUPP,
                                                ItemCount,
                                                const EventTypeSpec *, void *,
                                                EventHandlerRef *);
typedef OSStatus (*objc2_hk_get_param_fn)(EventRef, EventParamName,
                                          EventParamType, EventParamType *,
                                          ByteCount, ByteCount *, void *);
typedef UInt32 (*objc2_hk_get_kind_fn)(EventRef);
typedef OSStatus (*objc2_hk_register_fn)(UInt32, UInt32, EventHotKeyID,
                                         EventTargetRef, OptionBits,
                                         EventHotKeyRef *);
typedef OSStatus (*objc2_hk_unregister_fn)(EventHotKeyRef);

static objc2_hk_get_app_target_fn fn_GetApplicationEventTarget = NULL;
static objc2_hk_install_handler_fn fn_InstallEventHandler = NULL;
static objc2_hk_get_param_fn fn_GetEventParameter = NULL;
static objc2_hk_get_kind_fn fn_GetEventKind = NULL;
static objc2_hk_register_fn fn_RegisterEventHotKey = NULL;
static objc2_hk_unregister_fn fn_UnregisterEventHotKey = NULL;

static int objc2_hk_symbols_ready(void) {
  static dispatch_once_t once;
  static int ready = 0;
  dispatch_once(&once, ^{
    void *h = dlopen(
        "/System/Library/Frameworks/Carbon.framework/Frameworks/HIToolbox.framework/HIToolbox",
        RTLD_LAZY | RTLD_NOLOAD);
    if (h == NULL) {
      h = dlopen("/System/Library/Frameworks/Carbon.framework/Carbon",
                 RTLD_LAZY);
    }
    if (h == NULL) {
      h = RTLD_DEFAULT;
    }
    fn_GetApplicationEventTarget = (objc2_hk_get_app_target_fn)dlsym(
        h, "GetApplicationEventTarget");
    fn_InstallEventHandler =
        (objc2_hk_install_handler_fn)dlsym(h, "InstallEventHandler");
    fn_GetEventParameter =
        (objc2_hk_get_param_fn)dlsym(h, "GetEventParameter");
    fn_GetEventKind = (objc2_hk_get_kind_fn)dlsym(h, "GetEventKind");
    fn_RegisterEventHotKey =
        (objc2_hk_register_fn)dlsym(h, "RegisterEventHotKey");
    fn_UnregisterEventHotKey =
        (objc2_hk_unregister_fn)dlsym(h, "UnregisterEventHotKey");
    ready = (fn_GetApplicationEventTarget != NULL &&
             fn_InstallEventHandler != NULL && fn_GetEventParameter != NULL &&
             fn_GetEventKind != NULL && fn_RegisterEventHotKey != NULL &&
             fn_UnregisterEventHotKey != NULL)
                ? 1
                : 0;
  });
  return ready;
}

typedef struct objc2_hotkey_entry {
  uint32_t id;
  EventHotKeyRef ref;
  void *box;
  void (*invoke)(void *box, uint32_t id, uint32_t is_release);
  int32_t has_release;
  _Atomic int32_t active;
  struct objc2_hotkey_entry *next;
} objc2_hotkey_entry_t;

typedef struct {
  objc2_hotkey_entry_t *entry;
} objc2_hotkey_handle_t;

static pthread_mutex_t objc2_hk_mu = PTHREAD_MUTEX_INITIALIZER;
static objc2_hotkey_entry_t *objc2_hk_head = NULL;
static uint32_t objc2_hk_next_id = 1u;
static EventHandlerRef objc2_hk_handler_ref = NULL;

static OSStatus objc2_appkit_hotkey_cb(EventHandlerCallRef next_handler,
                                       EventRef event, void *user_data) {
  (void)next_handler;
  (void)user_data;
  if (!objc2_hk_symbols_ready()) {
    return eventNotHandledErr;
  }
  EventHotKeyID hk_id;
  OSStatus err = fn_GetEventParameter(event, kEventParamDirectObject,
                                      typeEventHotKeyID, NULL, sizeof(hk_id),
                                      NULL, &hk_id);
  if (err != noErr || hk_id.signature != OBJC2_HOTKEY_SIG) {
    return eventNotHandledErr;
  }

  uint32_t is_release =
      (fn_GetEventKind(event) == kEventHotKeyReleased) ? 1u : 0u;
  uint32_t id = hk_id.id;

  /* Fast-path skip release events when this hotkey has no release callback so
   * we neither take the MoonBit GIL nor swallow the release event. */
  if (is_release != 0u) {
    int32_t wants_release = 0;
    pthread_mutex_lock(&objc2_hk_mu);
    for (objc2_hotkey_entry_t *cur = objc2_hk_head; cur != NULL;
         cur = cur->next) {
      if (cur->id == id &&
          atomic_load_explicit(&cur->active, memory_order_acquire) != 0) {
        wants_release = cur->has_release;
        break;
      }
    }
    pthread_mutex_unlock(&objc2_hk_mu);
    if (!wants_release) {
      return eventNotHandledErr;
    }
  }

  OBJC2_GIL_HOLD_SCOPE;
  void *box = NULL;
  void (*invoke)(void *, uint32_t, uint32_t) = NULL;
  pthread_mutex_lock(&objc2_hk_mu);
  for (objc2_hotkey_entry_t *cur = objc2_hk_head; cur != NULL; cur = cur->next) {
    if (cur->id == id &&
        atomic_load_explicit(&cur->active, memory_order_acquire) != 0) {
      if (is_release != 0u && !cur->has_release) {
        break;
      }
      box = cur->box;
      invoke = cur->invoke;
      if (box != NULL) {
        moonbit_incref(box);
      }
      break;
    }
  }
  pthread_mutex_unlock(&objc2_hk_mu);

  if (box != NULL && invoke != NULL) {
    invoke(box, id, is_release);
    moonbit_decref(box);
    return noErr;
  }
  if (box != NULL) {
    moonbit_decref(box);
  }
  return eventNotHandledErr;
}

static int objc2_hk_ensure_handler(void) {
  if (objc2_hk_handler_ref != NULL) {
    return 1;
  }
  EventTypeSpec specs[2] = {
      {kEventClassKeyboard, kEventHotKeyPressed},
      {kEventClassKeyboard, kEventHotKeyReleased},
  };
  EventTargetRef target = fn_GetApplicationEventTarget();
  if (target == NULL) {
    return 0;
  }
  EventHandlerRef ref = NULL;
  OSStatus err = fn_InstallEventHandler(
      target, (EventHandlerUPP)objc2_appkit_hotkey_cb, 2, specs, NULL, &ref);
  if (err != noErr || ref == NULL) {
    return 0;
  }
  objc2_hk_handler_ref = ref;
  return 1;
}

static void objc2_hotkey_async_teardown(void *raw) {
  objc2_hotkey_entry_t *entry = (objc2_hotkey_entry_t *)raw;
  if (entry == NULL) {
    return;
  }
  EventHotKeyRef hk_ref = entry->ref;
  entry->ref = NULL;
  void *box = entry->box;
  entry->box = NULL;
  entry->invoke = NULL;
  free(entry);
  if (hk_ref != NULL && fn_UnregisterEventHotKey != NULL) {
    fn_UnregisterEventHotKey(hk_ref);
  }
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
}

static void objc2_hotkey_release_entry(objc2_hotkey_entry_t *entry,
                                       int from_finalizer) {
  if (entry == NULL) {
    return;
  }
  if (atomic_exchange_explicit(&entry->active, 0, memory_order_acq_rel) == 0) {
    return;
  }
  pthread_mutex_lock(&objc2_hk_mu);
  objc2_hotkey_entry_t **pp = &objc2_hk_head;
  while (*pp != NULL) {
    if (*pp == entry) {
      *pp = entry->next;
      entry->next = NULL;
      break;
    }
    pp = &(*pp)->next;
  }
  pthread_mutex_unlock(&objc2_hk_mu);

  if (from_finalizer) {
    /* Never release the MoonBit GIL inside a GC finalizer; hand Carbon
     * unregistration and callback-box release to the main queue. */
    dispatch_async_f(dispatch_get_main_queue(), entry,
                     objc2_hotkey_async_teardown);
    return;
  }

  EventHotKeyRef hk_ref = entry->ref;
  entry->ref = NULL;
  if (hk_ref != NULL && fn_UnregisterEventHotKey != NULL) {
    OBJC2_GIL_RELEASE_SCOPE;
    fn_UnregisterEventHotKey(hk_ref);
  }
  void *box = entry->box;
  entry->box = NULL;
  entry->invoke = NULL;
  free(entry);
  if (box != NULL) {
    objc2_callback_box_release(box);
  }
}

static void objc2_hotkey_finalize(void *p) {
  objc2_hotkey_handle_t *h = (objc2_hotkey_handle_t *)p;
  if (h != NULL && h->entry != NULL) {
    objc2_hotkey_entry_t *entry = h->entry;
    h->entry = NULL;
    objc2_hotkey_release_entry(entry, 1);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_appkit_hotkey_register(
    uint32_t keycode, uint32_t modifiers, int32_t has_release, void *box,
    void (*invoke)(void *, uint32_t, uint32_t)) {
  if (box == NULL || invoke == NULL || !objc2_hk_symbols_ready()) {
    return NULL;
  }
  objc2_hotkey_handle_t *h =
      (objc2_hotkey_handle_t *)moonbit_make_external_object(
          objc2_hotkey_finalize, sizeof(objc2_hotkey_handle_t));
  if (h == NULL) {
    return NULL;
  }
  h->entry = NULL;

  objc2_hotkey_entry_t *entry =
      (objc2_hotkey_entry_t *)calloc(1, sizeof(objc2_hotkey_entry_t));
  if (entry == NULL) {
    moonbit_decref(h);
    return NULL;
  }

  pthread_mutex_lock(&objc2_hk_mu);
  if (!objc2_hk_ensure_handler()) {
    pthread_mutex_unlock(&objc2_hk_mu);
    free(entry);
    moonbit_decref(h);
    return NULL;
  }
  uint32_t id = objc2_hk_next_id++;
  if (id == 0u) {
    id = objc2_hk_next_id++;
  }
  pthread_mutex_unlock(&objc2_hk_mu);

  EventHotKeyID hk_id = {OBJC2_HOTKEY_SIG, id};
  EventHotKeyRef hk_ref = NULL;
  OSStatus err = noErr;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    EventTargetRef target = fn_GetApplicationEventTarget();
    err = target != NULL ? fn_RegisterEventHotKey((UInt32)keycode,
                                                  (UInt32)modifiers, hk_id,
                                                  target, 0, &hk_ref)
                         : -1;
  }
  if (err != noErr || hk_ref == NULL) {
    free(entry);
    moonbit_decref(h);
    return NULL;
  }

  entry->id = id;
  entry->ref = hk_ref;
  entry->box = box;
  entry->invoke = invoke;
  entry->has_release = has_release ? 1 : 0;
  atomic_init(&entry->active, 1);
  objc2_callback_box_acquire(box);

  pthread_mutex_lock(&objc2_hk_mu);
  entry->next = objc2_hk_head;
  objc2_hk_head = entry;
  pthread_mutex_unlock(&objc2_hk_mu);

  h->entry = entry;
  return (void *)h;
}

MOONBIT_FFI_EXPORT
uint32_t objc2_appkit_hotkey_id(void *handle) {
  objc2_hotkey_handle_t *h = (objc2_hotkey_handle_t *)handle;
  if (h == NULL || h->entry == NULL) {
    return 0u;
  }
  return h->entry->id;
}

MOONBIT_FFI_EXPORT
int32_t objc2_appkit_hotkey_is_active(void *handle) {
  objc2_hotkey_handle_t *h = (objc2_hotkey_handle_t *)handle;
  if (h == NULL || h->entry == NULL) {
    return 0;
  }
  return atomic_load_explicit(&h->entry->active, memory_order_acquire) != 0 ? 1
                                                                           : 0;
}

MOONBIT_FFI_EXPORT
void objc2_appkit_hotkey_unregister(void *handle) {
  objc2_hotkey_handle_t *h = (objc2_hotkey_handle_t *)handle;
  if (h != NULL && h->entry != NULL) {
    objc2_hotkey_entry_t *entry = h->entry;
    h->entry = NULL;
    objc2_hotkey_release_entry(entry, 0);
  }
}

#else

MOONBIT_FFI_EXPORT
void *objc2_appkit_hotkey_register(
    uint32_t keycode, uint32_t modifiers, int32_t has_release, void *box,
    void (*invoke)(void *, uint32_t, uint32_t)) {
  (void)keycode;
  (void)modifiers;
  (void)has_release;
  (void)box;
  (void)invoke;
  return NULL;
}

MOONBIT_FFI_EXPORT
uint32_t objc2_appkit_hotkey_id(void *handle) {
  (void)handle;
  return 0u;
}

MOONBIT_FFI_EXPORT
int32_t objc2_appkit_hotkey_is_active(void *handle) {
  (void)handle;
  return 0;
}

MOONBIT_FFI_EXPORT
void objc2_appkit_hotkey_unregister(void *handle) { (void)handle; }

#endif
