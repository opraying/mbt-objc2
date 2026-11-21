/* Hand-minimized Metal. Not the Apple SDK.
 * C4 allowlist: MTLCreateSystemDefaultDevice / MTLDevice / MTLTexture.
 * Pixel format enum lives in metal/ (hand constants). Do not add AppKit. */

#ifndef OBJC2_SDK_STUBS_METAL_H
#define OBJC2_SDK_STUBS_METAL_H

#import "objc-types.h"

typedef NSUInteger MTLPixelFormat;

/* NS_RETURNS_RETAINED in the real SDK (+1). */
id MTLCreateSystemDefaultDevice(void);
void MTLNotAllowlisted(void);

@interface MTLDevice
- (id)name;
- (id)newCommandQueue;
- (void)notAllowlisted;
@end

@interface MTLTexture
- (NSUInteger)width;
- (NSUInteger)height;
- (MTLPixelFormat)pixelFormat;
@end

#endif
