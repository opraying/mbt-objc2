#include <TargetConditionals.h>
#include <moonbit.h>
#import <Foundation/Foundation.h>
#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

#if TARGET_OS_IOS || TARGET_OS_TV || TARGET_OS_VISION
#import <objc/message.h>

MOONBIT_FFI_EXPORT
void *objc2_uikit_register_user_interface_style_change(void *view_obj,
                                                       void *block_obj) {
  id view = (id)objc2_unwrap(view_obj);
  id blk = (id)objc2_unwrap(block_obj);
  if (view == nil || blk == nil) {
    return NULL;
  }
  Class trait_cls = NSClassFromString(@"UITraitUserInterfaceStyle");
  SEL reg_sel = sel_registerName("registerForTraitChanges:withHandler:");
  if (trait_cls == Nil || ![view respondsToSelector:reg_sel]) {
    return NULL;
  }
  id reg = nil;
  OBJC2_TRY
  NSArray *traits = [NSArray arrayWithObject:(id)trait_cls];
  reg = ((id (*)(id, SEL, id, id))objc_msgSend)(view, reg_sel, traits, blk);
  OBJC2_END_CATCH_RET(NULL)
  return objc2_wrap_returned((void *)reg, OBJC2_FAMILY_OTHER);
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
