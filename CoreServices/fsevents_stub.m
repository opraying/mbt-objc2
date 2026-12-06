/* Hand-written FSEvents cover (fsevents.mbt). FSEventStreamCreate takes a C
 * function pointer + FSEventStreamContext, which MoonBit cannot build, so the
 * C callback here forwards each batch to a MoonBit Block (block_id) kept in
 * the context's info slot. The Block's invoke takes the MoonBit lock itself,
 * so the callback below never touches the MoonBit heap. */

#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <Block.h>
#include <TargetConditionals.h>
#if TARGET_OS_OSX
#include <CoreServices/CoreServices.h>
#endif
#include <dispatch/dispatch.h>
#include <moonbit.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX

/* Owns one FSEventStreamRef (scheduled on queue). Uses a dynamically registered
 * NSObject subclass suffixed with `objc2_image_id()` so multiple MoonBit
 * dylibs/.node addons in the same process never collide on the ObjC class name. */
typedef struct {
  FSEventStreamRef stream;
  dispatch_queue_t queue;
  int started;
} objc2_fsevents_state_t;

static Class objc2_fsevents_box_cls = Nil;
static ptrdiff_t objc2_fsevents_state_off = 0;

static void objc2_fsevents_box_dealloc(id self, SEL _cmd) {
  (void)_cmd;
  objc2_fsevents_state_t **slot =
      (objc2_fsevents_state_t **)((char *)(void *)self +
                                  objc2_fsevents_state_off);
  objc2_fsevents_state_t *st = *slot;
  *slot = NULL;
  if (st != NULL) {
    FSEventStreamRef s = st->stream;
    dispatch_queue_t q = st->queue;
    int was_started = st->started;
    st->stream = NULL;
    st->queue = NULL;
    st->started = 0;
    free(st);
    if (s != NULL && q != NULL) {
      /* Tear down on the stream's own queue: this may run in a MoonBit
       * finalizer holding the MoonBit lock, and Stop/Invalidate can wait for
       * an in-flight callback that is itself waiting for that lock. */
      dispatch_async(q, ^{
        if (was_started) {
          FSEventStreamStop(s);
        }
        FSEventStreamInvalidate(s);
        FSEventStreamRelease(s);
      });
    } else if (s != NULL) {
      FSEventStreamRelease(s);
    }
    if (q != NULL) {
      dispatch_release(q);
    }
  }
  struct objc_super sup = {self, [NSObject class]};
  ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(
      &sup, sel_registerName("dealloc"));
}

static Class objc2_fsevents_ensure_box_class(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    char name[96];
    snprintf(name, sizeof(name), "Objc2FSEventWatcherBox_%llx",
             (unsigned long long)objc2_image_id());
    Class cls = objc_getClass(name);
    if (cls == Nil) {
      cls = objc_allocateClassPair([NSObject class], name, 0);
      if (cls != Nil) {
        class_addIvar(cls, "_state", sizeof(void *),
                      (uint8_t)__builtin_ctzl(sizeof(void *)), "^v");
        class_addMethod(cls, sel_registerName("dealloc"),
                        (IMP)objc2_fsevents_box_dealloc, "v@:");
        objc_registerClassPair(cls);
      }
    }
    if (cls != Nil) {
      Ivar iv = class_getInstanceVariable(cls, "_state");
      if (iv != NULL) {
        objc2_fsevents_state_off = ivar_getOffset(iv);
        objc2_fsevents_box_cls = cls;
      }
    }
  });
  return objc2_fsevents_box_cls;
}

static inline objc2_fsevents_state_t *objc2_fsevents_box_state(void *w) {
  id box = (id)objc2_unwrap(w);
  if (box == nil || objc2_fsevents_box_cls == Nil ||
      ![box isKindOfClass:objc2_fsevents_box_cls]) {
    return NULL;
  }
  return *(objc2_fsevents_state_t **)((char *)(void *)box +
                                      objc2_fsevents_state_off);
}

static const void *objc2_fsevents_info_retain(const void *info) {
  return info != NULL ? _Block_copy(info) : NULL;
}

static void objc2_fsevents_info_release(const void *info) {
  if (info != NULL) {
    _Block_release(info);
  }
}

/* Runs on the stream's dispatch queue. Paths are CFTypes (the create flag
 * kFSEventStreamCreateFlagUseCFTypes is forced): a CFArray of CFString, or
 * of CFDictionary with kFSEventStreamCreateFlagUseExtendedData. The batch
 * passed to the Block is an NSArray of @[path, @(flags), @(eventId)]. */
