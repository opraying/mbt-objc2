/* Hand-minimized IOSurface. Not the Apple SDK.
 * C5 allowlist: import plane (GetWidthOfPlane / GetHeightOfPlane).
 * Do not add AppKit. Do not add Metal/QuartzCore packages here. */

#ifndef OBJC2_SDK_STUBS_IOSURFACE_H
#define OBJC2_SDK_STUBS_IOSURFACE_H

typedef unsigned long IOSurfaceSize;
typedef const struct __IOSurface *IOSurfaceRef;

IOSurfaceSize IOSurfaceGetWidthOfPlane(IOSurfaceRef buffer,
                                       IOSurfaceSize planeIndex);
IOSurfaceSize IOSurfaceGetHeightOfPlane(IOSurfaceRef buffer,
                                        IOSurfaceSize planeIndex);
void IOSurfaceNotAllowlisted(void);

#endif
