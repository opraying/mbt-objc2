#include <TargetConditionals.h>
#include <moonbit.h>
#import <Foundation/Foundation.h>
#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_IOS || TARGET_OS_TV || TARGET_OS_VISION
#import <objc/message.h>
#include <stdint.h>

static void append_trait_if_set(NSMutableArray *traits, uint32_t mask,
                                uint32_t bit, NSString *class_name) {
  if ((mask & bit) != 0u) {
    Class cls = NSClassFromString(class_name);
    if (cls != Nil) {
      [traits addObject:(id)cls];
    }
  }
}

MOONBIT_FFI_EXPORT
void *objc2_uikit_register_trait_changes(void *target_obj, uint32_t trait_mask,
                                         void *block_obj) {
  id target = (id)objc2_unwrap(target_obj);
  id blk = (id)objc2_unwrap(block_obj);
  if (target == nil || blk == nil || trait_mask == 0u) {
    return NULL;
  }
  SEL reg_sel = sel_registerName("registerForTraitChanges:withHandler:");
  if (![target respondsToSelector:reg_sel]) {
    return NULL;
  }
  id reg = nil;
  OBJC2_TRY
  NSMutableArray *traits = [NSMutableArray arrayWithCapacity:7];
  append_trait_if_set(traits, trait_mask, 1u << 0, @"UITraitUserInterfaceStyle");
  append_trait_if_set(traits, trait_mask, 1u << 1, @"UITraitHorizontalSizeClass");
  append_trait_if_set(traits, trait_mask, 1u << 2, @"UITraitVerticalSizeClass");
  append_trait_if_set(traits, trait_mask, 1u << 3, @"UITraitPreferredContentSizeCategory");
  append_trait_if_set(traits, trait_mask, 1u << 4, @"UITraitLayoutDirection");
  append_trait_if_set(traits, trait_mask, 1u << 5, @"UITraitAccessibilityContrast");
  append_trait_if_set(traits, trait_mask, 1u << 6, @"UITraitDisplayScale");
  if ([traits count] == 0) {
    return NULL;
  }
  reg = ((id (*)(id, SEL, id, id))objc_msgSend)(target, reg_sel, traits, blk);
  OBJC2_END_CATCH_RET(NULL)
  return objc2_wrap_returned((void *)reg, OBJC2_FAMILY_OTHER);
}

MOONBIT_FFI_EXPORT
void *objc2_uikit_register_user_interface_style_change(void *view_obj,
                                                       void *block_obj) {
  return objc2_uikit_register_trait_changes(view_obj, 1u, block_obj);
}

MOONBIT_FFI_EXPORT
void objc2_uikit_unregister_trait_changes(void *view_obj, void *reg_obj) {
  id view = (id)objc2_unwrap(view_obj);
  id reg = (id)objc2_unwrap(reg_obj);
  if (view == nil || reg == nil) {
    return;
  }
  SEL unreg_sel = sel_registerName("unregisterForTraitChanges:");
  if (![view respondsToSelector:unreg_sel]) {
    return;
  }
  OBJC2_TRY
  ((void (*)(id, SEL, id))objc_msgSend)(view, unreg_sel, reg);
  OBJC2_END_CATCH_VOID
}
#else
#include <stdint.h>

MOONBIT_FFI_EXPORT
void *objc2_uikit_register_trait_changes(void *target_obj, uint32_t trait_mask,
                                         void *block_obj) {
  (void)target_obj;
  (void)trait_mask;
  (void)block_obj;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_uikit_register_user_interface_style_change(void *view_obj,
                                                       void *block_obj) {
  (void)view_obj;
  (void)block_obj;
  return NULL;
}

MOONBIT_FFI_EXPORT
void objc2_uikit_unregister_trait_changes(void *view_obj, void *reg_obj) {
  (void)view_obj;
  (void)reg_obj;
}
#endif