static void objc2_fsevents_callback(ConstFSEventStreamRef stream, void *info,
                                    size_t n, void *event_paths,
                                    const FSEventStreamEventFlags flags[],
                                    const FSEventStreamEventId ids[]) {
  (void)stream;
  if (info == NULL) {
    return;
  }
  @autoreleasepool {
    NSMutableArray *batch = nil;
    @try {
      NSArray *paths = (NSArray *)event_paths;
      NSUInteger count = paths != nil ? paths.count : 0;
      batch = [NSMutableArray arrayWithCapacity:n];
      for (size_t i = 0; i < n; i++) {
        id p = i < count ? paths[i] : nil;
        if ([p isKindOfClass:[NSDictionary class]]) {
          p = ((NSDictionary *)p)[(NSString *)kFSEventStreamEventExtendedDataPathKey];
        }
        if (![p isKindOfClass:[NSString class]]) {
          p = @"";
        }
        [batch addObject:@[ p, @((uint32_t)flags[i]), @((uint64_t)ids[i]) ]];
      }
    } @catch (id e) {
      (void)e;
      return;
    }
    void (^handler)(id) = (void (^)(id))info;
    handler(batch);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_fsevents_paths_new(void) {
  return objc2_wrap_returned([[NSMutableArray alloc] init], OBJC2_FAMILY_ALLOC);
}

MOONBIT_FFI_EXPORT
void objc2_fsevents_paths_add(void *paths, moonbit_string_t path) {
  NSMutableArray *arr = (NSMutableArray *)objc2_unwrap(paths);
  if (arr == nil) {
    return;
  }
  int32_t len = path != NULL ? (int32_t)Moonbit_array_length(path) : 0;
  NSString *s = [[NSString alloc] initWithCharacters:(const unichar *)path
                                              length:(NSUInteger)len];
  if (s != nil) {
    [arr addObject:s];
    [s release];
  }
}

MOONBIT_FFI_EXPORT
void *objc2_fsevents_watcher_create(void *paths, uint64_t since,
                                    double latency, uint32_t flags,
                                    void *queue, void *block) {
  NSArray *ps = (NSArray *)objc2_unwrap(paths);
  dispatch_queue_t q = (dispatch_queue_t)objc2_unwrap(queue);
  id b = (id)objc2_unwrap(block);
  if (ps == nil || ps.count == 0 || q == nil || b == nil) {
    return NULL;
  }
  FSEventStreamContext ctx = {0, (void *)b, objc2_fsevents_info_retain,
                              objc2_fsevents_info_release, NULL};
  FSEventStreamCreateFlags f =
      (FSEventStreamCreateFlags)flags | kFSEventStreamCreateFlagUseCFTypes;
  FSEventStreamRef s = FSEventStreamCreate(
      kCFAllocatorDefault, objc2_fsevents_callback, &ctx, (CFArrayRef)ps,
      (FSEventStreamEventId)since, (CFTimeInterval)latency, f);
  if (s == NULL) {
    return NULL;
  }
  Class box_cls = objc2_fsevents_ensure_box_class();
  if (box_cls == Nil) {
    FSEventStreamInvalidate(s);
    FSEventStreamRelease(s);
    return NULL;
  }
  objc2_fsevents_state_t *st =
      (objc2_fsevents_state_t *)calloc(1, sizeof(objc2_fsevents_state_t));
  if (st == NULL) {
    FSEventStreamInvalidate(s);
    FSEventStreamRelease(s);
    return NULL;
  }
  id box = [[box_cls alloc] init];
  if (box == nil) {
    free(st);
    FSEventStreamInvalidate(s);
    FSEventStreamRelease(s);
    return NULL;
  }
  FSEventStreamSetDispatchQueue(s, q);
  st->stream = s;
  st->queue = q;
  dispatch_retain(q);
  st->started = 0;
  *(objc2_fsevents_state_t **)((char *)(void *)box + objc2_fsevents_state_off) =
      st;
  return objc2_wrap_returned(box, OBJC2_FAMILY_ALLOC);
}

/* 1 = running (or already running), 0 = failed / invalidated. */
MOONBIT_FFI_EXPORT
int32_t objc2_fsevents_watcher_start(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  if (box == NULL || box->stream == NULL) {
    return 0;
  }
  if (box->started) {
    return 1;
  }
  FSEventStreamRef s = box->stream;
  FSEventStreamRetain(s);
  Boolean ok;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    ok = FSEventStreamStart(s);
  }
  /* Re-check after restoring GIL in case invalidate() ran concurrently. */
  if (box->stream != s) {
    if (ok) {
      OBJC2_GIL_RELEASE_SCOPE;
      FSEventStreamStop(s);
    }
    FSEventStreamRelease(s);
    return 0;
  }
  FSEventStreamRelease(s);
  if (ok) {
    box->started = 1;
  }
  return ok ? 1 : 0;
}

MOONBIT_FFI_EXPORT
void objc2_fsevents_watcher_stop(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  if (box == NULL || box->stream == NULL || !box->started) {
    return;
  }
  box->started = 0;
  FSEventStreamRef s = box->stream;
  FSEventStreamRetain(s);
  {
    OBJC2_GIL_RELEASE_SCOPE;
    FSEventStreamStop(s);
  }
  FSEventStreamRelease(s);
}

MOONBIT_FFI_EXPORT
void objc2_fsevents_watcher_invalidate(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  if (box == NULL || box->stream == NULL) {
    return;
  }
  FSEventStreamRef s = box->stream;
  int was_started = box->started;
  box->stream = NULL;
  box->started = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (was_started) {
      FSEventStreamStop(s);
    }
    FSEventStreamInvalidate(s);
    /* Releases the context info (the MoonBit handler Block). */
    FSEventStreamRelease(s);
  }
}

