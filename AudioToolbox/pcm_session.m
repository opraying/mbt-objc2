/* iOS / tvOS / visionOS AVAudioSession lifecycle helper for AudioToolbox
 * PcmOutputStream (non-ARC).
 *
 * Provides explicit AVAudioSession category/mode/activation control and
 * registers zero-GIL NSNotificationCenter observers for
 * AVAudioSessionInterruptionNotification and
 * AVAudioSessionMediaServicesWereResetNotification so RemoteIO output streams
 * suspend cleanly on interruption and automatically recover on resumption or
 * mediaserverd reset.
 */

#include <TargetConditionals.h>
#include <stdint.h>
#include <stdlib.h>

#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

typedef void (*objc2_pcm_retain_fn)(void *);
typedef void (*objc2_pcm_release_fn)(void *);
typedef void (*objc2_pcm_interruption_fn)(void *, int32_t, int32_t);
typedef void (*objc2_pcm_media_reset_fn)(void *);

#if TARGET_OS_IPHONE && !TARGET_OS_MACCATALYST && !TARGET_OS_WATCH && \
    __has_include(<AVFAudio/AVAudioSession.h>)
#define OBJC2_HAS_AV_AUDIO_SESSION 1
#import <AVFAudio/AVAudioSession.h>
#import <Foundation/Foundation.h>
#include <dispatch/dispatch.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <stdio.h>
#else
#define OBJC2_HAS_AV_AUDIO_SESSION 0
#endif

#if OBJC2_HAS_AV_AUDIO_SESSION

typedef struct {
  void *inner;
  objc2_pcm_release_fn release_fn;
  objc2_pcm_interruption_fn on_interruption;
  objc2_pcm_media_reset_fn on_media_reset;
} objc2_pcm_session_state_t;

static Class objc2_pcm_obs_cls = Nil;
static ptrdiff_t objc2_pcm_obs_state_off = 0;

static inline objc2_pcm_session_state_t **objc2_pcm_obs_state_slot(id self) {
  return (objc2_pcm_session_state_t **)((char *)(void *)self +
                                          objc2_pcm_obs_state_off);
}

static void objc2_pcm_obs_dealloc(id self, SEL _cmd) {
  (void)_cmd;
  objc2_pcm_session_state_t **slot = objc2_pcm_obs_state_slot(self);
  objc2_pcm_session_state_t *st = *slot;
  *slot = NULL;
  if (st != NULL) {
    if (st->release_fn != NULL && st->inner != NULL) {
      st->release_fn(st->inner);
    }
    free(st);
  }
  struct objc_super sup = {self, [NSObject class]};
  ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(
      &sup, sel_registerName("dealloc"));
}

static void objc2_pcm_obs_handle_interruption(id self, SEL _cmd,
                                              NSNotification *note) {
  (void)_cmd;
  objc2_pcm_session_state_t *st = *objc2_pcm_obs_state_slot(self);
  if (st == NULL || st->on_interruption == NULL || st->inner == NULL) {
    return;
  }
  NSDictionary *info = [note userInfo];
  if (info == nil) {
    return;
  }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
  NSNumber *type_num = [info objectForKey:AVAudioSessionInterruptionTypeKey];
  if (type_num == nil) {
    return;
  }
  NSUInteger kind = [type_num unsignedIntegerValue];
  if (kind == AVAudioSessionInterruptionTypeBegan) {
    st->on_interruption(st->inner, 1, 0);
  } else if (kind == AVAudioSessionInterruptionTypeEnded) {
    NSNumber *opt_num = [info objectForKey:AVAudioSessionInterruptionOptionKey];
    NSUInteger opts = opt_num != nil ? [opt_num unsignedIntegerValue] : 0u;
    int32_t should_resume =
        (opts & AVAudioSessionInterruptionOptionShouldResume) != 0u ? 1 : 0;
    st->on_interruption(st->inner, 0, should_resume);
  }
#pragma clang diagnostic pop
}

