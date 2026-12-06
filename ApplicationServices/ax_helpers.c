#include <TargetConditionals.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdbool.h>
#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_OSX
#include <ApplicationServices/ApplicationServices.h>
#include <CoreFoundation/CoreFoundation.h>
#include <stdatomic.h>
#include <unistd.h>

static _Atomic int32_t g_objc2_ax_manual_pid = 0;

/* Caller must have released the MoonBit GIL before calling. Returns a retained
 * AXUIElementRef for the focused element, using a per-application timeout when
 * `pid > 0` so a hung frontmost app cannot block the caller for 6s and the
 * process-global system-wide timeout is never mutated. */
static AXUIElementRef objc2_ax_copy_focused_element(int32_t pid, float timeout,
                                                    bool enable_manual_ax) {
  CFTypeRef focused_ref = NULL;
  if (pid > 0) {
    AXUIElementRef app = AXUIElementCreateApplication((pid_t)pid);
    if (app == NULL) {
      return NULL;
    }
    AXUIElementSetMessagingTimeout(app, timeout);
    if (enable_manual_ax &&
        atomic_load_explicit(&g_objc2_ax_manual_pid, memory_order_relaxed) !=
            pid) {
      if (AXUIElementSetAttributeValue(app, CFSTR("AXManualAccessibility"),
                                       kCFBooleanTrue) == kAXErrorSuccess) {
        atomic_store_explicit(&g_objc2_ax_manual_pid, pid,
                              memory_order_relaxed);
      }
    }
    AXError err = AXUIElementCopyAttributeValue(
        app, kAXFocusedUIElementAttribute, &focused_ref);
    CFRelease(app);
    if (err != kAXErrorSuccess || focused_ref == NULL) {
      if (focused_ref != NULL) {
        CFRelease(focused_ref);
      }
      return NULL;
    }
  } else {
    AXUIElementRef sys = AXUIElementCreateSystemWide();
    if (sys == NULL) {
      return NULL;
    }
    AXError err = AXUIElementCopyAttributeValue(
        sys, kAXFocusedUIElementAttribute, &focused_ref);
    CFRelease(sys);
    if (err != kAXErrorSuccess || focused_ref == NULL) {
      if (focused_ref != NULL) {
        CFRelease(focused_ref);
      }
      return NULL;
    }
  }
  if (CFGetTypeID(focused_ref) != AXUIElementGetTypeID()) {
    CFRelease(focused_ref);
    return NULL;
  }
  AXUIElementRef focused = (AXUIElementRef)focused_ref;
  AXUIElementSetMessagingTimeout(focused, timeout);
  return focused;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ax_is_process_trusted(int32_t prompt) {
  Boolean trusted = false;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (prompt) {
      const void *keys[1] = {kAXTrustedCheckOptionPrompt};
      const void *vals[1] = {kCFBooleanTrue};
      CFDictionaryRef opts = CFDictionaryCreate(
          kCFAllocatorDefault, keys, vals, 1, &kCFTypeDictionaryKeyCallBacks,
          &kCFTypeDictionaryValueCallBacks);
      if (opts != NULL) {
        trusted = AXIsProcessTrustedWithOptions(opts);
        CFRelease(opts);
      } else {
        trusted = AXIsProcessTrusted();
      }
    } else {
      trusted = AXIsProcessTrusted();
    }
  }
  return trusted ? 1 : 0;
}

