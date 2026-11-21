/*
 * Hand-written CoreVideo helpers. Generated Create stubs already keep
 * cacheOut / textureOut on the C stack. These helpers add defaults
 * (allocator, 32BGRA + IOSurface attrs, plane 0) and unwrap a Metal
 * Object receiver.
 *
 * Create/Copy CFTypeRefs are raw +1 pointers; do not wrap.
 * CVMetalTextureGetTexture is Cocoa +0; wrap OTHER.
 */

#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

/* watchOS has neither Metal nor IOSurface: same symbols, inert results. */
#if __has_include(<IOSurface/IOSurfaceRef.h>) && __has_include(<Metal/Metal.h>)

#import <CoreFoundation/CoreFoundation.h>
#import <CoreVideo/CoreVideo.h>
#import <CoreVideo/CVMetalTextureCache.h>
#import <IOSurface/IOSurfaceRef.h> /* IOSurface.h is macOS-only */
#import <Metal/Metal.h>

MOONBIT_FFI_EXPORT
void *objc2_cv_default_metal_device(void) {
  id device = MTLCreateSystemDefaultDevice();
  return objc2_wrap_returned(device, OBJC2_FAMILY_COPY);
}

MOONBIT_FFI_EXPORT
void *objc2_cv_cache_create(void *metalDeviceObject) {
  id device = objc2_unwrap(metalDeviceObject);
  if (device == nil) {
    return NULL;
  }
  CVMetalTextureCacheRef cache = NULL;
  CVReturn status =
      CVMetalTextureCacheCreate(kCFAllocatorDefault, NULL, device, NULL, &cache);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)cache;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create(int64_t width, int64_t height) {
  CFDictionaryRef empty = CFDictionaryCreate(
      kCFAllocatorDefault, NULL, NULL, 0, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  if (empty == NULL) {
    return NULL;
  }
  const void *keys[] = {kCVPixelBufferIOSurfacePropertiesKey};
  const void *vals[] = {empty};
  CFDictionaryRef attrs = CFDictionaryCreate(
      kCFAllocatorDefault, keys, vals, 1, &kCFTypeDictionaryKeyCallBacks,
      &kCFTypeDictionaryValueCallBacks);
  CFRelease(empty);
  if (attrs == NULL) {
    return NULL;
  }
  CVPixelBufferRef pb = NULL;
  CVReturn status =
      CVPixelBufferCreate(kCFAllocatorDefault, (size_t)width, (size_t)height,
                          kCVPixelFormatType_32BGRA, attrs, &pb);
  CFRelease(attrs);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)pb;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_texture_from_image(void *cache, void *image, int64_t pixelFormat,
                                  int64_t width, int64_t height) {
  if (cache == NULL || image == NULL) {
    return NULL;
  }
  CVMetalTextureRef tex = NULL;
  CVReturn status = CVMetalTextureCacheCreateTextureFromImage(
      kCFAllocatorDefault, (CVMetalTextureCacheRef)cache,
      (CVImageBufferRef)image, NULL, (MTLPixelFormat)pixelFormat,
      (size_t)width, (size_t)height, 0, &tex);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)tex;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_metal_texture_get_texture(void *cvTex) {
  if (cvTex == NULL) {
    return NULL;
  }
  id tex = CVMetalTextureGetTexture((CVMetalTextureRef)cvTex);
  return objc2_wrap_returned(tex, OBJC2_FAMILY_OTHER);
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_get_iosurface(void *pb) {
  if (pb == NULL) {
    return NULL;
  }
  return (void *)CVPixelBufferGetIOSurface((CVPixelBufferRef)pb);
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_width_of_plane(void *buffer, int64_t planeIndex) {
  if (buffer == NULL) {
    return 0;
  }
  return (int64_t)IOSurfaceGetWidthOfPlane((IOSurfaceRef)buffer,
                                           (size_t)planeIndex);
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_height_of_plane(void *buffer, int64_t planeIndex) {
  if (buffer == NULL) {
    return 0;
  }
  return (int64_t)IOSurfaceGetHeightOfPlane((IOSurfaceRef)buffer,
                                            (size_t)planeIndex);
}

#else /* no Metal / IOSurface (watchOS) */

#import <CoreFoundation/CoreFoundation.h>
#import <CoreVideo/CoreVideo.h>

MOONBIT_FFI_EXPORT
void *objc2_cv_default_metal_device(void) {
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_cache_create(void *metalDeviceObject) {
  (void)metalDeviceObject;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_create(int64_t width, int64_t height) {
  CVPixelBufferRef pb = NULL;
  CVReturn status = CVPixelBufferCreate(kCFAllocatorDefault, (size_t)width,
                                        (size_t)height,
                                        kCVPixelFormatType_32BGRA, NULL, &pb);
  if (status != kCVReturnSuccess) {
    return NULL;
  }
  return (void *)pb;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_texture_from_image(void *cache, void *image, int64_t pixelFormat,
                                  int64_t width, int64_t height) {
  (void)cache;
  (void)image;
  (void)pixelFormat;
  (void)width;
  (void)height;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_metal_texture_get_texture(void *cvTex) {
  (void)cvTex;
  return NULL;
}

MOONBIT_FFI_EXPORT
void *objc2_cv_pixel_buffer_get_iosurface(void *pb) {
  (void)pb;
  return NULL;
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_width_of_plane(void *buffer, int64_t planeIndex) {
  (void)buffer;
  (void)planeIndex;
  return 0;
}

MOONBIT_FFI_EXPORT
int64_t objc2_cv_iosurface_height_of_plane(void *buffer, int64_t planeIndex) {
  (void)buffer;
  (void)planeIndex;
  return 0;
}

#endif