static void objc2_pcm_obs_handle_media_reset(id self, SEL _cmd,
                                             NSNotification *note) {
  (void)_cmd;
  (void)note;
  objc2_pcm_session_state_t *st = *objc2_pcm_obs_state_slot(self);
  if (st != NULL && st->on_media_reset != NULL && st->inner != NULL) {
    st->on_media_reset(st->inner);
  }
}

static Class objc2_pcm_ensure_obs_class(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    char name[96];
    snprintf(name, sizeof(name), "Objc2PcmSessionObserver_%llx",
             (unsigned long long)objc2_image_id());
    Class cls = objc_getClass(name);
    if (cls == Nil) {
      cls = objc_allocateClassPair([NSObject class], name, 0);
      if (cls != Nil) {
        class_addIvar(cls, "_state", sizeof(void *),
                      (uint8_t)__builtin_ctzl(sizeof(void *)), "^v");
        class_addMethod(cls, sel_registerName("dealloc"),
                        (IMP)objc2_pcm_obs_dealloc, "v@:");
        class_addMethod(cls, sel_registerName("handleInterruption:"),
                        (IMP)objc2_pcm_obs_handle_interruption, "v@:@");
        class_addMethod(cls, sel_registerName("handleMediaReset:"),
                        (IMP)objc2_pcm_obs_handle_media_reset, "v@:@");
        objc_registerClassPair(cls);
      }
    }
    if (cls != Nil) {
      Ivar iv = class_getInstanceVariable(cls, "_state");
      if (iv != NULL) {
        objc2_pcm_obs_state_off = ivar_getOffset(iv);
        objc2_pcm_obs_cls = cls;
      }
    }
  });
  return objc2_pcm_obs_cls;
}

static AVAudioSessionCategory objc2_pcm_session_category(int32_t code) {
  switch (code) {
    case 0:
      return AVAudioSessionCategoryAmbient;
    case 1:
      return AVAudioSessionCategorySoloAmbient;
    case 2:
      return AVAudioSessionCategoryPlayback;
    case 3:
      return AVAudioSessionCategoryRecord;
    case 4:
      return AVAudioSessionCategoryPlayAndRecord;
    case 5:
      return AVAudioSessionCategoryMultiRoute;
    default:
      return nil;
  }
}

