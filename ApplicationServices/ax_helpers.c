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
moonbit_string_t objc2_ax_focused_selected_text(double timeout_sec,
                                                int32_t *out_ok) {
  CFStringRef sel_str = NULL;
  float timeout = (timeout_sec > 0.0) ? (float)timeout_sec : 0.1f;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (AXIsProcessTrusted()) {
      AXUIElementRef sys = AXUIElementCreateSystemWide();
      if (sys != NULL) {
        CFTypeRef focused_ref = NULL;
        AXError err = AXUIElementCopyAttributeValue(
            sys, kAXFocusedUIElementAttribute, &focused_ref);
        CFRelease(sys);
        if (err == kAXErrorSuccess && focused_ref != NULL) {
          AXUIElementRef focused = (AXUIElementRef)focused_ref;
          AXUIElementSetMessagingTimeout(focused, timeout);
          CFTypeRef sel_ref = NULL;
          if (AXUIElementCopyAttributeValue(focused, kAXSelectedTextAttribute,
                                            &sel_ref) == kAXErrorSuccess &&
              sel_ref != NULL) {
            if (CFGetTypeID(sel_ref) == CFStringGetTypeID()) {
              sel_str = (CFStringRef)sel_ref;
            } else {
              CFRelease(sel_ref);
            }
          }
          CFRelease(focused);
        }
      }
    }
  }
  if (sel_str == NULL) {
    if (out_ok != NULL) {
      *out_ok = 0;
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
int32_t objc2_ax_focused_element_is_editable(double timeout_sec) {
  int32_t editable = 0;
  float timeout = (timeout_sec > 0.0) ? (float)timeout_sec : 0.1f;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    if (AXIsProcessTrusted()) {
      AXUIElementRef sys = AXUIElementCreateSystemWide();
      if (sys != NULL) {
        CFTypeRef focused_ref = NULL;
        AXError err = AXUIElementCopyAttributeValue(
            sys, kAXFocusedUIElementAttribute, &focused_ref);
        CFRelease(sys);
        if (err == kAXErrorSuccess && focused_ref != NULL) {
          AXUIElementRef focused = (AXUIElementRef)focused_ref;
          AXUIElementSetMessagingTimeout(focused, timeout);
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
                                              &subrole_ref) ==
                    kAXErrorSuccess &&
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
  }
  return editable;
}
#else
MOONBIT_FFI_EXPORT
int32_t objc2_ax_is_process_trusted(int32_t prompt) {
  (void)prompt;
  return 0;
}

MOONBIT_FFI_EXPORT
moonbit_string_t objc2_ax_focused_selected_text(double timeout_sec,
                                                int32_t *out_ok) {
  (void)timeout_sec;
  if (out_ok != NULL) {
    *out_ok = 0;
  }
  return moonbit_make_string_raw(0);
}

MOONBIT_FFI_EXPORT
int32_t objc2_ax_focused_element_is_editable(double timeout_sec) {
  (void)timeout_sec;
  return 0;
}
#endif
