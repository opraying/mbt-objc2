#include <stdint.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

static _Thread_local int32_t g_objc2_ca_without_actions_depth = 0;

MOONBIT_FFI_EXPORT int32_t objc2_ca_get_without_actions_depth(void) {
  return g_objc2_ca_without_actions_depth;
}

MOONBIT_FFI_EXPORT void objc2_ca_set_without_actions_depth(int32_t depth) {
  g_objc2_ca_without_actions_depth = depth;
}