static AVAudioSessionMode objc2_pcm_session_mode(int32_t code) {
  switch (code) {
    case 0:
      return AVAudioSessionModeDefault;
    case 1:
      return AVAudioSessionModeVoiceChat;
    case 2:
      return AVAudioSessionModeVideoChat;
    case 3:
      return AVAudioSessionModeGameChat;
    case 4:
      return AVAudioSessionModeMeasurement;
    case 5:
      return AVAudioSessionModeMoviePlayback;
    case 6:
      return AVAudioSessionModeVideoRecording;
    case 7:
      return AVAudioSessionModeSpokenAudio;
    default:
      return nil;
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_audio_session_configure(int32_t category_code,
                                          int32_t mode_code,
                                          int32_t options_mask,
                                          int32_t activate) {
  AVAudioSessionCategory cat = objc2_pcm_session_category(category_code);
  AVAudioSessionMode mode = objc2_pcm_session_mode(mode_code);
  if (cat == nil || mode == nil) {
    return -50; /* paramErr */
  }
  AVAudioSessionCategoryOptions opts = 0;
  if ((options_mask & 1) != 0) {
    opts |= AVAudioSessionCategoryOptionMixWithOthers;
  }
  if ((options_mask & 2) != 0) {
    opts |= AVAudioSessionCategoryOptionAllowBluetoothHFP |
            AVAudioSessionCategoryOptionAllowBluetoothA2DP;
  }
#if TARGET_OS_IOS || TARGET_OS_VISION
  if ((options_mask & 4) != 0) {
    opts |= AVAudioSessionCategoryOptionDefaultToSpeaker;
  }
#endif
  if ((options_mask & 8) != 0) {
    opts |= AVAudioSessionCategoryOptionDuckOthers;
  }

  int32_t status = 0;
  OBJC2_GIL_RELEASE_SCOPE;
  @autoreleasepool {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    if (![session setCategory:cat mode:mode options:opts error:&err]) {
      status = err != nil ? (int32_t)[err code] : -50;
    } else if (activate != 0) {
      if (![session setActive:YES error:&err]) {
        status = err != nil ? (int32_t)[err code] : -50;
      }
    }
  }
  return status;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_audio_session_deactivate(int32_t notify_others) {
  int32_t status = 0;
  OBJC2_GIL_RELEASE_SCOPE;
  @autoreleasepool {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    AVAudioSessionSetActiveOptions opts =
        notify_others != 0
            ? AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation
            : 0;
    NSError *err = nil;
    if (![session setActive:NO withOptions:opts error:&err]) {
      status = err != nil ? (int32_t)[err code] : -50;
    }
  }
  return status;
}

int32_t objc2_pcm_audio_session_ensure_active(void) {
  int32_t status = 0;
  @autoreleasepool {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    if (![session setActive:YES error:&err]) {
      status = err != nil ? (int32_t)[err code] : -50;
    }
  }
  return status;
}

void *objc2_pcm_session_attach_observers(
    void *inner, objc2_pcm_retain_fn retain_fn,
    objc2_pcm_release_fn release_fn,
    objc2_pcm_interruption_fn on_interruption,
    objc2_pcm_media_reset_fn on_media_reset) {
  if (inner == NULL) {
    return NULL;
  }
  Class cls = objc2_pcm_ensure_obs_class();
  if (cls == Nil) {
    return NULL;
  }
  objc2_pcm_session_state_t *st =
      (objc2_pcm_session_state_t *)calloc(1, sizeof(*st));
  if (st == NULL) {
    return NULL;
  }
  st->inner = inner;
  st->release_fn = release_fn;
  st->on_interruption = on_interruption;
  st->on_media_reset = on_media_reset;
  id obs = nil;
  @autoreleasepool {
    obs = [[cls alloc] init];
    if (obs != nil) {
      if (retain_fn != NULL) {
        retain_fn(inner);
      }
      *objc2_pcm_obs_state_slot(obs) = st;
      NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
      AVAudioSession *session = [AVAudioSession sharedInstance];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
      [center addObserver:obs
                 selector:sel_registerName("handleInterruption:")
                     name:AVAudioSessionInterruptionNotification
                   object:session];
#pragma clang diagnostic pop
      [center addObserver:obs
                 selector:sel_registerName("handleMediaReset:")
                     name:AVAudioSessionMediaServicesWereResetNotification
                   object:session];
    } else {
      free(st);
    }
  }
  return (void *)obs;
}

void objc2_pcm_session_detach_observers(void *observer_box) {
  if (observer_box == NULL) {
    return;
  }
  @autoreleasepool {
    id obs = (id)observer_box;
    [[NSNotificationCenter defaultCenter] removeObserver:obs];
    [obs release];
  }
}

#else

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_audio_session_configure(int32_t category_code,
                                          int32_t mode_code,
                                          int32_t options_mask,
                                          int32_t activate) {
  (void)options_mask;
  (void)activate;
  if (category_code < 0 || category_code > 5 || mode_code < 0 ||
      mode_code > 7) {
    return -50; /* paramErr */
  }
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_pcm_audio_session_deactivate(int32_t notify_others) {
  (void)notify_others;
  return 0;
}

int32_t objc2_pcm_audio_session_ensure_active(void) { return 0; }

void *objc2_pcm_session_attach_observers(
    void *inner, objc2_pcm_retain_fn retain_fn,
    objc2_pcm_release_fn release_fn,
    objc2_pcm_interruption_fn on_interruption,
    objc2_pcm_media_reset_fn on_media_reset) {
  (void)inner;
  (void)retain_fn;
  (void)release_fn;
  (void)on_interruption;
  (void)on_media_reset;
  return NULL;
}

void objc2_pcm_session_detach_observers(void *observer_box) {
  (void)observer_box;
}

#endif
