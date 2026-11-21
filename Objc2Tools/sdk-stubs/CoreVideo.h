/* Hand-minimized CoreVideo. Not the Apple SDK.
 * C5 allowlist: CVMetalTextureCacheCreate + import plane
 * (CVMetalTextureCacheCreateTextureFromImage).
 * Do not add AppKit. Do not add Metal/QuartzCore packages here. */

#ifndef OBJC2_SDK_STUBS_COREVIDEO_H
#define OBJC2_SDK_STUBS_COREVIDEO_H

typedef int CVReturn;
typedef unsigned long MTLPixelFormat;
typedef unsigned long CVSize;

typedef const void *CFTypeRef;
typedef const struct __CFAllocator *CFAllocatorRef;
typedef const struct __CFDictionary *CFDictionaryRef;
typedef const struct __CVBuffer *CVImageBufferRef;
typedef const struct __CVMetalTextureCache *CVMetalTextureCacheRef;
typedef const struct __CVMetalTexture *CVMetalTextureRef;
typedef const struct __MTLDevice *MTLDeviceRef;

CVReturn CVMetalTextureCacheCreate(CFAllocatorRef allocator,
                                   CFDictionaryRef cacheAttributes,
                                   MTLDeviceRef metalDevice,
                                   CFDictionaryRef textureAttributes,
                                   CVMetalTextureCacheRef *cacheOut);
CVReturn CVMetalTextureCacheCreateTextureFromImage(
    CFAllocatorRef allocator, CVMetalTextureCacheRef textureCache,
    CVImageBufferRef sourceImage, CFDictionaryRef textureAttributes,
    MTLPixelFormat pixelFormat, CVSize width, CVSize height, CVSize planeIndex,
    CVMetalTextureRef *textureOut);
void CVNotAllowlisted(void);

#endif