MOONBIT_FFI_EXPORT
void objc2_fsevents_watcher_flush_sync(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  if (box == NULL || box->stream == NULL || !box->started) {
    return;
  }
  FSEventStreamRef s = box->stream;
  FSEventStreamRetain(s);
  {
    OBJC2_GIL_RELEASE_SCOPE;
    FSEventStreamFlushSync(s);
  }
  FSEventStreamRelease(s);
}

MOONBIT_FFI_EXPORT
uint64_t objc2_fsevents_watcher_flush_async(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  if (box == NULL || box->stream == NULL || !box->started) {
    return 0;
  }
  return (uint64_t)FSEventStreamFlushAsync(box->stream);
}

MOONBIT_FFI_EXPORT
uint64_t objc2_fsevents_watcher_latest_event_id(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  if (box == NULL || box->stream == NULL) {
    return 0;
  }
  return (uint64_t)FSEventStreamGetLatestEventId(box->stream);
}

MOONBIT_FFI_EXPORT
int32_t objc2_fsevents_watcher_is_valid(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  return (box != NULL && box->stream != NULL) ? 1 : 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_fsevents_watcher_is_started(void *w) {
  objc2_fsevents_state_t *box = objc2_fsevents_box_state(w);
  return (box != NULL && box->stream != NULL && box->started) ? 1 : 0;
}

/* Batch accessors (called from MoonBit inside the handler, lock held). */
static NSArray *objc2_fsevents_batch_item(void *batch, int32_t i) {
  NSArray *arr = (NSArray *)objc2_unwrap(batch);
  if (arr == nil || i < 0 || (NSUInteger)i >= arr.count) {
    return nil;
  }
  id item = arr[(NSUInteger)i];
  return [item isKindOfClass:[NSArray class]] && [item count] == 3 ? item : nil;
}

MOONBIT_FFI_EXPORT
int32_t objc2_fsevents_batch_count(void *batch) {
  NSArray *arr = (NSArray *)objc2_unwrap(batch);
  return arr != nil ? (int32_t)arr.count : 0;
}

MOONBIT_FFI_EXPORT
moonbit_string_t objc2_fsevents_batch_path(void *batch, int32_t i) {
  NSArray *item = objc2_fsevents_batch_item(batch, i);
  NSString *p = item != nil ? item[0] : nil;
  NSUInteger len = p != nil ? p.length : 0;
  if (len > (NSUInteger)INT32_MAX) {
    len = (NSUInteger)INT32_MAX;
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)len);
  if (len > 0 && out != NULL) {
    [p getCharacters:(unichar *)out range:NSMakeRange(0, len)];
  }
  return out;
}

MOONBIT_FFI_EXPORT
uint32_t objc2_fsevents_batch_flags(void *batch, int32_t i) {
  NSArray *item = objc2_fsevents_batch_item(batch, i);
  return item != nil ? (uint32_t)[item[1] unsignedIntValue] : 0;
}

MOONBIT_FFI_EXPORT
uint64_t objc2_fsevents_batch_id(void *batch, int32_t i) {
  NSArray *item = objc2_fsevents_batch_item(batch, i);
  return item != nil ? (uint64_t)[item[2] unsignedLongLongValue] : 0;
}

#else /* !TARGET_OS_OSX: FSEvents is macOS-only. The watcher never starts
       * (FSEventWatcher::new returns None); the symbols exist so packages
       * that import CoreServices still link on iOS / tvOS / watchOS. */

void *objc2_fsevents_paths_new(void) { return NULL; }
void objc2_fsevents_paths_add(void *paths, moonbit_string_t path) {
  (void)paths;
  (void)path;
}
void *objc2_fsevents_watcher_create(void *paths, uint64_t since, double latency,
                                    uint32_t flags, void *queue, void *block) {
  (void)paths; (void)since; (void)latency; (void)flags; (void)queue; (void)block;
  return NULL;
}
int32_t objc2_fsevents_watcher_start(void *w) { (void)w; return 0; }
void objc2_fsevents_watcher_stop(void *w) { (void)w; }
void objc2_fsevents_watcher_invalidate(void *w) { (void)w; }
void objc2_fsevents_watcher_flush_sync(void *w) { (void)w; }
uint64_t objc2_fsevents_watcher_flush_async(void *w) { (void)w; return 0; }
uint64_t objc2_fsevents_watcher_latest_event_id(void *w) { (void)w; return 0; }
int32_t objc2_fsevents_watcher_is_valid(void *w) { (void)w; return 0; }
int32_t objc2_fsevents_watcher_is_started(void *w) { (void)w; return 0; }
int32_t objc2_fsevents_batch_count(void *batch) { (void)batch; return 0; }
moonbit_string_t objc2_fsevents_batch_path(void *batch, int32_t i) {
  (void)batch;
  (void)i;
  return moonbit_make_string(0, 0);
}
uint32_t objc2_fsevents_batch_flags(void *batch, int32_t i) { (void)batch; (void)i; return 0; }
uint64_t objc2_fsevents_batch_id(void *batch, int32_t i) { (void)batch; (void)i; return 0; }

#endif