MOONBIT_FFI_EXPORT
moonbit_string_t objc2_ax_focused_selected_text(int32_t pid, double timeout_sec,
                                                int32_t detect_empty_caret,
                                                int32_t *out_ok) {
  CFStringRef sel_str = NULL;
  int32_t empty_caret_ok = 0;
  float timeout = (timeout_sec > 0.0) ? (float)timeout_sec : 0.1f;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (AXIsProcessTrusted()) {
      AXUIElementRef focused =
          objc2_ax_copy_focused_element(pid, timeout, false);
      if (focused != NULL) {
        CFTypeRef sel_ref = NULL;
        if (AXUIElementCopyAttributeValue(focused, kAXSelectedTextAttribute,
                                          &sel_ref) == kAXErrorSuccess &&
            sel_ref != NULL) {
          if (CFGetTypeID(sel_ref) == CFStringGetTypeID()) {
            CFStringRef s = (CFStringRef)sel_ref;
            if (CFStringGetLength(s) > 0 || !detect_empty_caret) {
              sel_str = s;
            } else {
              /* Focused text element with empty selection: verify it has text
               * and a 0-length caret range so callers know AX succeeded. */
              CFRelease(sel_ref);
              CFTypeRef count_ref = NULL;
              int64_t count = 0;
              if (AXUIElementCopyAttributeValue(
                      focused, kAXNumberOfCharactersAttribute, &count_ref) ==
                      kAXErrorSuccess &&
                  count_ref != NULL &&
                  CFGetTypeID(count_ref) == CFNumberGetTypeID()) {
                CFNumberGetValue((CFNumberRef)count_ref, kCFNumberSInt64Type,
                                 &count);
              }
              if (count_ref != NULL) {
                CFRelease(count_ref);
              }
              if (count > 0) {
                CFTypeRef range_ref = NULL;
                if (AXUIElementCopyAttributeValue(
                        focused, kAXSelectedTextRangeAttribute, &range_ref) ==
                        kAXErrorSuccess &&
                    range_ref != NULL) {
                  CFRange r = CFRangeMake(0, 0);
                  if (CFGetTypeID(range_ref) == AXValueGetTypeID() &&
                      AXValueGetValue((AXValueRef)range_ref,
                                      kAXValueTypeCFRange, &r) &&
                      r.length == 0) {
                    empty_caret_ok = 1;
                  }
                  CFRelease(range_ref);
                }
              }
            }
          } else {
            CFRelease(sel_ref);
          }
        }
        CFRelease(focused);
      }
    }
  }
  if (sel_str == NULL) {
    if (out_ok != NULL) {
      *out_ok = empty_caret_ok;
    }
    return moonbit_make_string_raw(0);
  }
  CFIndex len = CFStringGetLength(sel_str);
  if (len < 0 || len > INT32_MAX) {
    CFRelease(sel_str);
    if (out_ok != NULL) {
      *out_ok = 0;
    }
    return moonbit_make_string_raw(0);
  }
  moonbit_string_t out = moonbit_make_string_raw((int32_t)len);
  if (len > 0) {
    CFStringGetCharacters(sel_str, CFRangeMake(0, len), (UniChar *)out);
  }
  CFRelease(sel_str);
  if (out_ok != NULL) {
    *out_ok = 1;
  }
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ax_focused_element_is_editable(int32_t pid, double timeout_sec) {
  int32_t editable = 0;
  float timeout = (timeout_sec > 0.0) ? (float)timeout_sec : 0.1f;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (AXIsProcessTrusted()) {
      AXUIElementRef focused =
          objc2_ax_copy_focused_element(pid, timeout, false);
      if (focused != NULL) {
        CFTypeRef role_ref = NULL;
        if (AXUIElementCopyAttributeValue(focused, kAXRoleAttribute,
                                          &role_ref) == kAXErrorSuccess &&
            role_ref != NULL) {
          if (CFGetTypeID(role_ref) == CFStringGetTypeID()) {
            CFStringRef role = (CFStringRef)role_ref;
            if (CFStringCompare(role, kAXTextFieldRole, 0) ==
                    kCFCompareEqualTo ||
                CFStringCompare(role, kAXTextAreaRole, 0) ==
                    kCFCompareEqualTo ||
                CFStringCompare(role, kAXComboBoxRole, 0) ==
                    kCFCompareEqualTo ||
                CFStringCompare(role, CFSTR("AXSearchField"), 0) ==
                    kCFCompareEqualTo) {
              editable = 1;
            }
          }
          CFRelease(role_ref);
        }
        if (!editable) {
          CFTypeRef subrole_ref = NULL;
          if (AXUIElementCopyAttributeValue(focused, kAXSubroleAttribute,
                                            &subrole_ref) == kAXErrorSuccess &&
              subrole_ref != NULL) {
            if (CFGetTypeID(subrole_ref) == CFStringGetTypeID()) {
              CFStringRef subrole = (CFStringRef)subrole_ref;
              if (CFStringCompare(subrole, CFSTR("AXSecureTextField"), 0) ==
                      kCFCompareEqualTo ||
                  CFStringCompare(subrole, CFSTR("AXSearchField"), 0) ==
                      kCFCompareEqualTo) {
                editable = 1;
              }
            }
            CFRelease(subrole_ref);
          }
        }
        if (!editable) {
          Boolean settable = false;
          if (AXUIElementIsAttributeSettable(
                  focused, kAXSelectedTextRangeAttribute, &settable) ==
                  kAXErrorSuccess &&
              settable) {
            editable = 1;
          }
        }
        CFRelease(focused);
      }
    }
  }
  return editable;
}

