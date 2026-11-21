/* Hand-minimized CoreFoundation. Not the Apple SDK.
 * C1 allowlist: CFRetain / CFRelease / CFString (GetLength + Create).
 * Do not add AppKit. */

#ifndef OBJC2_SDK_STUBS_COREFOUNDATION_H
#define OBJC2_SDK_STUBS_COREFOUNDATION_H

typedef unsigned int CFStringEncoding;
typedef long CFIndex;
typedef const void *CFTypeRef;
typedef const struct __CFString *CFStringRef;
typedef const struct __CFAllocator *CFAllocatorRef;

CFTypeRef CFRetain(CFTypeRef cf);
void CFRelease(CFTypeRef cf);
CFIndex CFStringGetLength(CFStringRef theString);
CFStringRef CFStringCreateWithCString(CFAllocatorRef alloc, const char *cStr,
                                      CFStringEncoding encoding);
void CFNotAllowlisted(void);

#endif
