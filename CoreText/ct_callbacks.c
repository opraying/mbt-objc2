#include <CoreText/CoreText.h>
#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdlib.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

typedef struct {
  double ascent;
  double descent;
  double width;
} objc2_ct_fixed_metrics_t;

static CGFloat objc2_ct_fixed_ascent(void *refCon) {
  objc2_ct_fixed_metrics_t *m = (objc2_ct_fixed_metrics_t *)refCon;
  return m != NULL ? (CGFloat)m->ascent : 0.0;
}

static CGFloat objc2_ct_fixed_descent(void *refCon) {
  objc2_ct_fixed_metrics_t *m = (objc2_ct_fixed_metrics_t *)refCon;
  return m != NULL ? (CGFloat)m->descent : 0.0;
}

static CGFloat objc2_ct_fixed_width(void *refCon) {
  objc2_ct_fixed_metrics_t *m = (objc2_ct_fixed_metrics_t *)refCon;
  return m != NULL ? (CGFloat)m->width : 0.0;
}

static void objc2_ct_fixed_dealloc(void *refCon) { free(refCon); }

MOONBIT_FFI_EXPORT
void *objc2_ct_run_delegate_new(double ascent, double descent, double width) {
  objc2_ct_fixed_metrics_t *m =
      (objc2_ct_fixed_metrics_t *)malloc(sizeof(objc2_ct_fixed_metrics_t));
  if (m == NULL) {
    return NULL;
  }
  m->ascent = ascent;
  m->descent = descent;
  m->width = width;
  CTRunDelegateCallbacks cbs = {
      kCTRunDelegateVersion1,
      objc2_ct_fixed_dealloc,
      objc2_ct_fixed_ascent,
      objc2_ct_fixed_descent,
      objc2_ct_fixed_width,
  };
  CTRunDelegateRef del = CTRunDelegateCreate(&cbs, m);
  if (del == NULL) {
    free(m);
    return NULL;
  }
  return (void *)del;
}

typedef struct {
  void *box;
  double (*get_ascent)(void *box);
  double (*get_descent)(void *box);
  double (*get_width)(void *box);
} objc2_ct_cb_info_t;

static CGFloat objc2_ct_cb_ascent(void *refCon) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_ct_cb_info_t *info = (objc2_ct_cb_info_t *)refCon;
  if (info == NULL || info->box == NULL || info->get_ascent == NULL) {
    return 0.0;
  }
  void *box = info->box;
  moonbit_incref(box);
  double v = info->get_ascent(box);
  moonbit_decref(box);
  return (CGFloat)v;
}

static CGFloat objc2_ct_cb_descent(void *refCon) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_ct_cb_info_t *info = (objc2_ct_cb_info_t *)refCon;
  if (info == NULL || info->box == NULL || info->get_descent == NULL) {
    return 0.0;
  }
  void *box = info->box;
  moonbit_incref(box);
  double v = info->get_descent(box);
  moonbit_decref(box);
  return (CGFloat)v;
}

static CGFloat objc2_ct_cb_width(void *refCon) {
  OBJC2_GIL_HOLD_SCOPE;
  objc2_ct_cb_info_t *info = (objc2_ct_cb_info_t *)refCon;
  if (info == NULL || info->box == NULL || info->get_width == NULL) {
    return 0.0;
  }
  void *box = info->box;
  moonbit_incref(box);
  double v = info->get_width(box);
  moonbit_decref(box);
  return (CGFloat)v;
}

static void objc2_ct_cb_dealloc(void *refCon) {
  objc2_ct_cb_info_t *info = (objc2_ct_cb_info_t *)refCon;
  if (info != NULL) {
    void *box = info->box;
    info->box = NULL;
    free(info);
    objc2_callback_box_release(box);
  }
}

MOONBIT_FFI_EXPORT
void *objc2_ct_run_delegate_with_callbacks(
    void *box, double (*get_ascent)(void *), double (*get_descent)(void *),
    double (*get_width)(void *)) {
  if (box == NULL || get_ascent == NULL || get_descent == NULL ||
      get_width == NULL) {
    return NULL;
  }
  objc2_ct_cb_info_t *info =
      (objc2_ct_cb_info_t *)malloc(sizeof(objc2_ct_cb_info_t));
  if (info == NULL) {
    return NULL;
  }
  info->box = box;
  info->get_ascent = get_ascent;
  info->get_descent = get_descent;
  info->get_width = get_width;
  objc2_callback_box_acquire(box);

  CTRunDelegateCallbacks cbs = {
      kCTRunDelegateVersion1,
      objc2_ct_cb_dealloc,
      objc2_ct_cb_ascent,
      objc2_ct_cb_descent,
      objc2_ct_cb_width,
  };
  CTRunDelegateRef del = CTRunDelegateCreate(&cbs, info);
  if (del == NULL) {
    objc2_ct_cb_dealloc(info);
    return NULL;
  }
  return (void *)del;
}
