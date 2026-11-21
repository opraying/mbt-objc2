#ifndef OBC2_IOS_SHIM_SYS_VNODE_H
#define OBC2_IOS_SHIM_SYS_VNODE_H

/* iOS / visionOS / tvOS SDKs omit XNU <sys/vnode.h>; MoonBit runtime fs.c/dir.c use enum vtype. */
enum vtype {
  VNON,
  VREG,
  VDIR,
  VBLK,
  VCHR,
  VLNK,
  VSOCK,
  VFIFO,
  VBAD
};

#endif
