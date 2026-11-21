/* Fixture for enum / NS_OPTIONS constants in IR. Local so Cloud
 * (no SDK) still parses. Not an Apple header. */

enum {
  kCFCompareLessThan = -1,
  kCFCompareEqualTo = 0,
  kCFCompareGreaterThan = 1
};

typedef enum {
  NSWindowStyleMaskBorderless = 0,
  NSWindowStyleMaskTitled = 1 << 0,
  NSWindowStyleMaskClosable = 1 << 1
} NSWindowStyleMask;

typedef enum __attribute__((flag_enum)) {
  DemoOptNone = 0,
  DemoOptA = 1 << 0,
  DemoOptB = 1 << 1
} DemoOpt;
