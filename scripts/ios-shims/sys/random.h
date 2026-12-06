#ifndef OBC2_IOS_SHIM_SYS_RANDOM_H
#define OBC2_IOS_SHIM_SYS_RANDOM_H

#include <errno.h>
#include <stddef.h>
#include <stdlib.h>

/* iOS / visionOS / tvOS SDKs omit <sys/random.h>; MoonBit runtime env.c uses getentropy(). */
static inline int getentropy(void *buf, size_t buflen) {
  if (buflen > 256) {
    errno = EIO;
    return -1;
  }
  arc4random_buf(buf, buflen);
  return 0;
}

#endif
