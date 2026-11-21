/* Scalar extern constants and scalar out-pointers (no SDK needed). */
typedef unsigned char Boolean;
typedef const struct __CFArray *CFArrayRef;
typedef struct __CFHost *CFHostRef;
#pragma clang assume_nonnull begin
CFArrayRef _Nullable CFHostGetAddressing(CFHostRef theHost, Boolean * _Nullable hasBeenResolved);
void EAGLGetVersion(unsigned int* major, unsigned int* minor);
int sysctlish(int *name, unsigned n, void *oldp, unsigned long *oldlenp);
void Takes(int *x);
extern const int kSomeDomain;
extern const float kSomeFloat;
extern const long long kSomeWide;
extern const Boolean kSomeFlag;
#pragma clang assume_nonnull end
