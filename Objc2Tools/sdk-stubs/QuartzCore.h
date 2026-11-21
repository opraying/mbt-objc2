/* Hand-minimized QuartzCore. Not the Apple SDK.
 * C3 allowlist: CAMetalLayer new + drawableSize.
 * CGSize stays in C; MoonBit sees Double fields.
 * Do not add AppKit. Do not add Metal / CoreVideo here. */

#ifndef OBJC2_SDK_STUBS_QUARTZCORE_H
#define OBJC2_SDK_STUBS_QUARTZCORE_H

@interface NSObject
@end

@interface CALayer : NSObject
@end

typedef struct CGSize {
  double width;
  double height;
} CGSize;

@interface CAMetalLayer : CALayer
+ (instancetype)new;
- (CGSize)drawableSize;
- (void)setDrawableSize:(CGSize)size;
- (void)notAllowlisted;
@end

#endif
