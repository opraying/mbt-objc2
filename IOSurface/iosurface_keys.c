#include <CoreFoundation/CoreFoundation.h>
#if __has_include(<IOSurface/IOSurfaceRef.h>)
#include <IOSurface/IOSurfaceRef.h> /* IOSurface.h is macOS-only */
#define OBJC2_IOSURFACE_KEY(k) ((void *)(k))
#else
/* watchOS: no IOSurface; keys are NULL. */
#define OBJC2_IOSURFACE_KEY(k) ((void *)0)
#endif

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

MOONBIT_FFI_EXPORT
void *objc2_k_iosurface_width(void) {
  return OBJC2_IOSURFACE_KEY(kIOSurfaceWidth);
}

MOONBIT_FFI_EXPORT
void *objc2_k_iosurface_height(void) {
  return OBJC2_IOSURFACE_KEY(kIOSurfaceHeight);
}

MOONBIT_FFI_EXPORT
void *objc2_k_iosurface_bytes_per_element(void) {
  return OBJC2_IOSURFACE_KEY(kIOSurfaceBytesPerElement);
}

MOONBIT_FFI_EXPORT
void *objc2_k_iosurface_pixel_format(void) {
  return OBJC2_IOSURFACE_KEY(kIOSurfacePixelFormat);
}