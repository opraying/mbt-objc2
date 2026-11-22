#include <moonbit.h>
#import <Foundation/Foundation.h>
#import <objc/message.h>
#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

MOONBIT_FFI_EXPORT
int64_t objc2_av_status_of_value_for_key_error(void *obj, void *key) {
  id target = (id)objc2_unwrap(obj);
  id ns_key = (id)objc2_unwrap(key);
  if (target == nil) {
    objc2_stash_nserror_failed(NULL, 0);
    return 0;
  }
  static SEL sel = NULL;
  SEL s = __atomic_load_n(&sel, __ATOMIC_ACQUIRE);
  if (s == NULL) {
    s = sel_registerName("statusOfValueForKey:error:");
    __atomic_store_n(&sel, s, __ATOMIC_RELEASE);
  }
  NSError *err = nil;
  int64_t status = 0;
  OBJC2_TRY
  status = (int64_t)((NSInteger (*)(id, SEL, id,
                                    NSError *__autoreleasing *))objc_msgSend)(
      target, s, ns_key, &err);
  objc2_stash_nserror_failed((void *)err, err != nil ? 1 : 0);
  OBJC2_END_CATCH_ERR_RET(0)
  return status;
}