static int32_t objc2_ax_put_rect(double *out, int32_t n, CGRect r) {
  out[n * 4 + 0] = r.origin.x;
  out[n * 4 + 1] = r.origin.y;
  out[n * 4 + 2] = r.size.width;
  out[n * 4 + 3] = r.size.height;
  return n + 1;
}

static bool objc2_ax_copy_index_param(AXUIElementRef el, CFStringRef attr,
                                      CFIndex index, CFTypeRef *out) {
  CFNumberRef num =
      CFNumberCreate(kCFAllocatorDefault, kCFNumberCFIndexType, &index);
  if (num == NULL) {
    return false;
  }
  AXError err =
      AXUIElementCopyParameterizedAttributeValue(el, attr, num, out);
  CFRelease(num);
  return err == kAXErrorSuccess && *out != NULL;
}

static int32_t objc2_ax_line_rects(AXUIElementRef el, double *out,
                                   int32_t max_rects) {
  CFTypeRef range_ref = NULL;
  CFRange sel = CFRangeMake(0, 0);
  if (AXUIElementCopyAttributeValue(el, kAXSelectedTextRangeAttribute,
                                    &range_ref) != kAXErrorSuccess ||
      range_ref == NULL) {
    return 0;
  }
  bool ok = CFGetTypeID(range_ref) == AXValueGetTypeID() &&
            AXValueGetValue((AXValueRef)range_ref, kAXValueTypeCFRange, &sel) &&
            sel.length > 0;
  CFRelease(range_ref);
  if (!ok) {
    return 0;
  }
  CFIndex end = sel.location + sel.length;
  CFTypeRef first_ref = NULL;
  CFTypeRef last_ref = NULL;
  int32_t n = 0;
  if (objc2_ax_copy_index_param(el, kAXLineForIndexParameterizedAttribute,
                                sel.location, &first_ref) &&
      objc2_ax_copy_index_param(el, kAXLineForIndexParameterizedAttribute,
                                end - 1, &last_ref) &&
      CFGetTypeID(first_ref) == CFNumberGetTypeID() &&
      CFGetTypeID(last_ref) == CFNumberGetTypeID()) {
    CFIndex a = 0;
    CFIndex b = 0;
    CFNumberGetValue((CFNumberRef)first_ref, kCFNumberCFIndexType, &a);
    CFNumberGetValue((CFNumberRef)last_ref, kCFNumberCFIndexType, &b);
    if (b >= a && b - a < max_rects) {
      for (CFIndex line = a; line <= b && n < max_rects; line++) {
        CFTypeRef lr_ref = NULL;
        CFRange lr = CFRangeMake(0, 0);
        if (!objc2_ax_copy_index_param(
                el, kAXRangeForLineParameterizedAttribute, line, &lr_ref)) {
          if (lr_ref != NULL) {
            CFRelease(lr_ref);
          }
          continue;
        }
        bool got = CFGetTypeID(lr_ref) == AXValueGetTypeID() &&
                   AXValueGetValue((AXValueRef)lr_ref, kAXValueTypeCFRange,
                                   &lr);
        CFRelease(lr_ref);
        if (!got) {
          continue;
        }
        CFIndex s = lr.location > sel.location ? lr.location : sel.location;
        CFIndex e = lr.location + lr.length < end ? lr.location + lr.length
                                                  : end;
        if (e <= s) {
          continue;
        }
        CFRange sub = CFRangeMake(s, e - s);
        AXValueRef sub_val = AXValueCreate(kAXValueTypeCFRange, &sub);
        if (sub_val == NULL) {
          continue;
        }
        CFTypeRef bounds_ref = NULL;
        CGRect rc = CGRectZero;
        if (AXUIElementCopyParameterizedAttributeValue(
                el, kAXBoundsForRangeParameterizedAttribute, sub_val,
                &bounds_ref) == kAXErrorSuccess &&
            bounds_ref != NULL &&
            CFGetTypeID(bounds_ref) == AXValueGetTypeID() &&
            AXValueGetValue((AXValueRef)bounds_ref, kAXValueTypeCGRect, &rc) &&
            rc.size.width > 1.0) {
          n = objc2_ax_put_rect(out, n, rc);
        }
        if (bounds_ref != NULL) {
          CFRelease(bounds_ref);
        }
        CFRelease(sub_val);
      }
    }
  }
  if (first_ref != NULL) {
    CFRelease(first_ref);
  }
  if (last_ref != NULL) {
    CFRelease(last_ref);
  }
  return n;
}

