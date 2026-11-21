/*
 * Stress / soak probes (`Objc2Runtime/stress_support.mbt`): process RSS and
 * a GCD fan-out that invokes one MoonBit Block from many worker threads.
 * Test support only; nothing in the runtime proper calls these. Kept out of
 * runtime.m so the probes stay separate from the object / Block / GIL core.
 */
#include "runtime.h"
#include <Block.h>
#include <dispatch/dispatch.h>
#include <mach/mach.h>
#include <moonbit.h>
#include <stdlib.h>

uint64_t objc2_rss_bytes(void) {
  struct mach_task_basic_info info;
  mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
  if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, (task_info_t)&info,
                &count) != KERN_SUCCESS) {
    return 0;
  }
  return (uint64_t)info.resident_size;
}

typedef struct {
  dispatch_group_t group;
  void *block_copy;
} objc2_stress_group_t;

void *objc2_stress_dispatch_start(void *block_box, int32_t threads,
                                  int32_t iters_per_thread) {
  id block = objc2_unwrap(block_box);
  if (block == nil || threads <= 0 || iters_per_thread <= 0) {
    return NULL;
  }
  objc2_stress_group_t *sg =
      (objc2_stress_group_t *)calloc(1, sizeof(objc2_stress_group_t));
  if (sg == NULL) {
    return NULL;
  }
  sg->group = dispatch_group_create();
  sg->block_copy = _Block_copy((__bridge void *)block);
  dispatch_queue_t q =
      dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
  void *blk = sg->block_copy;
  for (int32_t t = 0; t < threads; t++) {
    dispatch_group_async(sg->group, q, ^{
      void (^fn)(void) = (__bridge void (^)(void))blk;
      for (int32_t i = 0; i < iters_per_thread; i++) {
        fn();
      }
    });
  }
  return (void *)sg;
}

void objc2_stress_dispatch_wait(void *handle) {
  objc2_stress_group_t *sg = (objc2_stress_group_t *)handle;
  if (sg == NULL) {
    return;
  }
  {
    OBJC2_GIL_RELEASE_SCOPE;
    dispatch_group_wait(sg->group, DISPATCH_TIME_FOREVER);
  }
  if (sg->block_copy != NULL) {
    _Block_release(sg->block_copy);
  }
  dispatch_release(sg->group);
  free(sg);
}