static int32_t objc2_ax_marker_rect(AXUIElementRef el, double *out) {
  CFTypeRef marker_ref = NULL;
  int32_t n = 0;
  if (AXUIElementCopyAttributeValue(el, CFSTR("AXSelectedTextMarkerRange"),
                                    &marker_ref) == kAXErrorSuccess &&
      marker_ref != NULL) {
    CFTypeRef bounds_ref = NULL;
    CGRect rc = CGRectZero;
    if (AXUIElementCopyParameterizedAttributeValue(
            el, CFSTR("AXBoundsForTextMarkerRange"), marker_ref,
            &bounds_ref) == kAXErrorSuccess &&
        bounds_ref != NULL && CFGetTypeID(bounds_ref) == AXValueGetTypeID() &&
        AXValueGetValue((AXValueRef)bounds_ref, kAXValueTypeCGRect, &rc) &&
        rc.size.width > 1.0) {
      n = objc2_ax_put_rect(out, 0, rc);
    }
    if (bounds_ref != NULL) {
      CFRelease(bounds_ref);
    }
  }
  if (marker_ref != NULL) {
    CFRelease(marker_ref);
  }
  return n;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ax_focused_selection_line_rects(int32_t pid, double timeout_sec,
                                              double *out_quads,
                                              int32_t max_rects) {
  if (out_quads == NULL || max_rects <= 0 || max_rects > 4096 ||
      (int64_t)Moonbit_array_length(out_quads) < (int64_t)max_rects * 4) {
    return 0;
  }
  int32_t n = 0;
  float timeout = (timeout_sec > 0.0) ? (float)timeout_sec : 0.1f;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (AXIsProcessTrusted()) {
      pid_t self_pid = getpid();
      if (pid <= 0 || pid != (int32_t)self_pid) {
        AXUIElementRef el =
            objc2_ax_copy_focused_element(pid, timeout, pid > 0);
        if (el != NULL) {
          n = objc2_ax_line_rects(el, out_quads, max_rects);
          if (n == 0) {
            n = objc2_ax_marker_rect(el, out_quads);
          }
          CFRelease(el);
        }
      }
    }
  }
  return n;
}
#else
MOONBIT_FFI_EXPORT
int32_t objc2_ax_is_process_trusted(int32_t prompt) {
  (void)prompt;
  return 0;
}

MOONBIT_FFI_EXPORT
moonbit_string_t objc2_ax_focused_selected_text(int32_t pid, double timeout_sec,
                                                int32_t detect_empty_caret,
                                                int32_t *out_ok) {
  (void)pid;
  (void)timeout_sec;
  (void)detect_empty_caret;
  if (out_ok != NULL) {
    *out_ok = 0;
  }
  return moonbit_make_string_raw(0);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ax_focused_element_is_editable(int32_t pid, double timeout_sec) {
  (void)pid;
  (void)timeout_sec;
  return 0;
}

MOONBIT_FFI_EXPORT
int32_t objc2_ax_focused_selection_line_rects(int32_t pid, double timeout_sec,
                                              double *out_quads,
                                              int32_t max_rects) {
  (void)pid;
  (void)timeout_sec;
  (void)out_quads;
  (void)max_rects;
  return 0;
}
#endif
