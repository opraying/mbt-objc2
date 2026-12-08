/*
 * libclang walker for translator IR. Loaded at runtime from LIBCLANG_PATH
 * so moon.pkg does not bake a Nix or Ubuntu llvm path.
 *
 * What this extracts (HeaderIr):
 *   @interface / @protocol  → ClassIr (protocols have no superclass)
 *   @category               → methods merged onto the owning class
 *   instance/class methods  → selector, @encode, spelling, nullability
 *   @property               → getter + setter (readonly → getter only)
 *   exported C functions    → FnIr (skips inlines and __-prefixed names)
 *   enum constants          → ConstIr (NS_OPTIONS / enum { kFoo = 1 })
 *   integer #define         → ConstIr (object-like, numeric token)
 *   superclass + .framework → umbrellas drop foreign types in emit
 *
 * What this does *not* extract (see TRANSLATOR.md "Not yet"):
 *   typedefs as distinct types, function-like / alias / float macros
 *   Block signatures (encode stays @?; emit maps args/returns to Block;
 *   callers construct with block_void / block_id / block_id_idx_stop)
 *   bitfields, unions, dispatch types
 *
 * Port-loop rule: if a crate needs a new IR shape, add it here and a
 * tools wbtest — do not parse the header again inside the Apple package.
 */

#include <moonbit.h>
#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

typedef struct {
  const void *data;
  unsigned private_flags;
} CXString;

typedef struct {
  int kind;
  int xdata;
  const void *data[3];
} CXCursor;

typedef struct {
  int kind;
  void *data[2];
} CXType;

struct CXUnsavedFile {
  const char *Filename;
  const char *Contents;
  unsigned long Length;
};

typedef void *CXIndex;
typedef struct CXTranslationUnitImpl *CXTranslationUnit;
typedef void *CXClientData;
typedef void *CXFile;

typedef struct {
  const void *ptr_data[2];
  unsigned int_data;
} CXSourceLocation;

typedef struct {
  const void *ptr_data[2];
  unsigned begin_int_data;
  unsigned end_int_data;
} CXSourceRange;

typedef struct {
  unsigned int_data[4];
  void *ptr_data;
} CXToken;

enum {
  CXCursor_EnumDecl = 5,
  CXCursor_EnumConstantDecl = 7,
  CXCursor_MacroDefinition = 501,
  CXCursor_FunctionDecl = 8,
  CXCursor_VarDecl = 9,
  CXCursor_TypedefDecl = 20,
  CXCursor_ObjCInterfaceDecl = 11,
  CXCursor_ObjCCategoryDecl = 12,
  CXCursor_ObjCProtocolDecl = 13,
  CXCursor_ObjCPropertyDecl = 14,
  CXCursor_ObjCInstanceMethodDecl = 16,
  CXCursor_ObjCClassMethodDecl = 17,
  CXCursor_ObjCSuperClassRef = 40,
  CXCursor_ObjCProtocolRef = 41,
  CXCursor_ObjCClassRef = 42,
  CXCursor_UnexposedAttr = 400,
  CXCursor_NSReturnsRetained = 420,
  CXCursor_NSReturnsNotRetained = 421,
  CXChildVisit_Break = 0,
  CXChildVisit_Continue = 1,
  CXChildVisit_Recurse = 2,
  CXTypeNullability_NonNull = 0,
  CXTypeNullability_Nullable = 1,
  CXTypeNullability_Unspecified = 2,
  CXTypeNullability_Invalid = 3,
  CXTypeNullability_NullableResult = 4,
  CXObjCPropertyAttr_readonly = 0x01,
  /* 0x400 is CXObjCPropertyAttr_strong: every strong property used to be
   * emitted as a class property as well. */
  CXObjCPropertyAttr_class = 0x1000,
  CXTranslationUnit_DetailedPreprocessingRecord = 0x01,
  CXTranslationUnit_ForSerialization = 0x10,
  CXTranslationUnit_SkipFunctionBodies = 0x40,
  CXTranslationUnit_KeepGoing = 0x200,
  /* Keep AttributedType sugar so clang_Type_getNullability sees
   * _Nullable / _Nonnull (and NS_ASSUME_NONNULL); without it libclang
   * hands back the equivalent type and nullability is always unknown. */
  CXTranslationUnit_IncludeAttributedTypes = 0x1000,
  CXType_Attributed = 163,
  CXType_Typedef = 107,
  CXType_Elaborated = 119,
  CXType_ObjCObjectPointer = 109,
  CXType_Enum = 106,
  CXLinkage_Invalid = 0,
  CXLinkage_NoLinkage = 1,
  CXLinkage_Internal = 2,
  CXLinkage_UniqueExternal = 3,
  CXLinkage_External = 4,
  CX_SC_Extern = 2,
  CX_SC_Static = 3,
  CXAvailability_Deprecated = 1,
  CXAvailability_NotAvailable = 2
};

typedef int (*CXCursorVisitor)(CXCursor cursor, CXCursor parent,
                               CXClientData client_data);

typedef struct {
  char *data;
  size_t len;
  size_t cap;
} buf_t;

typedef struct {
  char *sel;
  int class_method;
} sel_slot;

typedef struct class_entry {
  char name[256];
  char super_name[256];
  char framework[128];
  int has_super;
  buf_t methods;
  int nmethods;
  buf_t protos; /* adopted protocol names, '\n'-terminated */
  buf_t doc;    /* raw doc comment of the @interface / @protocol */
  buf_t avail;  /* `,"avail":…` of the @interface / @protocol */
  sel_slot *sels;
  size_t sel_cap;
  size_t sel_len;
  struct class_entry *next;
} class_entry;

#define FW_CACHE_CAP 2048
typedef struct {
  CXFile file;
  char fw[128];
} fw_cache_slot;

typedef struct flag_node {
  char name[128];
  struct flag_node *next;
} flag_node;

typedef struct tu_ctx_s {
  class_entry *classes;
  class_entry *classes_tail;
  class_entry **class_slots;
  size_t class_cap;
  size_t class_len;
  buf_t functions;
  int nfunctions;
  buf_t constants;
  int nconstants;
  char **const_slots;
  size_t const_cap;
  size_t const_len;
  flag_node *flag_enums;
  fw_cache_slot *fw_cache;
  int has_enum_parent;
  CXCursor last_enum_parent;
  char last_enum_group[128];
  int last_enum_options;
  const char *last_enum_enc;
  const char *target_fw;
  CXTranslationUnit tu;
  int filter_unavailable;
  int ok;
} tu_ctx_t;

static uint64_t str_hash(const char *s) {
  uint64_t h = 14695981039346656037ULL;
  while (*s) {
    h ^= (uint8_t)(*s++);
    h *= 1099511628211ULL;
  }
  return h;
}

static int is_foreign_fw(const tu_ctx_t *ctx, const char *fw) {
  return ctx != NULL && ctx->target_fw != NULL && ctx->target_fw[0] != '\0' &&
         strcmp(ctx->target_fw, "*") != 0 && fw != NULL && fw[0] != '\0' &&
         strcmp(fw, ctx->target_fw) != 0;
}

static void *g_lib;
static CXIndex g_idx;

static CXIndex (*p_createIndex)(int, int);
static void (*p_disposeIndex)(CXIndex);
static CXTranslationUnit (*p_parseTranslationUnit)(
    CXIndex, const char *, const char *const *, int, struct CXUnsavedFile *,
    unsigned, unsigned);
static unsigned (*p_defaultSaveOptions)(CXTranslationUnit);
static int (*p_saveTranslationUnit)(CXTranslationUnit, const char *, unsigned);
static void (*p_disposeTranslationUnit)(CXTranslationUnit);
static CXCursor (*p_getTranslationUnitCursor)(CXTranslationUnit);
static unsigned (*p_visitChildren)(CXCursor, CXCursorVisitor, CXClientData);
static int (*p_getCursorKind)(CXCursor);
static CXString (*p_getCursorSpelling)(CXCursor);
static CXType (*p_getCursorResultType)(CXCursor);
static CXType (*p_getCursorType)(CXCursor);
static CXString (*p_getTypeSpelling)(CXType);
static CXString (*p_typeObjCEncoding)(CXType);
static int (*p_typeNullability)(CXType);
static int (*p_cursorNumArguments)(CXCursor);
static CXCursor (*p_cursorArgument)(CXCursor, unsigned);
static const char *(*p_getCString)(CXString);
static void (*p_disposeString)(CXString);
static unsigned (*p_prop_attrs)(CXCursor, unsigned);
static CXString (*p_prop_getter)(CXCursor);
static CXString (*p_prop_setter)(CXCursor);
/* Optional: Apple header doc comments (block, HeaderDoc and `///`). */
static CXString (*p_rawComment)(CXCursor);
static CXString (*p_getCursorPrettyPrinted)(CXCursor, void *);
static CXSourceLocation (*p_getCursorLocation)(CXCursor);
static void (*p_getSpellingLocation)(CXSourceLocation, CXFile *, unsigned *,
                                     unsigned *, unsigned *);
static void (*p_getExpansionLocation)(CXSourceLocation, CXFile *, unsigned *,
                                      unsigned *, unsigned *);
static CXString (*p_getFileName)(CXFile);
static unsigned (*p_isFunctionInlined)(CXCursor);
static unsigned (*p_getCursorLinkage)(CXCursor);
static long long (*p_getEnumConstantDeclValue)(CXCursor);
static CXSourceRange (*p_getCursorExtent)(CXCursor);
static void (*p_tokenize)(CXTranslationUnit, CXSourceRange, CXToken **,
                          unsigned *);
static void (*p_disposeTokens)(CXTranslationUnit, CXToken *, unsigned);
static CXString (*p_getTokenSpelling)(CXTranslationUnit, CXToken);
static CXTranslationUnit (*p_cursorTU)(CXCursor);
static unsigned (*p_isMacroFunctionLike)(CXCursor);
static unsigned (*p_isFromMainFile)(CXSourceLocation);
static CXType (*p_getCanonicalType)(CXType);
static CXCursor (*p_getCursorSemanticParent)(CXCursor);
static CXCursor (*p_getCanonicalCursor)(CXCursor);
static CXType (*p_getEnumDeclIntegerType)(CXCursor);
static CXType (*p_getPointeeType)(CXType);
static CXType (*p_getResultType)(CXType);
static int (*p_getNumArgTypes)(CXType);
static CXType (*p_getArgType)(CXType, unsigned);
static unsigned (*p_isFunctionTypeVariadic)(CXType);
static CXType (*p_typeModifiedType)(CXType);
static CXCursor (*p_getTypeDeclaration)(CXType);
static CXType (*p_getTypedefUnderlying)(CXCursor);
static int (*p_getStorageClass)(CXCursor);
static unsigned (*p_isVariadic)(CXCursor);
static int (*p_getCursorAvailability)(CXCursor);
typedef struct {
  int Major;
  int Minor;
  int Subminor;
} CXVersion;
typedef struct {
  CXString Platform;
  CXVersion Introduced;
  CXVersion Deprecated;
  CXVersion Obsoleted;
  int Unavailable;
  CXString Message;
} CXPlatformAvailability;
/* Optional: per-platform API_AVAILABLE / API_DEPRECATED / API_UNAVAILABLE. */
static int (*p_platformAvailability)(CXCursor, int *, CXString *, int *,
                                     CXString *, CXPlatformAvailability *, int);
static void (*p_disposePlatformAvailability)(CXPlatformAvailability *);
typedef int (*CXFieldVisitor)(CXCursor, CXClientData);
static unsigned (*p_typeVisitFields)(CXType, CXFieldVisitor, CXClientData);

static int buf_grow(buf_t *b, size_t need) {
  size_t cap = b->cap ? b->cap : 64;
  while (cap < need) {
    cap *= 2;
  }
  char *p = (char *)realloc(b->data, cap);
  if (p == NULL) {
    return 0;
  }
  b->data = p;
  b->cap = cap;
  return 1;
}

static int buf_append(buf_t *b, const char *s, size_t n) {
  if (!buf_grow(b, b->len + n + 1)) {
    return 0;
  }
  memcpy(b->data + b->len, s, n);
  b->len += n;
  b->data[b->len] = '\0';
  return 1;
}

static int buf_puts(buf_t *b, const char *s) {
  return buf_append(b, s, strlen(s));
}

static int buf_putc(buf_t *b, char c) {
  return buf_append(b, &c, 1);
}

static void buf_free(buf_t *b) {
  free(b->data);
  b->data = NULL;
  b->len = 0;
  b->cap = 0;
}

static int buf_json_str(buf_t *b, const char *s) {
  if (s == NULL) {
    s = "";
  }
  if (!buf_putc(b, '"')) {
    return 0;
  }
  for (; *s; s++) {
    unsigned char c = (unsigned char)*s;
    switch (c) {
    case '"':
      if (!buf_puts(b, "\\\"")) {
        return 0;
      }
      break;
    case '\\':
      if (!buf_puts(b, "\\\\")) {
        return 0;
      }
      break;
    case '\n':
      if (!buf_puts(b, "\\n")) {
        return 0;
      }
      break;
    case '\r':
      if (!buf_puts(b, "\\r")) {
        return 0;
      }
      break;
    case '\t':
      if (!buf_puts(b, "\\t")) {
        return 0;
      }
      break;
    default:
      if (c < 0x20) {
        char tmp[8];
        snprintf(tmp, sizeof tmp, "\\u%04x", c);
        if (!buf_puts(b, tmp)) {
          return 0;
        }
      } else if (!buf_putc(b, (char)c)) {
        return 0;
      }
      break;
    }
  }
  return buf_putc(b, '"');
}

static char *mbt_string_to_utf8(moonbit_string_t s, size_t *len_out) {
  int32_t n = s ? (int32_t)Moonbit_array_length(s) : 0;
  size_t cap = (size_t)n * 3u + 1u;
  char *out = (char *)malloc(cap);
  if (out == NULL) {
    return NULL;
  }
  size_t o = 0;
  for (int32_t i = 0; i < n; i++) {
    uint32_t cp = s[i];
    if (cp >= 0xD800u && cp <= 0xDBFFu && i + 1 < n) {
      uint32_t lo = s[i + 1];
      if (lo >= 0xDC00u && lo <= 0xDFFFu) {
        cp = 0x10000u + ((cp - 0xD800u) << 10) + (lo - 0xDC00u);
        i++;
      }
    }
    if (cp < 0x80u) {
      out[o++] = (char)cp;
    } else if (cp < 0x800u) {
      out[o++] = (char)(0xC0u | (cp >> 6));
      out[o++] = (char)(0x80u | (cp & 0x3Fu));
    } else if (cp < 0x10000u) {
      out[o++] = (char)(0xE0u | (cp >> 12));
      out[o++] = (char)(0x80u | ((cp >> 6) & 0x3Fu));
      out[o++] = (char)(0x80u | (cp & 0x3Fu));
    } else {
      out[o++] = (char)(0xF0u | (cp >> 18));
      out[o++] = (char)(0x80u | ((cp >> 12) & 0x3Fu));
      out[o++] = (char)(0x80u | ((cp >> 6) & 0x3Fu));
      out[o++] = (char)(0x80u | (cp & 0x3Fu));
    }
  }
  out[o] = '\0';
  if (len_out) {
    *len_out = o;
  }
  return out;
}

static moonbit_string_t utf8_to_mbt_string(const char *s, size_t n) {
  int32_t units = 0;
  size_t i = 0;
  while (i < n) {
    unsigned char c = (unsigned char)s[i];
    if (c < 0x80) {
      units++;
      i++;
    } else if ((c & 0xE0) == 0xC0) {
      units++;
      i += 2;
    } else if ((c & 0xF0) == 0xE0) {
      units++;
      i += 3;
    } else if ((c & 0xF8) == 0xF0) {
      units += 2;
      i += 4;
    } else {
      units++;
      i++;
    }
  }
  moonbit_string_t out = moonbit_make_string_raw(units);
  int32_t j = 0;
  i = 0;
  while (i < n && j < units) {
    unsigned char c = (unsigned char)s[i];
    uint32_t cp;
    if (c < 0x80) {
      cp = c;
      i++;
    } else if ((c & 0xE0) == 0xC0 && i + 1 < n) {
      cp = ((uint32_t)(c & 0x1F) << 6) |
           ((unsigned char)s[i + 1] & 0x3Fu);
      i += 2;
    } else if ((c & 0xF0) == 0xE0 && i + 2 < n) {
      cp = ((uint32_t)(c & 0x0F) << 12) |
           ((uint32_t)((unsigned char)s[i + 1] & 0x3F) << 6) |
           ((unsigned char)s[i + 2] & 0x3Fu);
      i += 3;
    } else if ((c & 0xF8) == 0xF0 && i + 3 < n) {
      cp = ((uint32_t)(c & 0x07) << 18) |
           ((uint32_t)((unsigned char)s[i + 1] & 0x3F) << 12) |
           ((uint32_t)((unsigned char)s[i + 2] & 0x3F) << 6) |
           ((unsigned char)s[i + 3] & 0x3Fu);
      i += 4;
    } else {
      cp = '?';
      i++;
    }
    if (cp <= 0xFFFFu) {
      out[j++] = (uint16_t)cp;
    } else {
      cp -= 0x10000u;
      out[j++] = (uint16_t)(0xD800u + (cp >> 10));
      if (j < units) {
        out[j++] = (uint16_t)(0xDC00u + (cp & 0x3FFu));
      }
    }
  }
  return out;
}

static moonbit_string_t error_json(const char *msg) {
  buf_t b = {0};
  buf_puts(&b, "{\"error\":");
  buf_json_str(&b, msg);
  buf_putc(&b, '}');
  moonbit_string_t s = utf8_to_mbt_string(b.data ? b.data : "", b.len);
  buf_free(&b);
  return s;
}

static int try_dlopen(const char *path) {
  if (path == NULL || path[0] == '\0') {
    return 0;
  }
  g_lib = dlopen(path, RTLD_LAZY);
  return g_lib != NULL;
}

static int try_dir(const char *dir, char *err, size_t errlen) {
  static const char *names[] = {
      "libclang.dylib",
      "libclang.so",
      "libclang.so.1",
      "libclang-18.so",
      "libclang-18.so.1",
      "libclang.so.18",
      "libclang-19.so.1",
      "libclang-21.so.1",
      "libclang-22.so.1",
      NULL,
  };
  char path[4096];
  int i;
  if (dir == NULL || dir[0] == '\0') {
    return 0;
  }
  for (i = 0; names[i]; i++) {
    snprintf(path, sizeof path, "%s/%s", dir, names[i]);
    if (try_dlopen(path)) {
      return 1;
    }
  }
  if (err && errlen) {
    snprintf(err, errlen, "dlopen in %s: %s", dir, dlerror());
  }
  return 0;
}

static int load_libclang(char *err, size_t errlen) {
  const char *env;
  if (g_lib) {
    return 1;
  }
  env = getenv("LIBCLANG_PATH");
  if (env && try_dir(env, err, errlen)) {
    return 1;
  }
  if (try_dir("/usr/lib/llvm-18/lib", err, errlen) ||
      try_dir("/usr/lib/llvm-19/lib", err, errlen) ||
      try_dir("/usr/lib/x86_64-linux-gnu", err, errlen) ||
      try_dir("/usr/lib/aarch64-linux-gnu", err, errlen) ||
      try_dir("/Library/Developer/CommandLineTools/usr/lib", err, errlen) ||
      try_dir("/opt/homebrew/opt/llvm/lib", err, errlen) ||
      try_dlopen("libclang.dylib") || try_dlopen("libclang.so.1") ||
      try_dlopen("libclang.so")) {
    return 1;
  }
  snprintf(err, errlen,
           "cannot dlopen libclang (LIBCLANG_PATH=%s)",
           env && env[0] ? env : "(unset)");
  return 0;
}

#define OBJC2_DLSYM(fn, name)                                                  \
  do {                                                                         \
    *(void **)(&fn) = dlsym(g_lib, name);                                      \
    if (fn == NULL) {                                                          \
      snprintf(err, errlen, "dlsym %s failed", name);                          \
      return 0;                                                                \
    }                                                                          \
  } while (0)

static int load_syms(char *err, size_t errlen) {
  if (p_createIndex) {
    return 1;
  }
  OBJC2_DLSYM(p_createIndex, "clang_createIndex");
  OBJC2_DLSYM(p_disposeIndex, "clang_disposeIndex");
  OBJC2_DLSYM(p_parseTranslationUnit, "clang_parseTranslationUnit");
  p_defaultSaveOptions = (unsigned (*)(CXTranslationUnit))dlsym(
      g_lib, "clang_defaultSaveOptions");
  p_saveTranslationUnit = (int (*)(CXTranslationUnit, const char *,
                                   unsigned))dlsym(g_lib,
                                                   "clang_saveTranslationUnit");
  OBJC2_DLSYM(p_disposeTranslationUnit, "clang_disposeTranslationUnit");
  OBJC2_DLSYM(p_getTranslationUnitCursor, "clang_getTranslationUnitCursor");
  OBJC2_DLSYM(p_visitChildren, "clang_visitChildren");
  OBJC2_DLSYM(p_getCursorKind, "clang_getCursorKind");
  OBJC2_DLSYM(p_getCursorSpelling, "clang_getCursorSpelling");
  OBJC2_DLSYM(p_getCursorResultType, "clang_getCursorResultType");
  OBJC2_DLSYM(p_getCursorType, "clang_getCursorType");
  OBJC2_DLSYM(p_getTypeSpelling, "clang_getTypeSpelling");
  OBJC2_DLSYM(p_typeObjCEncoding, "clang_Type_getObjCEncoding");
  OBJC2_DLSYM(p_typeNullability, "clang_Type_getNullability");
  OBJC2_DLSYM(p_cursorNumArguments, "clang_Cursor_getNumArguments");
  OBJC2_DLSYM(p_cursorArgument, "clang_Cursor_getArgument");
  OBJC2_DLSYM(p_getCString, "clang_getCString");
  OBJC2_DLSYM(p_disposeString, "clang_disposeString");
  p_prop_attrs = (unsigned (*)(CXCursor, unsigned))dlsym(
      g_lib, "clang_Cursor_getObjCPropertyAttributes");
  p_prop_getter =
      (CXString(*)(CXCursor))dlsym(g_lib, "clang_Cursor_getObjCPropertyGetterName");
  p_prop_setter =
      (CXString(*)(CXCursor))dlsym(g_lib, "clang_Cursor_getObjCPropertySetterName");
  p_rawComment =
      (CXString(*)(CXCursor))dlsym(g_lib, "clang_Cursor_getRawCommentText");
  p_getCursorPrettyPrinted = (CXString (*)(CXCursor, void *))dlsym(
      g_lib, "clang_getCursorPrettyPrinted");
  OBJC2_DLSYM(p_getCursorLocation, "clang_getCursorLocation");
  OBJC2_DLSYM(p_getSpellingLocation, "clang_getSpellingLocation");
  OBJC2_DLSYM(p_getExpansionLocation, "clang_getExpansionLocation");
  OBJC2_DLSYM(p_getFileName, "clang_getFileName");
  OBJC2_DLSYM(p_isFunctionInlined, "clang_Cursor_isFunctionInlined");
  OBJC2_DLSYM(p_getCursorLinkage, "clang_getCursorLinkage");
  OBJC2_DLSYM(p_getEnumConstantDeclValue, "clang_getEnumConstantDeclValue");
  p_getCursorExtent =
      (CXSourceRange(*)(CXCursor))dlsym(g_lib, "clang_getCursorExtent");
  p_tokenize = (void (*)(CXTranslationUnit, CXSourceRange, CXToken **,
                         unsigned *))dlsym(g_lib, "clang_tokenize");
  p_disposeTokens = (void (*)(CXTranslationUnit, CXToken *, unsigned))dlsym(
      g_lib, "clang_disposeTokens");
  p_cursorTU = (CXTranslationUnit(*)(CXCursor))dlsym(
      g_lib, "clang_Cursor_getTranslationUnit");
  p_getTokenSpelling = (CXString(*)(CXTranslationUnit, CXToken))dlsym(
      g_lib, "clang_getTokenSpelling");
  p_isMacroFunctionLike =
      (unsigned (*)(CXCursor))dlsym(g_lib, "clang_Cursor_isMacroFunctionLike");
  p_isFromMainFile =
      (unsigned (*)(CXSourceLocation))dlsym(g_lib, "clang_Location_isFromMainFile");
  p_getCanonicalType =
      (CXType (*)(CXType))dlsym(g_lib, "clang_getCanonicalType");
  p_getCursorSemanticParent =
      (CXCursor(*)(CXCursor))dlsym(g_lib, "clang_getCursorSemanticParent");
  p_getCanonicalCursor =
      (CXCursor(*)(CXCursor))dlsym(g_lib, "clang_getCanonicalCursor");
  p_getEnumDeclIntegerType =
      (CXType(*)(CXCursor))dlsym(g_lib, "clang_getEnumDeclIntegerType");
  p_getPointeeType =
      (CXType (*)(CXType))dlsym(g_lib, "clang_getPointeeType");
  p_getResultType =
      (CXType (*)(CXType))dlsym(g_lib, "clang_getResultType");
  p_getNumArgTypes =
      (int (*)(CXType))dlsym(g_lib, "clang_getNumArgTypes");
  p_getArgType =
      (CXType (*)(CXType, unsigned))dlsym(g_lib, "clang_getArgType");
  p_isFunctionTypeVariadic =
      (unsigned (*)(CXType))dlsym(g_lib, "clang_isFunctionTypeVariadic");
  p_typeModifiedType =
      (CXType (*)(CXType))dlsym(g_lib, "clang_Type_getModifiedType");
  p_getTypeDeclaration =
      (CXCursor (*)(CXType))dlsym(g_lib, "clang_getTypeDeclaration");
  p_getTypedefUnderlying =
      (CXType (*)(CXCursor))dlsym(g_lib, "clang_getTypedefDeclUnderlyingType");
  p_getStorageClass =
      (int (*)(CXCursor))dlsym(g_lib, "clang_Cursor_getStorageClass");
  p_isVariadic =
      (unsigned (*)(CXCursor))dlsym(g_lib, "clang_Cursor_isVariadic");
  p_getCursorAvailability =
      (int (*)(CXCursor))dlsym(g_lib, "clang_getCursorAvailability");
  p_platformAvailability =
      (int (*)(CXCursor, int *, CXString *, int *, CXString *,
               CXPlatformAvailability *, int))dlsym(
          g_lib, "clang_getCursorPlatformAvailability");
  p_disposePlatformAvailability = (void (*)(CXPlatformAvailability *))dlsym(
      g_lib, "clang_disposeCXPlatformAvailability");
  p_typeVisitFields = (unsigned (*)(CXType, CXFieldVisitor, CXClientData))dlsym(
      g_lib, "clang_Type_visitFields");
  return 1;
}

static char *cx_dup(CXString s) {
  const char *p = p_getCString(s);
  char *out = strdup(p ? p : "");
  p_disposeString(s);
  return out;
}

static const char *nullability_json(int k) {
  switch (k) {
  case CXTypeNullability_NonNull:
    return "nonnull";
  case CXTypeNullability_Nullable:
  case CXTypeNullability_NullableResult:
    return "nullable";
  default:
    return NULL;
  }
}

static CXType strip_attributed(CXType t) {
  int i;
  /* Unexposed covers MacroQualifiedType (`__TVOS_PROHIBITED NSString *`),
   * which libclang's getModifiedType looks through to the attributed type. */
  for (i = 0; i < 8 && p_typeModifiedType != NULL &&
              (t.kind == CXType_Attributed || t.kind == 1 /* Unexposed */);
       i++) {
    CXType m = p_typeModifiedType(t);
    if (m.kind == 0) {
      break;
    }
    t = m;
  }
  return t;
}

static int unwrap_block_fn_proto(CXType t, CXType *out_fn) {
  CXType cur = t;
  int step;
  if (p_getPointeeType == NULL || p_getNumArgTypes == NULL ||
      p_getResultType == NULL || p_getArgType == NULL) {
    return 0;
  }
  for (step = 0; step < 8; step++) {
    CXType pt = p_getPointeeType(cur);
    if (pt.kind != 0 && p_getNumArgTypes(pt) >= 0) {
      *out_fn = pt;
      return 1;
    }
    if (p_typeModifiedType != NULL) {
      CXType mod = p_typeModifiedType(cur);
      if (mod.kind != 0 &&
          (mod.kind != cur.kind || mod.data[0] != cur.data[0] ||
           mod.data[1] != cur.data[1])) {
        cur = mod;
        continue;
      }
    }
    if (p_getTypeDeclaration != NULL && p_getTypedefUnderlying != NULL) {
      CXCursor decl = p_getTypeDeclaration(cur);
      CXType under = p_getTypedefUnderlying(decl);
      if (under.kind != 0 &&
          (under.kind != cur.kind || under.data[0] != cur.data[0] ||
           under.data[1] != cur.data[1])) {
        cur = under;
        continue;
      }
    }
    break;
  }
  if (p_getCanonicalType != NULL) {
    CXType can = p_getCanonicalType(t);
    CXType pt = p_getPointeeType(can);
    if (pt.kind != 0 && p_getNumArgTypes(pt) >= 0) {
      *out_fn = pt;
      return 1;
    }
  }
  return 0;
}

static char *enrich_block_encode(CXType t, char *raw_encode) {
  CXType fn_ty;
  int nargs;
  int i;
  char *ret_enc;
  buf_t eb = {0};
  if (raw_encode == NULL || strcmp(raw_encode, "@?") != 0) {
    return raw_encode;
  }
  if (!unwrap_block_fn_proto(t, &fn_ty)) {
    return raw_encode;
  }
  /* `(^)()` (no prototype, CXType_FunctionNoProto = 110) counts as
   * variadic to libclang; the Block is invoked with no arguments. */
  if (fn_ty.kind == 110) {
    nargs = 0;
  } else {
    if (p_isFunctionTypeVariadic != NULL && p_isFunctionTypeVariadic(fn_ty)) {
      return raw_encode;
    }
    nargs = p_getNumArgTypes(fn_ty);
  }
  if (nargs < 0 || nargs > 8) {
    return raw_encode;
  }
  ret_enc = cx_dup(p_typeObjCEncoding(p_getResultType(fn_ty)));
  if (ret_enc == NULL || ret_enc[0] == '\0') {
    free(ret_enc);
    return raw_encode;
  }
  if (!buf_puts(&eb, "@?\t") || !buf_puts(&eb, ret_enc)) {
    free(ret_enc);
    buf_free(&eb);
    return raw_encode;
  }
  free(ret_enc);
  for (i = 0; i < nargs; i++) {
    CXType at = p_getArgType(fn_ty, (unsigned)i);
    char *ae = cx_dup(p_typeObjCEncoding(at));
    char *as = cx_dup(p_getTypeSpelling(at));
    char *p;
    if (ae == NULL || as == NULL) {
      free(ae);
      free(as);
      buf_free(&eb);
      return raw_encode;
    }
    for (p = ae; *p; p++) {
      if (*p == '\t' || *p == '\n' || *p == '\r') {
        *p = ' ';
      }
    }
    for (p = as; *p; p++) {
      if (*p == '\t' || *p == '\n' || *p == '\r') {
        *p = ' ';
      }
    }
    if (!buf_putc(&eb, '\t') || !buf_puts(&eb, ae) || !buf_putc(&eb, '\t') ||
        !buf_puts(&eb, as)) {
      free(ae);
      free(as);
      buf_free(&eb);
      return raw_encode;
    }
    free(ae);
    free(as);
  }
  /* Non-void Blocks end with the return type spelling (an odd trailing
   * segment): typedef'd Blocks (`NSComparator`) carry no `(^` spelling to
   * read it from. Parsers that pair segments ignore it. */
  if (p_getTypeSpelling != NULL) {
    CXType rt = p_getResultType(fn_ty);
    char *re = cx_dup(p_typeObjCEncoding(rt));
    int is_void = re == NULL || strcmp(re, "v") == 0;
    free(re);
    if (!is_void) {
      char *rs = cx_dup(p_getTypeSpelling(rt));
      char *p;
      if (rs != NULL && rs[0] != '\0') {
        for (p = rs; *p; p++) {
          if (*p == '\t' || *p == '\n' || *p == '\r') {
            *p = ' ';
          }
        }
        if (!buf_putc(&eb, '\t') || !buf_puts(&eb, rs)) {
          free(rs);
          buf_free(&eb);
          return raw_encode;
        }
      }
      free(rs);
    }
  }
  free(raw_encode);
  return eb.data;
}

typedef struct {
  buf_t *b;
  int ok;
} field_ctx;

/* Sets *data when a field's canonical type is a C enum (`NS_ENUM`,
 * `CF_OPTIONS`, plain `enum`). */
static int record_enum_field_visit(CXCursor c, CXClientData data) {
  CXType ft = p_getCanonicalType(strip_attributed(p_getCursorType(c)));
  if (ft.kind == CXType_Enum) {
    *(int *)data = 1;
    return 0 /* CXVisit_Break */;
  }
  return 1 /* CXVisit_Continue */;
}

static int record_field_visit(CXCursor c, CXClientData data) {
  field_ctx *fc = (field_ctx *)data;
  char *name = cx_dup(p_getCursorSpelling(c));
  char *sp = cx_dup(p_getTypeSpelling(strip_attributed(p_getCursorType(c))));
  char *p;
  for (p = sp; p && *p; p++) {
    if (*p == '\t' || *p == '|') {
      *p = ' ';
    }
  }
  fc->ok = fc->ok && name && sp && name[0] && buf_putc(fc->b, '\t') &&
           buf_puts(fc->b, sp) && buf_putc(fc->b, '|') &&
           buf_puts(fc->b, name);
  free(name);
  free(sp);
  return fc->ok ? 1 /* CXVisit_Continue */ : 0 /* CXVisit_Break */;
}

/*
 * Structs whose fields are SIMD vectors (`GKBox`, `MDLAxisAlignedBoundingBox`)
 * have an empty `@encode` body (`{GKBox=}`, `{?=}`). Append each field as
 * `\t<type spelling>|<name>` (like the Block `@?\t…` extension) so the
 * emitter can declare the real layout in C. Structs with a C enum field
 * (`CMTime.flags`, `CGContentToneMappingInfo.method`) carry the same tail
 * after their regular body, so the emitter can type those fields.
 */
static char *enrich_record_encode(CXType t, char *raw_encode) {
  size_t n;
  CXType canon;
  CXCursor decl;
  buf_t eb = {0};
  field_ctx fc;
  if (raw_encode == NULL || p_typeVisitFields == NULL ||
      p_getCanonicalType == NULL || p_getTypeDeclaration == NULL) {
    return raw_encode;
  }
  n = strlen(raw_encode);
  if (n < 3 || raw_encode[0] != '{' || raw_encode[n - 1] != '}') {
    return raw_encode;
  }
  canon = p_getCanonicalType(t);
  decl = p_getTypeDeclaration(canon);
  if (p_getCursorKind(decl) != 2 /* CXCursor_StructDecl */) {
    return raw_encode;
  }
  {
    /* Body after '=' must be empty or only vector-array shells (`[3]`),
     * or the struct has a C enum field. */
    const char *eq = strchr(raw_encode, '=');
    const char *q;
    int shell_only = 1;
    if (eq == NULL) {
      return raw_encode;
    }
    for (q = eq + 1; q < raw_encode + n - 1; q++) {
      if (!(*q == '[' || *q == ']' || (*q >= '0' && *q <= '9'))) {
        shell_only = 0;
        break;
      }
    }
    if (!shell_only) {
      int has_enum = 0;
      p_typeVisitFields(canon, record_enum_field_visit, &has_enum);
      if (!has_enum) {
        return raw_encode;
      }
    }
  }
  if (!buf_puts(&eb, raw_encode)) {
    buf_free(&eb);
    return raw_encode;
  }
  fc.b = &eb;
  fc.ok = 1;
  p_typeVisitFields(canon, record_field_visit, &fc);
  if (!fc.ok || eb.len == n) {
    buf_free(&eb);
    return raw_encode;
  }
  free(raw_encode);
  return eb.data;
}

static int emit_type(buf_t *b, CXType attributed) {
  /* Nullability from the sugared type; everything else from the plain type
   * (spelling, encode and kind checks stay what they were). */
  const char *nul = nullability_json(p_typeNullability(attributed));
  CXType t = strip_attributed(attributed);
  char *spelling = cx_dup(p_getTypeSpelling(t));
  char *encode;
  /* Object typedefs (`CKRecordType`, `NSRunLoopMode`, NS_TYPED_ENUM) are
   * spelled as their class (`NSString *`) so emit can type them; the
   * typedef name itself names no ObjC class. */
  if (p_getCanonicalType != NULL && spelling != NULL &&
      strchr(spelling, '*') == NULL && strchr(spelling, '<') == NULL &&
      strcmp(spelling, "instancetype") != 0 && strcmp(spelling, "id") != 0) {
    CXType can = p_getCanonicalType(t);
    if (can.kind == CXType_ObjCObjectPointer) {
      char *cs = cx_dup(p_getTypeSpelling(can));
      if (cs != NULL && cs[0] != '\0') {
        free(spelling);
        spelling = cs;
      } else {
        free(cs);
      }
    }
  } else if (p_getCanonicalType != NULL && spelling != NULL &&
             strchr(spelling, '<') != NULL && strncmp(spelling, "id<", 3) != 0) {
    /* Lightweight generics with typedef'd arguments
     * (`NSArray<NSURLResourceKey> *`) are spelled with their canonical
     * arguments (`NSArray<NSString *> *`) so emit can type the elements. */
    CXType can = p_getCanonicalType(t);
    if (can.kind == CXType_ObjCObjectPointer) {
      char *cs = cx_dup(p_getTypeSpelling(can));
      if (cs != NULL && strchr(cs, '<') != NULL) {
        free(spelling);
        spelling = cs;
      } else {
        free(cs);
      }
    }
  }
  encode = enrich_record_encode(
      t, enrich_block_encode(t, cx_dup(p_typeObjCEncoding(t))));
  int ok;
  /* With attributed types kept, array parameters (`uuid_t`) are no longer
   * reported decayed: `[16C]` → `^C`, the pointer the callee receives. */
  if (encode && encode[0] == '[') {
    char *p = encode + 1;
    size_t n;
    while (*p >= '0' && *p <= '9') {
      p++;
    }
    n = strlen(p);
    if (n > 0 && p[n - 1] == ']') {
      encode[0] = '^';
      memmove(encode + 1, p, n - 1);
      encode[n] = '\0';
    }
  }
  ok = buf_puts(b, "{\"spelling\":") && buf_json_str(b, spelling) &&
           buf_puts(b, ",\"encode\":") && buf_json_str(b, encode) &&
           buf_puts(b, ",\"nullability\":");
  if (ok) {
    if (nul) {
      ok = buf_json_str(b, nul);
    } else {
      ok = buf_puts(b, "null");
    }
  }
  ok = ok && buf_putc(b, '}');
  free(spelling);
  free(encode);
  return ok;
}

/* usr/include components a package claims as `framework = "usr:<name>"`.
 * Everything else under usr/include (objc/, MacTypes.h, dispatch/, …) stays
 * frameworkless: Foundation owns `NSObject` from objc/NSObject.h and other
 * units rely on libc types being unowned. */
static int usr_include_claimed(const char *seg, size_t n) {
  static const char *const claimed[] = {"os", "compression", "notify", "xpc", "AppleArchive",
                                       "EndpointSecurity", "dns_sd"};
  size_t i;
  for (i = 0; i < sizeof claimed / sizeof claimed[0]; i++) {
    if (strlen(claimed[i]) == n && strncmp(seg, claimed[i], n) == 0) {
      return 1;
    }
  }
  return 0;
}

static void framework_from_path(const char *path, char *out, size_t outlen) {
  const char *hit;
  const char *start;
  size_t n;
  out[0] = '\0';
  if (path == NULL || outlen == 0) {
    return;
  }
  hit = strstr(path, ".framework/");
  if (hit == NULL) {
    hit = strstr(path, ".framework");
    if (hit == NULL || hit[10] != '\0') {
      /* `<sdk>/usr/include/os/log.h` → "usr:os", `usr/include/notify.h` →
       * "usr:notify": libSystem headers a package can claim with
       * `framework = "usr:<name>"`. The `usr:` prefix never names a
       * package directory, so other units still treat them as foreign. */
      const char *inc = strstr(path, "/usr/include/");
      const char *seg;
      const char *end;
      if (inc == NULL) {
        return;
      }
      seg = inc + 13;
      end = strchr(seg, '/');
      if (end == NULL) {
        end = strrchr(seg, '.');
        if (end == NULL) {
          end = seg + strlen(seg);
        }
      }
      n = (size_t)(end - seg);
      if (n == 0 || n + 4 >= outlen || !usr_include_claimed(seg, n)) {
        return;
      }
      memcpy(out, "usr:", 4);
      memcpy(out + 4, seg, n);
      out[n + 4] = '\0';
      return;
    }
  }
  start = hit;
  while (start > path && start[-1] != '/') {
    start--;
  }
  n = (size_t)(hit - start);
  if (n == 0 || n >= outlen) {
    return;
  }
  memcpy(out, start, n);
  out[n] = '\0';
}

static void file_framework_cached(tu_ctx_t *ctx, CXFile file, char *out,
                                  size_t outlen) {
  out[0] = '\0';
  if (file == NULL) {
    return;
  }
  if (ctx != NULL && ctx->fw_cache != NULL) {
    size_t mask = FW_CACHE_CAP - 1;
    size_t idx = ((size_t)(uintptr_t)file >> 4) & mask;
    size_t step;
    for (step = 0; step < 32; step++) {
      fw_cache_slot *slot = &ctx->fw_cache[(idx + step) & mask];
      if (slot->file == file) {
        snprintf(out, outlen, "%s", slot->fw);
        return;
      }
      if (slot->file == NULL) {
        CXString s = p_getFileName(file);
        const char *path = p_getCString(s);
        framework_from_path(path, slot->fw, sizeof slot->fw);
        p_disposeString(s);
        slot->file = file;
        snprintf(out, outlen, "%s", slot->fw);
        return;
      }
    }
  }
  {
    CXString s = p_getFileName(file);
    const char *path = p_getCString(s);
    framework_from_path(path, out, outlen);
    p_disposeString(s);
  }
}

static void cursor_framework(tu_ctx_t *ctx, CXCursor cursor, char *out,
                             size_t outlen) {
  CXSourceLocation loc;
  CXFile file = NULL;
  unsigned line = 0;
  unsigned col = 0;
  unsigned off = 0;
  out[0] = '\0';
  if (p_getCursorLocation == NULL || p_getSpellingLocation == NULL ||
      p_getFileName == NULL) {
    return;
  }
  loc = p_getCursorLocation(cursor);
  p_getSpellingLocation(loc, &file, &line, &col, &off);
  if (file != NULL) {
    file_framework_cached(ctx, file, out, outlen);
  }
  /* A declaration a macro spells out (`CP_OBJECT_DECL(cp_drawable)`, whose
   * body lives in usr/include) belongs where the macro is used. */
  if (out[0] == '\0' && p_getExpansionLocation != NULL) {
    file = NULL;
    p_getExpansionLocation(loc, &file, &line, &col, &off);
    if (file != NULL) {
      file_framework_cached(ctx, file, out, outlen);
    }
  }
}

/* Raw doc comment text of `cursor` (malloc'd), or NULL when libclang has
 * none / lacks `clang_Cursor_getRawCommentText`. Cleaned in MoonBit
 * (`doc.mbt`). */
static char *cursor_doc(CXCursor cursor) {
  char *s;
  if (p_rawComment == NULL) {
    return NULL;
  }
  s = cx_dup(p_rawComment(cursor));
  if (s != NULL && s[0] == '\0') {
    free(s);
    return NULL;
  }
  return s;
}

/* `,"doc":"…"` when `cursor` has a doc comment; nothing otherwise. */
static int emit_doc(buf_t *b, CXCursor cursor) {
  char *doc = cursor_doc(cursor);
  int ok = 1;
  if (doc != NULL) {
    ok = buf_puts(b, ",\"doc\":") && buf_json_str(b, doc);
    free(doc);
  }
  return ok;
}

/* Availability (`API_AVAILABLE` …) of one declaration, per Apple platform:
 * introduced / deprecated version (major*10000 + minor*100 + patch, 0 when
 * absent) and an unavailable flag. Index: AV_PLATFORMS. */
#define AV_N 6
static const char *const AV_PLATFORMS[AV_N] = {"macos",   "ios",
                                                "tvos",    "watchos",
                                                "visionos", "maccatalyst"};
typedef struct {
  int set;
  int intro;
  int dep;
  int unavail;
} av_entry;

static int av_index(const char *p) {
  if (p == NULL) {
    return -1;
  }
  if (strcmp(p, "macos") == 0 || strcmp(p, "macosx") == 0) {
    return 0;
  }
  if (strcmp(p, "ios") == 0) {
    return 1;
  }
  if (strcmp(p, "tvos") == 0) {
    return 2;
  }
  if (strcmp(p, "watchos") == 0) {
    return 3;
  }
  if (strcmp(p, "xros") == 0 || strcmp(p, "visionos") == 0) {
    return 4;
  }
  if (strcmp(p, "maccatalyst") == 0) {
    return 5;
  }
  return -1;
}

/* AV_PLATFORMS index of the translation unit's target (-1: unknown). A
 * declaration clang reports as deprecated for this target is recorded as
 * deprecated here even when the platform attribute lost its `deprecated:`
 * (libclang keeps one availability attribute per platform, so
 * `API_AVAILABLE(ios(16)) API_DEPRECATED(…, ios(16, 27))` reads as just
 * `ios(16)`). Version 1 means "deprecated, version unknown". */
static int g_av_target = -1;

static void av_set_target(const char *triple, int catalyst) {
  g_av_target = -1;
  if (triple == NULL) {
    return;
  }
  if (catalyst || strstr(triple, "macabi") != NULL) {
    g_av_target = 5;
  } else if (strstr(triple, "macos") != NULL) {
    g_av_target = 0;
  } else if (strstr(triple, "xros") != NULL ||
             strstr(triple, "visionos") != NULL) {
    g_av_target = 4;
  } else if (strstr(triple, "tvos") != NULL) {
    g_av_target = 2;
  } else if (strstr(triple, "watchos") != NULL) {
    g_av_target = 3;
  } else if (strstr(triple, "ios") != NULL) {
    g_av_target = 1;
  }
}

static int av_version(CXVersion v) {
  if (v.Major < 0) {
    return 0;
  }
  return v.Major * 10000 + (v.Minor > 0 ? v.Minor : 0) * 100 +
         (v.Subminor > 0 ? v.Subminor : 0);
}

/* Copies the first non-empty deprecation message into `msg`. */
static void av_note_msg(char *msg, size_t cap, const char *s) {
  if (msg == NULL || cap == 0 || msg[0] != '\0' || s == NULL || s[0] == '\0') {
    return;
  }
  snprintf(msg, cap, "%s", s);
}

/* `API_DEPRECATED_WITH_REPLACEMENT("newName", …)`: libclang drops the
 * replacement, so read it from the declaration's tokens into `msg` as
 * "Use newName instead." (only when no message was found). */
static void av_replacement(CXCursor cursor, char *msg, size_t cap) {
  CXTranslationUnit tu;
  CXToken *tokens = NULL;
  unsigned n = 0, i;
  int state = 0;
  if (msg == NULL || cap == 0 || msg[0] != '\0' || p_cursorTU == NULL ||
      p_getCursorExtent == NULL || p_tokenize == NULL ||
      p_disposeTokens == NULL || p_getTokenSpelling == NULL) {
    return;
  }
  tu = p_cursorTU(cursor);
  if (tu == NULL) {
    return;
  }
  p_tokenize(tu, p_getCursorExtent(cursor), &tokens, &n);
  for (i = 0; tokens != NULL && i < n && state < 3; i++) {
    CXString s = p_getTokenSpelling(tu, tokens[i]);
    const char *sp = p_getCString(s);
    size_t sl = sp ? strlen(sp) : 0;
    if (state == 0) {
      if (sl >= 27 && strcmp(sp + sl - 27, "DEPRECATED_WITH_REPLACEMENT") == 0) {
        state = 1;
      }
    } else if (state == 1) {
      state = (strcmp(sp, "(") == 0) ? 2 : 0;
    } else if (sl >= 2 && sp[0] == '"' && sp[sl - 1] == '"') {
      if (sl > 2) {
        snprintf(msg, cap, "Use %.*s instead.", (int)(sl - 2), sp + 1);
      }
      state = 3;
    } else {
      state = 0;
    }
    p_disposeString(s);
  }
  if (tokens != NULL) {
    p_disposeTokens(tu, tokens, n);
  }
}

/* Fills `out` from the declaration's own attributes; returns how many
 * platforms it names. `msg` (optional) receives the first deprecation
 * message; `*always_dep` is set by a platform-less `deprecated` attribute
 * (`DEPRECATED_ATTRIBUTE`, `__deprecated_msg`). */
static int av_collect(CXCursor cursor, av_entry out[AV_N], char *msg,
                      size_t msg_cap, int *always_dep) {
  CXPlatformAvailability avs[16];
  CXString dep_msg;
  int n, i, found = 0, always = 0;
  memset(out, 0, sizeof(av_entry) * AV_N);
  if (always_dep != NULL) {
    *always_dep = 0;
  }
  if (p_platformAvailability == NULL) {
    return 0;
  }
  dep_msg.data = NULL;
  dep_msg.private_flags = 0;
  n = p_platformAvailability(cursor, &always, &dep_msg, NULL, NULL, avs, 16);
  if (always) {
    if (always_dep != NULL) {
      *always_dep = 1;
    }
    av_note_msg(msg, msg_cap, p_getCString(dep_msg));
  }
  if (dep_msg.data != NULL) {
    p_disposeString(dep_msg);
  }
  if (n > 16) {
    n = 16;
  }
  if (g_av_target >= 0 && p_getCursorAvailability != NULL &&
      p_getCursorAvailability(cursor) == CXAvailability_Deprecated) {
    if (!out[g_av_target].set) {
      found++;
    }
    out[g_av_target].set = 1;
    out[g_av_target].dep = 1;
  }
  for (i = 0; i < n; i++) {
    int k = av_index(p_getCString(avs[i].Platform));
    if (k >= 0) {
      if (!out[k].set) {
        found++;
      }
      out[k].set = 1;
      if (av_version(avs[i].Introduced) > out[k].intro) {
        out[k].intro = av_version(avs[i].Introduced);
      }
      if (avs[i].Deprecated.Major >= 0) {
        out[k].dep = av_version(avs[i].Deprecated);
        av_note_msg(msg, msg_cap, p_getCString(avs[i].Message));
      }
      if (avs[i].Unavailable) {
        out[k].unavail = 1;
      }
    }
    if (p_disposePlatformAvailability != NULL) {
      p_disposePlatformAvailability(&avs[i]);
    }
  }
  return found;
}

/* `,"avail":"macos=150000,0,0;ios=…"` — the declaration's availability,
 * with an enclosing category filling platforms the member does not name
 * (and raising `introduced` to the category's): a category adds methods to
 * a class that already exists on older systems. Members of a newer
 * @interface / @protocol keep their own attributes only — without an
 * instance of the newer class they cannot be reached. */
static int emit_avail(buf_t *b, CXCursor cursor) {
  av_entry own[AV_N];
  av_entry parent[AV_N];
  char tmp[64];
  char msg[512];
  int i, any = 0, ok = 1, always = 0, par_always = 0;
  msg[0] = '\0';
  av_collect(cursor, own, msg, sizeof msg, &always);
  if (p_getCursorSemanticParent != NULL) {
    CXCursor par = p_getCursorSemanticParent(cursor);
    int pk = p_getCursorKind(par);
    if (pk == CXCursor_ObjCCategoryDecl) {
      av_collect(par, parent, msg, sizeof msg, &par_always);
      always |= par_always;
      for (i = 0; i < AV_N; i++) {
        if (!parent[i].set) {
          continue;
        }
        if (!own[i].set) {
          own[i] = parent[i];
        } else {
          if (parent[i].intro > own[i].intro) {
            own[i].intro = parent[i].intro;
          }
          if (own[i].dep == 0) {
            own[i].dep = parent[i].dep;
          }
          own[i].unavail |= parent[i].unavail;
        }
      }
    }
  }
  if (msg[0] == '\0') {
    int has_dep = always;
    for (i = 0; i < AV_N; i++) {
      has_dep |= own[i].set && own[i].dep > 0;
    }
    if (has_dep) {
      av_replacement(cursor, msg, sizeof msg);
    }
  }
  for (i = 0; ok && i < AV_N; i++) {
    if (!own[i].set) {
      continue;
    }
    snprintf(tmp, sizeof tmp, "%s%s=%d,%d,%d", any ? ";" : "",
             AV_PLATFORMS[i], own[i].intro, own[i].dep, own[i].unavail);
    ok = (any ? 1 : buf_puts(b, ",\"avail\":\"")) && buf_puts(b, tmp);
    any = 1;
  }
  if (ok && any) {
    ok = buf_putc(b, '"');
  }
  /* `,"depall":1` — a platform-less `deprecated` attribute;
   * `,"depmsg":"…"` — the first deprecation message. */
  if (ok && always) {
    ok = buf_puts(b, ",\"depall\":1");
  }
  if (ok && msg[0] != '\0') {
    ok = buf_puts(b, ",\"depmsg\":") && buf_json_str(b, msg);
  }
  return ok;
}

typedef struct {
  int ns_retained;
  int ns_not_retained;
  int has_unexposed_attr;
} fn_attr_scan_t;

static int visit_fn_attrs(CXCursor c, CXCursor parent, CXClientData data) {
  (void)parent;
  fn_attr_scan_t *st = (fn_attr_scan_t *)data;
  int k = p_getCursorKind(c);
  if (k == CXCursor_NSReturnsRetained) {
    st->ns_retained = 1;
  } else if (k == CXCursor_NSReturnsNotRetained) {
    st->ns_not_retained = 1;
  } else if (k == CXCursor_UnexposedAttr) {
    st->has_unexposed_attr = 1;
  }
  return CXChildVisit_Continue;
}

static int is_c_ident_char(char c) {
  return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
         (c >= '0' && c <= '9') || c == '_';
}

static int slice_contains(const char *s, size_t len, const char *needle) {
  size_t nlen = strlen(needle);
  size_t i;
  if (nlen == 0 || len < nlen) {
    return 0;
  }
  for (i = 0; i + nlen <= len; i++) {
    if (memcmp(s + i, needle, nlen) == 0) {
      return 1;
    }
  }
  return 0;
}

/* Extract CF_RETURNS_RETAINED / NS_RETURNS_RETAINED / CF_RETURNS_NOT_RETAINED
 * / NS_RETURNS_NOT_RETAINED attached to the FunctionDecl itself (never attrs
 * inside parameter declarations such as CV_RETURNS_RETAINED_PARAMETER). */
static void scan_fn_return_attrs(CXCursor cursor, const char *name,
                                 int *out_retained, int *out_not_retained) {
  fn_attr_scan_t st;
  memset(&st, 0, sizeof st);
  p_visitChildren(cursor, visit_fn_attrs, &st);
  *out_retained = st.ns_retained;
  *out_not_retained = st.ns_not_retained;
  if (!st.has_unexposed_attr || p_getCursorPrettyPrinted == NULL ||
      name == NULL || name[0] == '\0') {
    return;
  }
  {
    CXString pps = p_getCursorPrettyPrinted(cursor, NULL);
    const char *pp = p_getCString(pps);
    if (pp != NULL) {
      size_t pplen = strlen(pp);
      size_t nlen = strlen(name);
      const char *param_open = NULL;
      const char *param_close = NULL;
      const char *p = pp;
      while (*p != '\0') {
        const char *hit = strstr(p, name);
        if (hit == NULL) {
          break;
        }
        if ((hit == pp || !is_c_ident_char(hit[-1])) &&
            !is_c_ident_char(hit[nlen])) {
          const char *q = hit + nlen;
          while (*q == ' ' || *q == '\t') {
            q++;
          }
          if (*q == '(') {
            int depth = 1;
            const char *r = q + 1;
            while (*r != '\0' && depth > 0) {
              if (*r == '(') {
                depth++;
              } else if (*r == ')') {
                depth--;
              }
              r++;
            }
            if (depth == 0) {
              param_open = q;
              param_close = r - 1;
              break;
            }
          }
        }
        p = hit + 1;
      }
      if (param_open != NULL && param_close != NULL) {
        size_t pre_len = (size_t)(param_open - pp);
        const char *suf = param_close + 1;
        size_t suf_len = pplen - (size_t)(suf - pp);
        if (slice_contains(pp, pre_len, "cf_returns_retained") ||
            slice_contains(suf, suf_len, "cf_returns_retained") ||
            slice_contains(pp, pre_len, "ns_returns_retained") ||
            slice_contains(suf, suf_len, "ns_returns_retained")) {
          *out_retained = 1;
        }
        if (slice_contains(pp, pre_len, "cf_returns_not_retained") ||
            slice_contains(suf, suf_len, "cf_returns_not_retained") ||
            slice_contains(pp, pre_len, "ns_returns_not_retained") ||
            slice_contains(suf, suf_len, "ns_returns_not_retained")) {
          *out_not_retained = 1;
        }
      }
    }
    p_disposeString(pps);
  }
}

static int emit_function(tu_ctx_t *ctx, buf_t *b, CXCursor cursor) {
  char *name = cx_dup(p_getCursorSpelling(cursor));
  char framework[128];
  CXType ret = p_getCursorResultType(cursor);
  int nargs = p_cursorNumArguments(cursor);
  int i;
  int ok;
  int foreign;
  int ret_retained = 0;
  int ret_not_retained = 0;
  if (name == NULL || name[0] == '\0') {
    free(name);
    return 1;
  }
  cursor_framework(ctx, cursor, framework, sizeof framework);
  foreign = is_foreign_fw(ctx, framework);
  if (!foreign) {
    scan_fn_return_attrs(cursor, name, &ret_retained, &ret_not_retained);
  }
  ok = buf_puts(b, "{\"name\":") && buf_json_str(b, name) &&
       buf_puts(b, ",\"framework\":") && buf_json_str(b, framework) &&
       buf_puts(b, ",\"return\":") && emit_type(b, ret) &&
       buf_puts(b, ",\"args\":[");
  for (i = 0; ok && i < nargs; i++) {
    CXCursor arg = p_cursorArgument(cursor, (unsigned)i);
    char *arg_name = cx_dup(p_getCursorSpelling(arg));
    if (i > 0) {
      ok = buf_putc(b, ',');
    }
    ok = ok && buf_puts(b, "{\"name\":") && buf_json_str(b, arg_name) &&
         buf_puts(b, ",\"type\":") && emit_type(b, p_getCursorType(arg)) &&
         buf_putc(b, '}');
    free(arg_name);
  }
  ok = ok && buf_putc(b, ']');
  if (ret_retained) {
    ok = ok && buf_puts(b, ",\"returns_retained\":true");
  }
  if (ret_not_retained) {
    ok = ok && buf_puts(b, ",\"returns_not_retained\":true");
  }
  ok = ok &&
       (foreign ? 1 : (emit_doc(b, cursor) && emit_avail(b, cursor))) &&
       buf_putc(b, '}');
  free(name);
  return ok;
}

static int emit_method(buf_t *b, CXCursor cursor, int class_method,
                       const char *sel_override, int skip_meta) {
  char *sel = sel_override ? strdup(sel_override)
                           : cx_dup(p_getCursorSpelling(cursor));
  CXType ret = p_getCursorResultType(cursor);
  int nargs = p_cursorNumArguments(cursor);
  int i;
  int ok = buf_puts(b, "{\"kind\":") &&
           buf_puts(b, class_method ? "\"class\"" : "\"instance\"") &&
           buf_puts(b, ",\"selector\":") && buf_json_str(b, sel) &&
           buf_puts(b, ",\"return\":") && emit_type(b, ret) &&
           buf_puts(b, ",\"args\":[");
  for (i = 0; ok && i < nargs; i++) {
    CXCursor arg = p_cursorArgument(cursor, (unsigned)i);
    char *name = cx_dup(p_getCursorSpelling(arg));
    if (i > 0) {
      ok = buf_putc(b, ',');
    }
    ok = ok && buf_puts(b, "{\"name\":") && buf_json_str(b, name) &&
         buf_puts(b, ",\"type\":") && emit_type(b, p_getCursorType(arg)) &&
         buf_putc(b, '}');
    free(name);
  }
  ok = ok && buf_putc(b, ']') &&
       (skip_meta ? 1 : (emit_doc(b, cursor) && emit_avail(b, cursor))) &&
       buf_putc(b, '}');
  free(sel);
  return ok;
}

static class_entry *class_find(tu_ctx_t *ctx, const char *name) {
  if (ctx->class_cap == 0 || ctx->class_slots == NULL) {
    return NULL;
  }
  size_t mask = ctx->class_cap - 1;
  size_t idx = (size_t)str_hash(name) & mask;
  for (;;) {
    class_entry *e = ctx->class_slots[idx];
    if (e == NULL) {
      return NULL;
    }
    if (strcmp(e->name, name) == 0) {
      return e;
    }
    idx = (idx + 1) & mask;
  }
}

static int class_table_grow(tu_ctx_t *ctx) {
  size_t new_cap = ctx->class_cap ? ctx->class_cap * 2 : 1024;
  class_entry **ns = (class_entry **)calloc(new_cap, sizeof(class_entry *));
  if (ns == NULL) {
    return 0;
  }
  size_t mask = new_cap - 1;
  for (size_t i = 0; i < ctx->class_cap; i++) {
    class_entry *e = ctx->class_slots[i];
    if (e != NULL) {
      size_t idx = (size_t)str_hash(e->name) & mask;
      while (ns[idx] != NULL) {
        idx = (idx + 1) & mask;
      }
      ns[idx] = e;
    }
  }
  free(ctx->class_slots);
  ctx->class_slots = ns;
  ctx->class_cap = new_cap;
  return 1;
}

static class_entry *class_add(tu_ctx_t *ctx, const char *name) {
  class_entry *e = class_find(ctx, name);
  if (e) {
    return e;
  }
  if (ctx->class_cap == 0 || (ctx->class_len + 1) * 10 >= ctx->class_cap * 7) {
    if (!class_table_grow(ctx)) {
      return NULL;
    }
  }
  e = (class_entry *)calloc(1, sizeof *e);
  if (e == NULL) {
    return NULL;
  }
  snprintf(e->name, sizeof e->name, "%s", name);
  if (ctx->classes == NULL) {
    ctx->classes = e;
    ctx->classes_tail = e;
  } else {
    ctx->classes_tail->next = e;
    ctx->classes_tail = e;
  }
  {
    size_t mask = ctx->class_cap - 1;
    size_t idx = (size_t)str_hash(e->name) & mask;
    while (ctx->class_slots[idx] != NULL) {
      idx = (idx + 1) & mask;
    }
    ctx->class_slots[idx] = e;
    ctx->class_len++;
  }
  return e;
}

static uint64_t sel_hash(const char *sel, int class_method) {
  return str_hash(sel) ^ (class_method ? 0x9e3779b97f4a7c15ULL : 0ULL);
}

static int class_has_sel(class_entry *e, const char *sel, int class_method) {
  if (e->sel_cap == 0 || e->sels == NULL) {
    return 0;
  }
  size_t mask = e->sel_cap - 1;
  size_t idx = (size_t)sel_hash(sel, class_method) & mask;
  for (;;) {
    sel_slot *s = &e->sels[idx];
    if (s->sel == NULL) {
      return 0;
    }
    if (s->class_method == class_method && strcmp(s->sel, sel) == 0) {
      return 1;
    }
    idx = (idx + 1) & mask;
  }
}

static int class_note_sel(class_entry *e, const char *sel, int class_method) {
  if (e->sel_cap == 0 || (e->sel_len + 1) * 10 >= e->sel_cap * 7) {
    size_t new_cap = e->sel_cap ? e->sel_cap * 2 : 32;
    sel_slot *ns = (sel_slot *)calloc(new_cap, sizeof(sel_slot));
    if (ns == NULL) {
      return 0;
    }
    size_t mask = new_cap - 1;
    for (size_t i = 0; i < e->sel_cap; i++) {
      if (e->sels[i].sel != NULL) {
        size_t idx =
            (size_t)sel_hash(e->sels[i].sel, e->sels[i].class_method) & mask;
        while (ns[idx].sel != NULL) {
          idx = (idx + 1) & mask;
        }
        ns[idx] = e->sels[i];
      }
    }
    free(e->sels);
    e->sels = ns;
    e->sel_cap = new_cap;
  }
  char *dup = strdup(sel);
  if (dup == NULL) {
    return 0;
  }
  size_t mask = e->sel_cap - 1;
  size_t idx = (size_t)sel_hash(dup, class_method) & mask;
  while (e->sels[idx].sel != NULL) {
    idx = (idx + 1) & mask;
  }
  e->sels[idx].sel = dup;
  e->sels[idx].class_method = class_method;
  e->sel_len++;
  return 1;
}

static void class_free_all(class_entry *head) {
  while (head) {
    class_entry *n = head->next;
    for (size_t i = 0; i < head->sel_cap; i++) {
      free(head->sels[i].sel);
    }
    free(head->sels);
    buf_free(&head->methods);
    buf_free(&head->protos);
    buf_free(&head->doc);
    buf_free(&head->avail);
    free(head);
    head = n;
  }
}

/* `NS_UNAVAILABLE` / `API_UNAVAILABLE` on this slice. Kept in the IR as
 * `!<selector>` so emit drops it and does not re-inherit the root class's
 * `+new`; the union keeps the plain selector when any slice has it. */
static int cursor_unavailable(CXCursor cursor) {
  return p_getCursorAvailability != NULL &&
         p_getCursorAvailability(cursor) >= CXAvailability_NotAvailable;
}

static int is_init_family_cstr(const char *sel) {
  if (sel == NULL || strncmp(sel, "init", 4) != 0) {
    return 0;
  }
  return sel[4] == '\0' || sel[4] == ':' || (sel[4] >= 'A' && sel[4] <= 'Z');
}

static int class_add_method(class_entry *e, CXCursor cursor, int class_method,
                            int foreign) {
  char *raw = cx_dup(p_getCursorSpelling(cursor));
  char *sel = raw;
  int ok = 1;
  if (foreign && !class_method && !is_init_family_cstr(raw)) {
    free(raw);
    return 1;
  }
  if (raw != NULL && raw[0] != '\0' && cursor_unavailable(cursor)) {
    size_t n = strlen(raw);
    sel = (char *)malloc(n + 2);
    if (sel == NULL) {
      free(raw);
      return 0;
    }
    sel[0] = '!';
    memcpy(sel + 1, raw, n + 1);
    free(raw);
  }
  if (sel == NULL || sel[0] == '\0' || class_has_sel(e, sel, class_method)) {
    free(sel);
    return 1;
  }
  if (e->nmethods > 0) {
    ok = buf_putc(&e->methods, ',');
  }
  ok = ok && emit_method(&e->methods, cursor, class_method,
                         sel[0] == '!' ? sel : NULL, foreign);
  ok = ok && class_note_sel(e, sel, class_method);
  e->nmethods++;
  free(sel);
  return ok;
}

static void setter_sel_from_name(const char *name, char *out, size_t outlen) {
  size_t n = strlen(name);
  if (n == 0 || outlen < 6) {
    snprintf(out, outlen, "set:");
    return;
  }
  snprintf(out, outlen, "set%c%s:",
           name[0] >= 'a' && name[0] <= 'z' ? (char)(name[0] - 'a' + 'A')
                                            : name[0],
           name + 1);
}

static int class_add_property(class_entry *e, CXCursor cursor, int foreign) {
  unsigned attrs = 0;
  int class_prop = 0;
  if (p_prop_attrs) {
    attrs = p_prop_attrs(cursor, 0);
  }
  class_prop = (attrs & CXObjCPropertyAttr_class) != 0;
  if (foreign && !class_prop) {
    return 1;
  }
  char *spelling = cx_dup(p_getCursorSpelling(cursor));
  char getter[256];
  char setter[256];
  int readonly = (attrs & CXObjCPropertyAttr_readonly) != 0;
  CXType ty = p_getCursorType(cursor);
  int ok = 1;
  if (spelling == NULL || spelling[0] == '\0') {
    free(spelling);
    return 1;
  }
  getter[0] = '\0';
  if (p_prop_getter) {
    char *g = cx_dup(p_prop_getter(cursor));
    if (g && g[0]) {
      snprintf(getter, sizeof getter, "%s", g);
    }
    free(g);
  }
  if (getter[0] == '\0') {
    snprintf(getter, sizeof getter, "%s", spelling);
  }
  if (cursor_unavailable(cursor)) {
    char tmp[256];
    snprintf(tmp, sizeof tmp, "!%s", getter);
    snprintf(getter, sizeof getter, "%s", tmp);
  }
  if (!class_has_sel(e, getter, class_prop)) {
    if (e->nmethods > 0) {
      ok = buf_putc(&e->methods, ',');
    }
    ok = ok && buf_puts(&e->methods, "{\"kind\":") &&
         buf_puts(&e->methods, class_prop ? "\"class\"" : "\"instance\"") &&
         buf_puts(&e->methods, ",\"selector\":") &&
         buf_json_str(&e->methods, getter) &&
         buf_puts(&e->methods, ",\"return\":") && emit_type(&e->methods, ty) &&
         buf_puts(&e->methods, ",\"args\":[]") &&
         (foreign ? 1
                  : (emit_doc(&e->methods, cursor) &&
                     emit_avail(&e->methods, cursor))) &&
         buf_putc(&e->methods, '}');
    ok = ok && class_note_sel(e, getter, class_prop);
    e->nmethods++;
  }
  setter[0] = '\0';
  if (!readonly) {
    if (p_prop_setter) {
      char *s = cx_dup(p_prop_setter(cursor));
      if (s && s[0]) {
        snprintf(setter, sizeof setter, "%s", s);
      }
      free(s);
    }
    if (setter[0] == '\0') {
      setter_sel_from_name(spelling, setter, sizeof setter);
    }
    if (cursor_unavailable(cursor)) {
      char tmp[256];
      snprintf(tmp, sizeof tmp, "!%s", setter);
      snprintf(setter, sizeof setter, "%s", tmp);
    }
    if (!class_has_sel(e, setter, class_prop)) {
      if (e->nmethods > 0) {
        ok = ok && buf_putc(&e->methods, ',');
      }
      ok = ok && buf_puts(&e->methods, "{\"kind\":") &&
           buf_puts(&e->methods, class_prop ? "\"class\"" : "\"instance\"") &&
           buf_puts(&e->methods, ",\"selector\":") &&
           buf_json_str(&e->methods, setter) &&
           buf_puts(&e->methods,
                    ",\"return\":{\"spelling\":\"void\",\"encode\":\"v\","
                    "\"nullability\":null},\"args\":[{\"name\":\"value\","
                    "\"type\":") &&
           emit_type(&e->methods, ty) && buf_puts(&e->methods, "}]") &&
           (foreign ? 1
                    : (emit_doc(&e->methods, cursor) &&
                       emit_avail(&e->methods, cursor))) &&
           buf_putc(&e->methods, '}');
      ok = ok && class_note_sel(e, setter, class_prop);
      e->nmethods++;
    }
  }
  free(spelling);
  return ok;
}

typedef struct {
  class_entry *cls;
  int foreign;
  int ok;
} iface_ctx_t;

static int visit_iface(CXCursor cursor, CXCursor parent,
                       CXClientData client_data) {
  iface_ctx_t *ctx = (iface_ctx_t *)client_data;
  int kind = p_getCursorKind(cursor);
  (void)parent;
  if (kind == CXCursor_ObjCSuperClassRef) {
    char *name = cx_dup(p_getCursorSpelling(cursor));
    if (!ctx->cls->has_super) {
      snprintf(ctx->cls->super_name, sizeof ctx->cls->super_name, "%s", name);
      ctx->cls->has_super = 1;
    }
    free(name);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_ObjCInstanceMethodDecl ||
      kind == CXCursor_ObjCClassMethodDecl) {
    /* Variadic selectors (`arrayWithObjects:`, `stringWithFormat:`) pass
     * their tail on the stack on arm64; a fixed-arity send would read
     * garbage. Skip them (objc2 does too); covers take `Array[T]`. */
    if (p_isVariadic && p_isVariadic(cursor)) {
      return CXChildVisit_Continue;
    }
    ctx->ok = ctx->ok &&
              class_add_method(ctx->cls, cursor,
                               kind == CXCursor_ObjCClassMethodDecl,
                               ctx->foreign);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_ObjCPropertyDecl) {
    ctx->ok = ctx->ok && class_add_property(ctx->cls, cursor, ctx->foreign);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_ObjCProtocolRef) {
    /* `@interface CALayer : NSObject <CAMediaTiming>` (and categories /
     * protocol inheritance): recorded for `as_<protocol>` upcasts. */
    char *name = cx_dup(p_getCursorSpelling(cursor));
    if (name && name[0]) {
      ctx->ok = ctx->ok && buf_puts(&ctx->cls->protos, name) &&
                buf_putc(&ctx->cls->protos, '\n');
    }
    free(name);
    return CXChildVisit_Continue;
  }
  return CXChildVisit_Continue;
}

static int visit_category_class(CXCursor cursor, CXCursor parent,
                                CXClientData client_data) {
  char *name;
  (void)parent;
  if (p_getCursorKind(cursor) != CXCursor_ObjCClassRef) {
    return CXChildVisit_Continue;
  }
  name = cx_dup(p_getCursorSpelling(cursor));
  snprintf((char *)client_data, 256, "%s", name);
  free(name);
  return CXChildVisit_Break;
}

static int const_seen(tu_ctx_t *ctx, const char *name) {
  if (ctx->const_cap == 0 || ctx->const_slots == NULL) {
    return 0;
  }
  size_t mask = ctx->const_cap - 1;
  size_t idx = (size_t)str_hash(name) & mask;
  for (;;) {
    char *s = ctx->const_slots[idx];
    if (s == NULL) {
      return 0;
    }
    if (strcmp(s, name) == 0) {
      return 1;
    }
    idx = (idx + 1) & mask;
  }
}

static int const_note(tu_ctx_t *ctx, const char *name) {
  if (ctx->const_cap == 0 || (ctx->const_len + 1) * 10 >= ctx->const_cap * 7) {
    size_t new_cap = ctx->const_cap ? ctx->const_cap * 2 : 4096;
    char **ns = (char **)calloc(new_cap, sizeof(char *));
    if (ns == NULL) {
      return 0;
    }
    size_t mask = new_cap - 1;
    for (size_t i = 0; i < ctx->const_cap; i++) {
      if (ctx->const_slots[i] != NULL) {
        size_t idx = (size_t)str_hash(ctx->const_slots[i]) & mask;
        while (ns[idx] != NULL) {
          idx = (idx + 1) & mask;
        }
        ns[idx] = ctx->const_slots[i];
      }
    }
    free(ctx->const_slots);
    ctx->const_slots = ns;
    ctx->const_cap = new_cap;
  }
  size_t mask = ctx->const_cap - 1;
  size_t idx = (size_t)str_hash(name) & mask;
  while (ctx->const_slots[idx] != NULL) {
    if (strcmp(ctx->const_slots[idx], name) == 0) {
      return 1;
    }
    idx = (idx + 1) & mask;
  }
  char *dup = strdup(name);
  if (dup == NULL) {
    return 0;
  }
  ctx->const_slots[idx] = dup;
  ctx->const_len++;
  return 1;
}

static void const_free_all(tu_ctx_t *ctx) {
  for (size_t i = 0; i < ctx->const_cap; i++) {
    free(ctx->const_slots[i]);
  }
  free(ctx->const_slots);
  ctx->const_slots = NULL;
  ctx->const_cap = 0;
  ctx->const_len = 0;
}

static void flag_free_all(flag_node *n) {
  while (n) {
    flag_node *next = n->next;
    free(n);
    n = next;
  }
}

static int parse_c_int64(const char *s, long long *out) {
  const char *p;
  char *end;
  if (s == NULL || out == NULL) {
    return 0;
  }
  p = s;
  while (*p == ' ' || *p == '\t' || *p == '(') {
    p++;
  }
  if (*p == '\0') {
    return 0;
  }
  *out = strtoll(p, &end, 0);
  if (end == p) {
    return 0;
  }
  while (*end == 'U' || *end == 'L' || *end == 'u' || *end == 'l' ||
         *end == ' ' || *end == '\t' || *end == ')') {
    end++;
  }
  return *end == '\0';
}

static int parse_c_shift(const char *s, long long *out) {
  char tmp[160];
  char *op;
  long long lhs;
  long long rhs;
  if (s == NULL || out == NULL || strlen(s) >= sizeof tmp) {
    return 0;
  }
  memcpy(tmp, s, strlen(s) + 1);
  op = strstr(tmp, "<<");
  if (op == NULL) {
    return 0;
  }
  *op = '\0';
  if (!parse_c_int64(tmp, &lhs) || !parse_c_int64(op + 2, &rhs)) {
    return 0;
  }
  if (rhs < 0 || rhs >= 63) {
    return 0;
  }
  *out = lhs << (int)rhs;
  return 1;
}

static int parse_macro_int_text(const char *s, long long *out) {
  return parse_c_int64(s, out) || parse_c_shift(s, out);
}

static int macro_int_value(CXTranslationUnit tu, CXCursor cursor,
                           long long *value) {
  CXSourceRange range;
  CXToken *tokens = NULL;
  unsigned n = 0;
  unsigned i;
  char buf[160];
  size_t len = 0;
  if (tu == NULL || p_getCursorExtent == NULL || p_tokenize == NULL ||
      p_disposeTokens == NULL || p_getTokenSpelling == NULL) {
    return 0;
  }
  range = p_getCursorExtent(cursor);
  p_tokenize(tu, range, &tokens, &n);
  if (tokens == NULL || n < 2) {
    if (tokens != NULL) {
      p_disposeTokens(tu, tokens, n);
    }
    return 0;
  }
  buf[0] = '\0';
  for (i = 1; i < n; i++) {
    CXString s = p_getTokenSpelling(tu, tokens[i]);
    const char *sp = p_getCString(s);
    size_t sl = sp ? strlen(sp) : 0;
    if (len + sl >= sizeof buf) {
      p_disposeString(s);
      p_disposeTokens(tu, tokens, n);
      return 0;
    }
    memcpy(buf + len, sp, sl);
    len += sl;
    buf[len] = '\0';
    p_disposeString(s);
  }
  p_disposeTokens(tu, tokens, n);
  return parse_macro_int_text(buf, value);
}

/* Tokens after the first `skip` ones joined into `buf` ("" on failure). */
static int cursor_tokens_text(CXTranslationUnit tu, CXCursor cursor,
                              unsigned skip, char *buf, size_t cap,
                              unsigned *count) {
  CXToken *tokens = NULL;
  unsigned n = 0;
  unsigned i;
  size_t len = 0;
  buf[0] = '\0';
  *count = 0;
  if (tu == NULL || p_getCursorExtent == NULL || p_tokenize == NULL ||
      p_disposeTokens == NULL || p_getTokenSpelling == NULL) {
    return 0;
  }
  p_tokenize(tu, p_getCursorExtent(cursor), &tokens, &n);
  if (tokens == NULL) {
    return 0;
  }
  for (i = skip; i < n; i++) {
    CXString s = p_getTokenSpelling(tu, tokens[i]);
    const char *sp = p_getCString(s);
    size_t sl = sp ? strlen(sp) : 0;
    if (len + sl + 1 >= cap) {
      p_disposeString(s);
      p_disposeTokens(tu, tokens, n);
      return 0;
    }
    if (len > 0) {
      buf[len++] = ' ';
    }
    memcpy(buf + len, sp, sl);
    len += sl;
    buf[len] = '\0';
    p_disposeString(s);
  }
  *count = n > skip ? n - skip : 0;
  p_disposeTokens(tu, tokens, n);
  return 1;
}

/* `#define kIOPSNameKey "Name"`: one plain string-literal token. The
 * contents (no quotes) go to `out`; escapes are refused so the text is the
 * same in C and MoonBit. */
static int macro_string_value(CXTranslationUnit tu, CXCursor cursor,
                              char *out, size_t cap) {
  char buf[512];
  unsigned count = 0;
  size_t n;
  if (!cursor_tokens_text(tu, cursor, 1, buf, sizeof buf, &count) ||
      count != 1) {
    return 0;
  }
  n = strlen(buf);
  if (n < 2 || buf[0] != '"' || buf[n - 1] != '"' || n - 1 > cap) {
    return 0;
  }
  if (memchr(buf + 1, '\\', n - 2) != NULL ||
      memchr(buf + 1, '"', n - 2) != NULL) {
    return 0;
  }
  memcpy(out, buf + 1, n - 2);
  out[n - 2] = '\0';
  return 1;
}

/* `static const CGFloat NSVariableStatusItemLength = -1.0;`: the literal
 * after `=` as a normalized double ("" when it is not a plain number). */
static int static_float_value(CXTranslationUnit tu, CXCursor cursor,
                              char *out, size_t cap) {
  char buf[256];
  unsigned count = 0;
  char *eq;
  char *p;
  char *end;
  double v;
  char lit[128];
  size_t k = 0;
  if (!cursor_tokens_text(tu, cursor, 0, buf, sizeof buf, &count)) {
    return 0;
  }
  eq = strchr(buf, '=');
  if (eq == NULL) {
    return 0;
  }
  /* Drop spaces (`- 1.0` tokenizes as two) and a trailing `;`. */
  for (p = eq + 1; *p && k + 1 < sizeof lit; p++) {
    if (*p != ' ' && *p != ';') {
      lit[k++] = *p;
    }
  }
  lit[k] = '\0';
  if (k == 0) {
    return 0;
  }
  if (k > 1 && (lit[k - 1] == 'f' || lit[k - 1] == 'F')) {
    lit[--k] = '\0';
  }
  v = strtod(lit, &end);
  if (end == lit || *end != '\0') {
    return 0;
  }
  snprintf(out, cap, "%.17g", v);
  if (strchr(out, '.') == NULL && strchr(out, 'e') == NULL &&
      strchr(out, 'n') == NULL && strchr(out, 'i') == NULL &&
      strlen(out) + 2 < cap) {
    strcat(out, ".0");
  }
  return strchr(out, 'n') == NULL && strchr(out, 'i') == NULL;
}

/* `@encode` letter of an enum constant's underlying integer type
 * (`NS_OPTIONS(NSUInteger, …)` → "Q", `enum : uint32_t` → "I"); "" for
 * macros or when libclang lacks the API. LP64: `long` is 64-bit. */
static const char *enum_constant_encode(CXCursor cursor) {
  CXCursor parent;
  CXType t;
  if (p_getCursorSemanticParent == NULL || p_getEnumDeclIntegerType == NULL) {
    return "";
  }
  parent = p_getCursorSemanticParent(cursor);
  t = p_getEnumDeclIntegerType(parent);
  if (p_getCanonicalType != NULL) {
    t = p_getCanonicalType(t);
  }
  switch ((int)t.kind) {
  case 3: return "B";           /* Bool */
  case 4: case 5: return "C";   /* Char_U, UChar */
  case 8: return "S";           /* UShort */
  case 9: return "I";           /* UInt */
  case 10: case 11: return "Q"; /* ULong, ULongLong */
  case 13: case 14: return "c"; /* Char_S, SChar */
  case 16: return "s";          /* Short */
  case 17: return "i";          /* Int */
  case 18: case 19: return "q"; /* Long, LongLong */
  default: return "";
  }
}

/* `NS_OPTIONS` / `CF_OPTIONS` expand to `enum __attribute__((flag_enum))`. */
static int enum_is_flag(CXTranslationUnit tu, CXCursor en) {
  CXToken *tokens = NULL;
  unsigned n = 0, i;
  int found = 0;
  if (tu == NULL || p_getCursorExtent == NULL || p_tokenize == NULL ||
      p_getTokenSpelling == NULL || p_disposeTokens == NULL) {
    return 0;
  }
  p_tokenize(tu, p_getCursorExtent(en), &tokens, &n);
  if (tokens == NULL) {
    return 0;
  }
  for (i = 0; i < n; i++) {
    CXString s = p_getTokenSpelling(tu, tokens[i]);
    const char *sp = p_getCString(s);
    if (sp != NULL &&
        (strcmp(sp, "flag_enum") == 0 || strcmp(sp, "NS_OPTIONS") == 0 ||
         strcmp(sp, "CF_OPTIONS") == 0 || strcmp(sp, "__CF_OPTIONS") == 0)) {
      found = 1;
    }
    p_disposeString(s);
    if (found) {
      break;
    }
  }
  p_disposeTokens(tu, tokens, n);
  return found;
}

/* Typedef or tag name. Empty for `enum { kFoo = 1 }` with no name. */
static void enum_group_name(CXCursor en, char *out, size_t cap) {
  CXString s;
  const char *sp;
  CXType t;
  out[0] = '\0';
  if (cap == 0) {
    return;
  }
  s = p_getCursorSpelling(en);
  sp = p_getCString(s);
  if (sp != NULL && sp[0] != '\0') {
    snprintf(out, cap, "%s", sp);
    p_disposeString(s);
    return;
  }
  p_disposeString(s);
  if (p_getCursorType == NULL || p_getTypeSpelling == NULL) {
    return;
  }
  t = p_getCursorType(en);
  s = p_getTypeSpelling(t);
  sp = p_getCString(s);
  if (sp != NULL && strncmp(sp, "enum ", 5) != 0 && sp[0] != '\0') {
    snprintf(out, cap, "%s", sp);
  }
  p_disposeString(s);
}

static int emit_constant(tu_ctx_t *ctx, buf_t *b, CXCursor cursor,
                         const char *name, long long value, const char *encode,
                         const char *group, int options) {
  char framework[128];
  char num[32];
  cursor_framework(ctx, cursor, framework, sizeof framework);
  snprintf(num, sizeof num, "%lld", value);
  return buf_puts(b, "{\"name\":") && buf_json_str(b, name) &&
         buf_puts(b, ",\"value\":") && buf_json_str(b, num) &&
         buf_puts(b, ",\"framework\":") && buf_json_str(b, framework) &&
         (encode[0] == '\0' ||
          (buf_puts(b, ",\"encode\":") && buf_json_str(b, encode))) &&
         (group == NULL || group[0] == '\0' ||
          (buf_puts(b, ",\"group\":") && buf_json_str(b, group) &&
           buf_puts(b, options ? ",\"options\":true" : ",\"options\":false"))) &&
         emit_doc(b, cursor) && emit_avail(b, cursor) && buf_putc(b, '}');
}

/* String (`encode` "*") or floating (`"d"`) constant: `text` is the
 * value; `value` stays 0. */
static int emit_text_constant(tu_ctx_t *ctx, buf_t *b, CXCursor cursor,
                              const char *name, const char *encode,
                              const char *text) {
  char framework[128];
  cursor_framework(ctx, cursor, framework, sizeof framework);
  return buf_puts(b, "{\"name\":") && buf_json_str(b, name) &&
         buf_puts(b, ",\"value\":\"0\",\"framework\":") &&
         buf_json_str(b, framework) && buf_puts(b, ",\"encode\":") &&
         buf_json_str(b, encode) && buf_puts(b, ",\"text\":") &&
         buf_json_str(b, text) && emit_doc(b, cursor) && emit_avail(b, cursor) && buf_putc(b, '}');
}

static int is_symbol_var_encode(const char *enc) {
  const char *k = enc;
  if (k == NULL) {
    return 0;
  }
  if (k[0] == 'r') {
    k++;
  }
  if (strcmp(k, "@") == 0 || strcmp(k, "d") == 0) {
    return 1;
  }
  /* Integer / float scalars (`kCFStreamErrorDomainHTTP`, `const SInt32`). */
  if (k[0] != '\0' && k[1] == '\0' && strchr("fiIsSqQlLcCB", k[0]) != NULL) {
    return 1;
  }
  if (k[0] == '^' && k[1] == '{') {
    const char *p = k + 2;
    while (*p && *p != '=' && *p != '}') {
      p++;
    }
    if (*p == '=' && p[1] == '}' && p[2] == '\0') {
      return 1;
    }
    if (*p == '}' && p > k + 2 && p[1] == '\0') {
      return 1;
    }
  }
  return 0;
}

/* `extern const unsigned char X[]` / `const char X[N]` (`FSKitVersionString`):
 * encode `[0C]` / `[Nc]`, optionally `r`-prefixed. */
static int is_char_array_encode(const char *enc) {
  const char *k = enc;
  size_t n;
  if (k == NULL) {
    return 0;
  }
  if (k[0] == 'r') {
    k++;
  }
  if (k[0] != '[') {
    return 0;
  }
  k++;
  while (*k >= '0' && *k <= '9') {
    k++;
  }
  n = strlen(k);
  return n == 2 && (k[0] == 'c' || k[0] == 'C') && k[1] == ']';
}

/* `extern const char *const X`: a C-string pointer variable. */
static int is_cstr_ptr_encode(const char *enc) {
  return enc != NULL && strcmp(enc, "r*") == 0;
}

static int emit_var_symbol(tu_ctx_t *ctx, CXCursor cursor, const char *name) {
  char framework[128];
  char sym_key[300];
  CXType ty = strip_attributed(p_getCursorType(cursor));
  char *enc = cx_dup(p_typeObjCEncoding(ty));
  CXType emit_ty = ty;
  CXType canon = p_getCanonicalType != NULL ? p_getCanonicalType(ty) : ty;
  /* libclang reports incomplete arrays decayed (`^C`); the type kind tells
   * the array (the symbol is the bytes) from a `char *` variable. */
  int is_array = canon.kind == 112 /* ConstantArray */ ||
                 canon.kind == 114 /* IncompleteArray */;
  int char_array =
      is_char_array_encode(enc) ||
      (is_array && enc != NULL &&
       (strcmp(enc, "^C") == 0 || strcmp(enc, "^c") == 0 ||
        strcmp(enc, "r^C") == 0 || strcmp(enc, "r^c") == 0));
  int ok;
  if (!is_symbol_var_encode(enc) && !char_array && !is_cstr_ptr_encode(enc)) {
    free(enc);
    return 1;
  }
  if (p_getCanonicalType != NULL &&
      (enc[0] == '@' || (enc[0] == 'r' && enc[1] == '@'))) {
    emit_ty = p_getCanonicalType(ty);
  }
  free(enc);
  cursor_framework(ctx, cursor, framework, sizeof framework);
  int foreign = is_foreign_fw(ctx, framework);
  snprintf(sym_key, sizeof sym_key, "@sym:%s", name);
  ok = 1;
  if (ctx->nfunctions > 0) {
    ok = buf_putc(&ctx->functions, ',');
  }
  ok = ok && buf_puts(&ctx->functions, "{\"name\":") &&
       buf_json_str(&ctx->functions, sym_key) &&
       buf_puts(&ctx->functions, ",\"framework\":") &&
       buf_json_str(&ctx->functions, framework) &&
       buf_puts(&ctx->functions, ",\"return\":") &&
       (char_array
            ? buf_puts(&ctx->functions,
                       "{\"spelling\":\"const char []\",\"encode\":\"[C]\","
                       "\"nullability\":null}")
            : emit_type(&ctx->functions, emit_ty)) &&
       buf_puts(&ctx->functions, ",\"args\":[]") &&
       (foreign ? 1
                : (emit_doc(&ctx->functions, cursor) &&
                   emit_avail(&ctx->functions, cursor))) &&
       buf_putc(&ctx->functions, '}') && const_note(ctx, name);
  if (ok) {
    ctx->nfunctions++;
  }
  return ok;
}

static int is_ref_ident(const char *s) {
  size_t n;
  const char *p;
  if (s == NULL) {
    return 0;
  }
  n = strlen(s);
  if (n <= 3 || strcmp(s + n - 3, "Ref") != 0) {
    return 0;
  }
  for (p = s; *p; p++) {
    if (!((*p >= 'a' && *p <= 'z') || (*p >= 'A' && *p <= 'Z') ||
          (*p >= '0' && *p <= '9') || *p == '_')) {
      return 0;
    }
  }
  return 1;
}

/* `typedef CVImageBufferRef CVPixelBufferRef;`: a pointer typedef whose
 * underlying type is another `…Ref` typedef of a CF-style opaque. Emitted
 * as a pseudo function `@typedef:CVPixelBufferRef` whose return type is
 * the underlying typedef, so the translator can generate subtype upcasts
 * (`CVPixelBuffer::as_cvimagebuffer`). */
static int emit_typedef_alias(tu_ctx_t *ctx, CXCursor cursor) {
  char framework[128];
  char key[300];
  char *name;
  char *target;
  char *enc;
  CXType under;
  int ok = 1;
  if (p_getTypedefUnderlying == NULL) {
    return 1;
  }
  name = cx_dup(p_getCursorSpelling(cursor));
  if (!is_ref_ident(name)) {
    free(name);
    return 1;
  }
  under = p_getTypedefUnderlying(cursor);
  target = cx_dup(p_getTypeSpelling(strip_attributed(under)));
  enc = cx_dup(p_typeObjCEncoding(strip_attributed(under)));
  if (!is_ref_ident(target) || strcmp(name, target) == 0 || enc == NULL ||
      !((enc[0] == '^' && enc[1] == '{') ||
        (enc[0] == 'r' && enc[1] == '^' && enc[2] == '{'))) {
    free(name);
    free(target);
    free(enc);
    return 1;
  }
  snprintf(key, sizeof key, "@typedef:%s", name);
  if (const_seen(ctx, key)) {
    free(name);
    free(target);
    free(enc);
    return 1;
  }
  cursor_framework(ctx, cursor, framework, sizeof framework);
  if (ctx->nfunctions > 0) {
    ok = buf_putc(&ctx->functions, ',');
  }
  ok = ok && buf_puts(&ctx->functions, "{\"name\":") &&
       buf_json_str(&ctx->functions, key) &&
       buf_puts(&ctx->functions, ",\"framework\":") &&
       buf_json_str(&ctx->functions, framework) &&
       buf_puts(&ctx->functions, ",\"return\":") &&
       emit_type(&ctx->functions, strip_attributed(under)) &&
       buf_puts(&ctx->functions, ",\"args\":[]}") && const_note(ctx, key);
  if (ok) {
    ctx->nfunctions++;
  }
  free(name);
  free(target);
  free(enc);
  return ok;
}

/* `typedef struct __SecKey *SecKeyRef;` / `typedef CVImageBufferRef
 * CVPixelBufferRef;` / `typedef struct cp_drawable_s *cp_drawable_t;`: any
 * typedef whose type encodes as a struct pointer. Emitted as a pseudo
 * function `@opaque:<Name>` carrying the declaring framework, so the
 * translator can define the named opaque in the package of the framework
 * that owns it (`SecKey` in Security, `CVPixelBuffer` in CoreVideo). */
static int emit_typedef_opaque(tu_ctx_t *ctx, CXCursor cursor) {
  char framework[128];
  char key[300];
  char *name;
  char *enc;
  CXType under;
  int ok = 1;
  if (p_getTypedefUnderlying == NULL) {
    return 1;
  }
  name = cx_dup(p_getCursorSpelling(cursor));
  if (name == NULL || name[0] == '\0' || name[0] == '_' ||
      strcmp(name, "CFTypeRef") == 0 || strcmp(name, "CFPropertyListRef") == 0 ||
      strlen(name) > 200) {
    free(name);
    return 1;
  }
  under = p_getTypedefUnderlying(cursor);
  enc = cx_dup(p_typeObjCEncoding(strip_attributed(under)));
  /* Struct pointers, plus `void *` handles spelled `…Ref` (`typedef
   * CFTypeRef CMBufferRef;`, `typedef const void *ABRecordRef;`), which the
   * translator names by spelling too. */
  if (enc == NULL ||
      !((enc[0] == '^' && enc[1] == '{') ||
        (enc[0] == 'r' && enc[1] == '^' && enc[2] == '{') ||
        (is_ref_ident(name) && strcmp(enc, "^v") == 0) ||
        (is_ref_ident(name) && strcmp(enc, "r^v") == 0))) {
    free(name);
    free(enc);
    return 1;
  }
  snprintf(key, sizeof key, "@opaque:%s", name);
  if (const_seen(ctx, key)) {
    free(name);
    free(enc);
    return 1;
  }
  cursor_framework(ctx, cursor, framework, sizeof framework);
  if (ctx->nfunctions > 0) {
    ok = buf_putc(&ctx->functions, ',');
  }
  ok = ok && buf_puts(&ctx->functions, "{\"name\":") &&
       buf_json_str(&ctx->functions, key) &&
       buf_puts(&ctx->functions, ",\"framework\":") &&
       buf_json_str(&ctx->functions, framework) &&
       buf_puts(&ctx->functions, ",\"return\":") &&
       emit_type(&ctx->functions, strip_attributed(under)) &&
       buf_puts(&ctx->functions, ",\"args\":[]}") && const_note(ctx, key);
  if (ok) {
    ctx->nfunctions++;
  }
  free(name);
  free(enc);
  return ok;
}

static int visit_tu(CXCursor cursor, CXCursor parent, CXClientData client_data) {
  tu_ctx_t *ctx = (tu_ctx_t *)client_data;
  int kind = p_getCursorKind(cursor);
  (void)parent;
  if (kind == CXCursor_MacroDefinition) {
    char *name = cx_dup(p_getCursorSpelling(cursor));
    char framework[128];
    long long value = 0;
    unsigned from_main = 0;
    if (name == NULL || name[0] == '\0' ||
        (name[0] == '_' && name[1] == '_') || const_seen(ctx, name) ||
        (p_isMacroFunctionLike && p_isMacroFunctionLike(cursor))) {
      free(name);
      return CXChildVisit_Continue;
    }
    cursor_framework(ctx, cursor, framework, sizeof framework);
    if (is_foreign_fw(ctx, framework)) {
      ctx->ok = ctx->ok && const_note(ctx, name);
      free(name);
      return CXChildVisit_Continue;
    }
    if (p_isFromMainFile) {
      from_main = p_isFromMainFile(p_getCursorLocation(cursor));
    }
    if (framework[0] == '\0' && !from_main) {
      free(name);
      return CXChildVisit_Continue;
    }
    if (!macro_int_value(ctx->tu, cursor, &value)) {
      char text[400];
      if (macro_string_value(ctx->tu, cursor, text, sizeof text)) {
        if (ctx->nconstants > 0) {
          ctx->ok = ctx->ok && buf_putc(&ctx->constants, ',');
        }
        ctx->ok = ctx->ok &&
                  emit_text_constant(ctx, &ctx->constants, cursor, name, "*",
                                     text) &&
                  const_note(ctx, name);
        ctx->nconstants++;
      }
      free(name);
      return CXChildVisit_Continue;
    }
    if (ctx->nconstants > 0) {
      ctx->ok = ctx->ok && buf_putc(&ctx->constants, ',');
    }
    ctx->ok = ctx->ok &&
              emit_constant(ctx, &ctx->constants, cursor, name, value, "", "",
                            0) &&
              const_note(ctx, name);
    ctx->nconstants++;
    free(name);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_EnumConstantDecl) {
    char *name = cx_dup(p_getCursorSpelling(cursor));
    char framework[128];
    long long value;
    if (name == NULL || name[0] == '\0' ||
        (name[0] == '_' && name[1] == '_') || const_seen(ctx, name)) {
      free(name);
      return CXChildVisit_Continue;
    }
    cursor_framework(ctx, cursor, framework, sizeof framework);
    if (is_foreign_fw(ctx, framework)) {
      ctx->ok = ctx->ok && const_note(ctx, name);
      free(name);
      return CXChildVisit_Continue;
    }
    value = p_getEnumConstantDeclValue(cursor);
    {
      CXCursor ep = p_getCursorSemanticParent != NULL
                        ? p_getCursorSemanticParent(cursor)
                        : cursor;
      const char *group;
      int options;
      const char *enc;
      if (ctx->has_enum_parent &&
          memcmp(&ep, &ctx->last_enum_parent, sizeof(CXCursor)) == 0) {
        group = ctx->last_enum_group;
        options = ctx->last_enum_options;
        enc = ctx->last_enum_enc;
      } else {
        enum_group_name(ep, ctx->last_enum_group, sizeof ctx->last_enum_group);
        options = enum_is_flag(ctx->tu, ep);
        /* `flag_enum` sits on the forward declaration, not the definition. */
        if (!options && p_getCanonicalCursor != NULL) {
          options = enum_is_flag(ctx->tu, p_getCanonicalCursor(ep));
        }
        if (!options && ctx->last_enum_group[0] != '\0') {
          flag_node *fn;
          for (fn = ctx->flag_enums; fn != NULL; fn = fn->next) {
            if (strcmp(fn->name, ctx->last_enum_group) == 0) {
              options = 1;
              break;
            }
          }
        }
        ctx->last_enum_parent = ep;
        ctx->last_enum_options = options;
        ctx->last_enum_enc = enum_constant_encode(cursor);
        ctx->has_enum_parent = 1;
        group = ctx->last_enum_group;
        enc = ctx->last_enum_enc;
      }
      if (ctx->nconstants > 0) {
        ctx->ok = ctx->ok && buf_putc(&ctx->constants, ',');
      }
      ctx->ok = ctx->ok &&
                emit_constant(ctx, &ctx->constants, cursor, name, value, enc,
                              group, options) &&
                const_note(ctx, name);
    }
    ctx->nconstants++;
    free(name);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_FunctionDecl) {
    char *name = cx_dup(p_getCursorSpelling(cursor));
    unsigned linkage;
    if ((p_isFunctionInlined && p_isFunctionInlined(cursor)) ||
        (p_isVariadic && p_isVariadic(cursor)) ||
        (ctx->filter_unavailable && p_getCursorAvailability &&
         p_getCursorAvailability(cursor) >= CXAvailability_NotAvailable)) {
      free(name);
      return CXChildVisit_Continue;
    }
    linkage = p_getCursorLinkage ? p_getCursorLinkage(cursor)
                                 : CXLinkage_External;
    if (linkage != CXLinkage_External &&
        linkage != CXLinkage_UniqueExternal) {
      free(name);
      return CXChildVisit_Continue;
    }
    if (name && name[0] && !(name[0] == '_' && name[1] == '_')) {
      if (ctx->nfunctions > 0) {
        ctx->ok = ctx->ok && buf_putc(&ctx->functions, ',');
      }
      ctx->ok = ctx->ok && emit_function(ctx, &ctx->functions, cursor);
      ctx->nfunctions++;
    }
    free(name);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_TypedefDecl) {
    /* `flag_enum` is on this typedef, not on the later enum definition. */
    char tdfw[128];
    cursor_framework(ctx, cursor, tdfw, sizeof tdfw);
    if (!is_foreign_fw(ctx, tdfw) && enum_is_flag(ctx->tu, cursor)) {
      char *tn = cx_dup(p_getCursorSpelling(cursor));
      if (tn != NULL && tn[0] != '\0') {
        flag_node *fn = (flag_node *)calloc(1, sizeof *fn);
        if (fn != NULL) {
          snprintf(fn->name, sizeof fn->name, "%s", tn);
          fn->next = ctx->flag_enums;
          ctx->flag_enums = fn;
        }
      }
      free(tn);
    }
    /* Recurse: inline `typedef enum { … } T;` constants are children. */
    ctx->ok = ctx->ok && emit_typedef_alias(ctx, cursor);
    ctx->ok = ctx->ok && emit_typedef_opaque(ctx, cursor);
    return CXChildVisit_Recurse;
  }
  if (kind == CXCursor_VarDecl) {
    if (ctx->filter_unavailable && p_getCursorAvailability &&
        p_getCursorAvailability(cursor) >= CXAvailability_NotAvailable) {
      return CXChildVisit_Continue;
    }
    char *name = cx_dup(p_getCursorSpelling(cursor));
    unsigned linkage = p_getCursorLinkage ? p_getCursorLinkage(cursor)
                                          : CXLinkage_External;
    int sc = p_getStorageClass ? p_getStorageClass(cursor) : CX_SC_Extern;
    if (sc == CX_SC_Static && name != NULL && name[0] != '\0' &&
        name[0] != '_' && !const_seen(ctx, name) && p_getCursorType != NULL &&
        p_getCanonicalType != NULL) {
      /* Header `static const CGFloat X = -1.0;` has no symbol to bind;
       * publish the literal. */
      char framework[128];
      cursor_framework(ctx, cursor, framework, sizeof framework);
      if (is_foreign_fw(ctx, framework)) {
        ctx->ok = ctx->ok && const_note(ctx, name);
        free(name);
        return CXChildVisit_Continue;
      }
      CXType t = p_getCanonicalType(p_getCursorType(cursor));
      char text[64];
      unsigned in_main =
          p_isFromMainFile ? p_isFromMainFile(p_getCursorLocation(cursor)) : 0;
      if ((t.kind == 21 || t.kind == 22) && (framework[0] != '\0' || in_main) &&
          static_float_value(ctx->tu, cursor, text, sizeof text)) {
        if (ctx->nconstants > 0) {
          ctx->ok = ctx->ok && buf_putc(&ctx->constants, ',');
        }
        ctx->ok = ctx->ok &&
                  emit_text_constant(ctx, &ctx->constants, cursor, name, "d",
                                     text) &&
                  const_note(ctx, name);
        ctx->nconstants++;
      }
      free(name);
      return CXChildVisit_Continue;
    }
    if (name == NULL || name[0] == '\0' || name[0] == '_' ||
        const_seen(ctx, name) ||
        (linkage != CXLinkage_External &&
         linkage != CXLinkage_UniqueExternal) ||
        sc != CX_SC_Extern) {
      free(name);
      return CXChildVisit_Continue;
    }
    ctx->ok = ctx->ok && emit_var_symbol(ctx, cursor, name);
    free(name);
    return CXChildVisit_Continue;
  }
  if (kind == CXCursor_ObjCInterfaceDecl || kind == CXCursor_ObjCProtocolDecl ||
      kind == CXCursor_ObjCCategoryDecl) {
    char *name = cx_dup(p_getCursorSpelling(cursor));
    class_entry *cls;
    iface_ctx_t iface;
    char owner[256];
    int foreign_cls;
    owner[0] = '\0';
    if (kind == CXCursor_ObjCCategoryDecl) {
      class_entry *base;
      char catfw[128];
      p_visitChildren(cursor, visit_category_class, owner);
      if (owner[0] == '\0') {
        free(name);
        return CXChildVisit_Continue;
      }
      /* A category declared in another framework than its class
       * (`NSUserActivity (AppClip)` in AppClip.framework) gets its own
       * entry `Owner(Framework)` with that framework, so the declaring
       * package emits it (as free functions on the foreign type) instead
       * of the framework filter dropping it with the owner. */
      base = class_find(ctx, owner);
      cursor_framework(ctx, cursor, catfw, sizeof catfw);
      if (base != NULL && base->framework[0] != '\0' && catfw[0] != '\0' &&
          strcmp(base->framework, catfw) != 0 &&
          strlen(owner) + strlen(catfw) + 3 < sizeof owner) {
        size_t ol = strlen(owner);
        snprintf(owner + ol, sizeof owner - ol, "(%s)", catfw);
      }
    } else {
      snprintf(owner, sizeof owner, "%s", name);
    }
    cls = class_add(ctx, owner);
    if (cls == NULL) {
      ctx->ok = 0;
      free(name);
      return CXChildVisit_Continue;
    }
    if (kind == CXCursor_ObjCInterfaceDecl ||
        kind == CXCursor_ObjCProtocolDecl) {
      cursor_framework(ctx, cursor, cls->framework, sizeof cls->framework);
      foreign_cls = is_foreign_fw(ctx, cls->framework);
      if (!foreign_cls && cls->avail.len == 0) {
        ctx->ok = ctx->ok && emit_avail(&cls->avail, cursor);
      }
      if (!foreign_cls && cls->doc.len == 0) {
        char *doc = cursor_doc(cursor);
        if (doc != NULL) {
          ctx->ok = ctx->ok && buf_puts(&cls->doc, doc);
          free(doc);
        }
      }
    } else {
      if (cls->framework[0] == '\0') {
        cursor_framework(ctx, cursor, cls->framework, sizeof cls->framework);
      }
      foreign_cls = is_foreign_fw(ctx, cls->framework);
    }
    iface.cls = cls;
    iface.foreign = foreign_cls;
    iface.ok = 1;
    p_visitChildren(cursor, visit_iface, &iface);
    ctx->ok = ctx->ok && iface.ok;
    free(name);
    return CXChildVisit_Continue;
  }
  return CXChildVisit_Recurse;
}

static char *read_file(const char *path, size_t *len_out) {
  FILE *f;
  long sz;
  char *buf;
  f = fopen(path, "rb");
  if (f == NULL) {
    return NULL;
  }
  if (fseek(f, 0, SEEK_END) != 0) {
    fclose(f);
    return NULL;
  }
  sz = ftell(f);
  if (sz < 0) {
    fclose(f);
    return NULL;
  }
  if (fseek(f, 0, SEEK_SET) != 0) {
    fclose(f);
    return NULL;
  }
  buf = (char *)malloc((size_t)sz + 1);
  if (buf == NULL) {
    fclose(f);
    return NULL;
  }
  if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) {
    free(buf);
    fclose(f);
    return NULL;
  }
  buf[sz] = '\0';
  fclose(f);
  if (len_out) {
    *len_out = (size_t)sz;
  }
  return buf;
}

moonbit_string_t objc2_read_utf8_file(moonbit_string_t path) {
  char *fname = mbt_string_to_utf8(path, NULL);
  size_t n = 0;
  char *buf;
  moonbit_string_t result;
  if (fname == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  buf = read_file(fname, &n);
  free(fname);
  if (buf == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  result = utf8_to_mbt_string(buf, n);
  free(buf);
  return result;
}

/// 1 if path exists as a regular non-empty file (no read of contents).
int32_t objc2_file_exists_nonempty(moonbit_string_t path) {
  char *fname = mbt_string_to_utf8(path, NULL);
  struct stat st;
  int32_t ok;
  if (fname == NULL || fname[0] == '\0') {
    free(fname);
    return 0;
  }
  ok = (stat(fname, &st) == 0 && S_ISREG(st.st_mode) && st.st_size > 0) ? 1
                                                                        : 0;
  free(fname);
  return ok;
}

int64_t objc2_file_size(moonbit_string_t path) {
  char *fname = mbt_string_to_utf8(path, NULL);
  struct stat st;
  int64_t sz = 0;
  if (fname != NULL && fname[0] != '\0' && stat(fname, &st) == 0 &&
      S_ISREG(st.st_mode)) {
    sz = (int64_t)st.st_size;
  }
  free(fname);
  return sz;
}

/// Fast streaming FNV-1a 64-bit digest + byte size ("<size>:<hex>"), or "" if missing.
moonbit_string_t objc2_file_fnv1a(moonbit_string_t path) {
  char *fname = mbt_string_to_utf8(path, NULL);
  FILE *f;
  unsigned char chunk[65536];
  size_t got;
  uint64_t total = 0;
  uint64_t h = 14695981039346656037ULL;
  char out[64];
  int out_len;
  if (fname == NULL || fname[0] == '\0') {
    free(fname);
    return utf8_to_mbt_string("", 0);
  }
  f = fopen(fname, "rb");
  free(fname);
  if (f == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  while ((got = fread(chunk, 1, sizeof chunk, f)) > 0) {
    size_t i;
    total += (uint64_t)got;
    for (i = 0; i < got; i++) {
      h ^= (uint64_t)chunk[i];
      h *= 1099511628211ULL;
    }
  }
  fclose(f);
  out_len = snprintf(out, sizeof out, "%llu:%016llx",
                     (unsigned long long)total, (unsigned long long)h);
  if (out_len < 0) out_len = 0;
  return utf8_to_mbt_string(out, (size_t)out_len);
}

static int mkdir_parents(const char *path) {
  char *buf;
  char *p;
  if (path == NULL || path[0] == '\0') {
    return 0;
  }
  buf = strdup(path);
  if (buf == NULL) {
    return 0;
  }
  for (p = buf + 1; *p; p++) {
    if (*p == '/') {
      *p = '\0';
      if (mkdir(buf, 0755) != 0 && errno != EEXIST) {
        free(buf);
        return 0;
      }
      *p = '/';
    }
  }
  free(buf);
  return 1;
}

int32_t objc2_write_utf8_file(moonbit_string_t path,
                              moonbit_string_t contents) {
  char *fname = NULL;
  char *data = NULL;
  size_t n = 0;
  char tmp[4096];
  FILE *f;
  int ntmp;
  int32_t rc = 1;

  fname = mbt_string_to_utf8(path, NULL);
  data = mbt_string_to_utf8(contents, &n);
  if (fname == NULL || data == NULL || fname[0] == '\0') {
    goto done;
  }
  if (!mkdir_parents(fname)) {
    goto done;
  }
  {
    struct stat st;
    if (stat(fname, &st) == 0 && S_ISREG(st.st_mode) &&
        (size_t)st.st_size == n) {
      if (n == 0) {
        rc = 0;
        goto done;
      }
      size_t cur_n = 0;
      char *cur = read_file(fname, &cur_n);
      if (cur != NULL) {
        int same = (cur_n == n && memcmp(cur, data, n) == 0);
        free(cur);
        if (same) {
          rc = 0;
          goto done;
        }
      }
    }
  }
  ntmp = snprintf(tmp, sizeof tmp, "%s.tmp.%d", fname, (int)getpid());
  if (ntmp < 0 || (size_t)ntmp >= sizeof tmp) {
    goto done;
  }
  f = fopen(tmp, "wb");
  if (f == NULL) {
    goto done;
  }
  if (n > 0 && fwrite(data, 1, n, f) != n) {
    fclose(f);
    unlink(tmp);
    goto done;
  }
  if (fflush(f) != 0) {
    fclose(f);
    unlink(tmp);
    goto done;
  }
  /* No fsync: generate writes thousands of files; durability is the
   * rename + eventual process exit. Set OBJC2_FSYNC=1 to force. */
  if (getenv("OBJC2_FSYNC") != NULL && fsync(fileno(f)) != 0) {
    fclose(f);
    unlink(tmp);
    goto done;
  }
  if (fclose(f) != 0) {
    unlink(tmp);
    goto done;
  }
  if (rename(tmp, fname) != 0) {
    unlink(tmp);
    goto done;
  }
  rc = 0;

done:
  free(fname);
  free(data);
  return rc;
}

int32_t objc2_ensure_symlink(moonbit_string_t link_path,
                             moonbit_string_t target) {
  char *lpath = mbt_string_to_utf8(link_path, NULL);
  char *tpath = mbt_string_to_utf8(target, NULL);
  int32_t rc = 1;
  struct stat st;

  if (lpath == NULL || tpath == NULL || lpath[0] == '\0' || tpath[0] == '\0') {
    goto done;
  }
  if (lstat(lpath, &st) == 0) {
    if (S_ISLNK(st.st_mode)) {
      char cur[4096];
      ssize_t n = readlink(lpath, cur, sizeof(cur) - 1);
      if (n >= 0 && (size_t)n < sizeof(cur)) {
        cur[n] = '\0';
        if (strcmp(cur, tpath) == 0) {
          rc = 0;
          goto done;
        }
      }
    }
    if (unlink(lpath) != 0) {
      goto done;
    }
  }
  if (!mkdir_parents(lpath)) {
    goto done;
  }
  if (symlink(tpath, lpath) != 0) {
    goto done;
  }
  rc = 0;

done:
  free(lpath);
  free(tpath);
  return rc;
}

moonbit_bytes_t objc2_read_bytes_file(moonbit_string_t path) {
  char *fname = mbt_string_to_utf8(path, NULL);
  size_t n = 0;
  char *buf;
  moonbit_bytes_t result;
  if (fname == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  buf = read_file(fname, &n);
  free(fname);
  if (buf == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  if (n > (size_t)INT32_MAX) {
    n = (size_t)INT32_MAX;
  }
  result = moonbit_make_bytes_raw((int32_t)n);
  if (n > 0 && result != NULL) {
    memcpy(result, buf, n);
  }
  free(buf);
  return result != NULL ? result : moonbit_make_bytes_raw(0);
}

int32_t objc2_write_bytes_file(moonbit_string_t path, moonbit_bytes_t contents) {
  char *fname = NULL;
  char tmp[4096];
  FILE *f;
  int ntmp;
  int32_t rc = 1;
  int32_t n;

  fname = mbt_string_to_utf8(path, NULL);
  if (fname == NULL || fname[0] == '\0') {
    goto done_bytes;
  }
  if (!mkdir_parents(fname)) {
    goto done_bytes;
  }
  ntmp = snprintf(tmp, sizeof tmp, "%s.tmp", fname);
  if (ntmp < 0 || (size_t)ntmp >= sizeof tmp) {
    goto done_bytes;
  }
  f = fopen(tmp, "wb");
  if (f == NULL) {
    goto done_bytes;
  }
  n = contents == NULL ? 0 : (int32_t)Moonbit_array_length(contents);
  if (n > 0 && fwrite(contents, 1, (size_t)n, f) != (size_t)n) {
    fclose(f);
    unlink(tmp);
    goto done_bytes;
  }
  if (fflush(f) != 0) {
    fclose(f);
    unlink(tmp);
    goto done_bytes;
  }
  if (getenv("OBJC2_FSYNC") != NULL && fsync(fileno(f)) != 0) {
    fclose(f);
    unlink(tmp);
    goto done_bytes;
  }
  if (fclose(f) != 0) {
    unlink(tmp);
    goto done_bytes;
  }
  if (rename(tmp, fname) != 0) {
    unlink(tmp);
    goto done_bytes;
  }
  rc = 0;
done_bytes:
  free(fname);
  return rc;
}

typedef struct {
  char sdk_name[64];
  char path[1024];
  int resolved;
} sdk_cache_entry_t;

static sdk_cache_entry_t g_sdk_cache[12];
static int g_sdk_cache_len = 0;

static int valid_sdk_token(const char *s) {
  const char *p;
  if (s == NULL || s[0] == '\0') {
    return 0;
  }
  for (p = s; *p; p++) {
    char c = *p;
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
          (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.')) {
      return 0;
    }
  }
  return 1;
}

static const char *canonicalize_sdk_path(const char *raw) {
  static char resolved_slots[16][4096];
  static int slot_idx = 0;
  char *rp;
  const char *src;
  int i;
  if (raw == NULL || raw[0] == '\0') {
    return NULL;
  }
  rp = realpath(raw, NULL);
  src = rp != NULL ? rp : raw;
  for (i = 0; i < slot_idx; i++) {
    if (strcmp(resolved_slots[i], src) == 0) {
      free(rp);
      return resolved_slots[i];
    }
  }
  if (slot_idx < 16) {
    snprintf(resolved_slots[slot_idx], sizeof resolved_slots[slot_idx], "%s", src);
    free(rp);
    return resolved_slots[slot_idx++];
  }
  free(rp);
  return raw;
}

static const char *find_sdkroot_for(const char *sdk_name) {
  const char *want = (sdk_name && sdk_name[0] != '\0') ? sdk_name : "macosx";
  const char *env;
  char cmd[256];
  FILE *f;
  size_t n;
  int i;

  env = getenv("OBJC2_SDKROOT");
  if (env && env[0] != '\0') {
    return canonicalize_sdk_path(env);
  }
  if (strcmp(want, "macosx") == 0) {
    env = getenv("SDKROOT");
    if (env && env[0] != '\0') {
      return canonicalize_sdk_path(env);
    }
  }
  if (!valid_sdk_token(want)) {
    return NULL;
  }
  for (i = 0; i < g_sdk_cache_len; i++) {
    if (strcmp(g_sdk_cache[i].sdk_name, want) == 0) {
      return g_sdk_cache[i].resolved && g_sdk_cache[i].path[0] != '\0'
                 ? g_sdk_cache[i].path
                 : NULL;
    }
  }
  if (access("/usr/bin/xcrun", X_OK) != 0) {
    return NULL;
  }
  if (snprintf(cmd, sizeof cmd,
               "/usr/bin/xcrun --sdk %s --show-sdk-path 2>/dev/null",
               want) >= (int)sizeof cmd) {
    return NULL;
  }
  if (g_sdk_cache_len >= (int)(sizeof(g_sdk_cache) / sizeof(g_sdk_cache[0]))) {
    return NULL;
  }
  i = g_sdk_cache_len++;
  snprintf(g_sdk_cache[i].sdk_name, sizeof g_sdk_cache[i].sdk_name, "%s", want);
  g_sdk_cache[i].path[0] = '\0';
  g_sdk_cache[i].resolved = 1;

  f = popen(cmd, "r");
  if (f == NULL) {
    return NULL;
  }
  if (fgets(g_sdk_cache[i].path, (int)sizeof g_sdk_cache[i].path, f) == NULL) {
    pclose(f);
    g_sdk_cache[i].path[0] = '\0';
    return NULL;
  }
  pclose(f);
  n = strlen(g_sdk_cache[i].path);
  while (n > 0 && (g_sdk_cache[i].path[n - 1] == '\n' ||
                   g_sdk_cache[i].path[n - 1] == '\r')) {
    g_sdk_cache[i].path[--n] = '\0';
  }
  if (n > 0) {
    char *rp = realpath(g_sdk_cache[i].path, NULL);
    if (rp != NULL) {
      snprintf(g_sdk_cache[i].path, sizeof g_sdk_cache[i].path, "%s", rp);
      free(rp);
    }
    return g_sdk_cache[i].path;
  }
  return NULL;
}

static const char *host_arch_cstr(void) {
#if defined(__x86_64__)
  return "x86_64";
#else
  return "arm64";
#endif
}

moonbit_string_t objc2_host_arch(void) {
  const char *arch = host_arch_cstr();
  return utf8_to_mbt_string(arch, strlen(arch));
}

moonbit_string_t objc2_sdk_root(void) {
  const char *sdk = find_sdkroot_for("macosx");
  if (sdk == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  return utf8_to_mbt_string(sdk, strlen(sdk));
}

moonbit_string_t objc2_sdk_root_for(moonbit_string_t sdk_name) {
  char *name = mbt_string_to_utf8(sdk_name, NULL);
  const char *sdk;
  if (name == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  sdk = find_sdkroot_for(name);
  free(name);
  if (sdk == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  return utf8_to_mbt_string(sdk, strlen(sdk));
}

static int framework_dir_has_binary(const char *fw_base, const char *fw) {
  char path[2048];
  struct stat st;
  if (snprintf(path, sizeof path, "%s/%s.framework/%s.tbd", fw_base, fw, fw) <
          (int)sizeof path &&
      stat(path, &st) == 0) {
    return 1;
  }
  if (snprintf(path, sizeof path, "%s/%s.framework/Versions/Current/%s.tbd",
               fw_base, fw, fw) < (int)sizeof path &&
      stat(path, &st) == 0) {
    return 1;
  }
  if (snprintf(path, sizeof path, "%s/%s.framework/%s", fw_base, fw, fw) <
          (int)sizeof path &&
      stat(path, &st) == 0 && S_ISREG(st.st_mode)) {
    return 1;
  }
  return 0;
}

static int resolve_dev_frameworks_dir(const char *sdk, char *out,
                                      size_t out_sz) {
  char rel[2048];
  char *rp;
  struct stat st;
  if (sdk == NULL || sdk[0] == '\0') {
    return 0;
  }
  if (snprintf(rel, sizeof rel, "%s/../../Library/Frameworks", sdk) >=
      (int)sizeof rel) {
    return 0;
  }
  rp = realpath(rel, NULL);
  if (rp == NULL) {
    return 0;
  }
  if (stat(rp, &st) != 0 || !S_ISDIR(st.st_mode) || strlen(rp) >= out_sz) {
    free(rp);
    return 0;
  }
  snprintf(out, out_sz, "%s", rp);
  free(rp);
  return 1;
}

moonbit_string_t objc2_sdk_dev_frameworks_dir(moonbit_string_t sdk_root) {
  char *sdk = mbt_string_to_utf8(sdk_root, NULL);
  char dev_fw[1024];
  if (sdk == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  if (!resolve_dev_frameworks_dir(sdk, dev_fw, sizeof dev_fw)) {
    free(sdk);
    return utf8_to_mbt_string("", 0);
  }
  free(sdk);
  return utf8_to_mbt_string(dev_fw, strlen(dev_fw));
}

/*
 * Check whether `<framework>.framework` is linkable in `sdk_root`:
 *   0 = absent or header-only (e.g. CoreAudioTypes, AppKit on iOS, UIKit on macOS)
 *   1 = System/Library/Frameworks/<framework>.framework
 *   2 = <Platform>/Developer/Library/Frameworks/<framework>.framework (XCTest)
 *   3 = System/iOSSupport/System/Library/Frameworks/<framework>.framework (Mac Catalyst)
 */
int32_t objc2_sdk_framework_link_kind(moonbit_string_t sdk_root,
                                      moonbit_string_t framework,
                                      int32_t catalyst) {
  char *sdk = mbt_string_to_utf8(sdk_root, NULL);
  char *fw = mbt_string_to_utf8(framework, NULL);
  char base[2048];
  int32_t kind = 0;
  if (sdk == NULL || fw == NULL || sdk[0] == '\0' || fw[0] == '\0') {
    free(sdk);
    free(fw);
    return 0;
  }
  if (catalyst != 0 &&
      snprintf(base, sizeof base,
               "%s/System/iOSSupport/System/Library/Frameworks",
               sdk) < (int)sizeof base &&
      framework_dir_has_binary(base, fw)) {
    kind = 3;
  } else if (snprintf(base, sizeof base, "%s/System/Library/Frameworks", sdk) <
                 (int)sizeof base &&
             framework_dir_has_binary(base, fw)) {
    kind = 1;
  } else if (resolve_dev_frameworks_dir(sdk, base, sizeof base) &&
             framework_dir_has_binary(base, fw)) {
    kind = 2;
  }
  free(sdk);
  free(fw);
  return kind;
}

/* Headers of a framework without an umbrella `<Fw/Fw.h>` (IOKit,
 * CoreTelephony, OpenGLES): every `*.h` under `<Fw>.framework/Headers`,
 * relative and sorted, one per line. Empty when the umbrella exists or the
 * framework has no headers in this SDK. */
static int objc2_hdr_cmp(const void *a, const void *b) {
  return strcmp(*(const char *const *)a, *(const char *const *)b);
}

static void objc2_collect_headers(const char *root, const char *rel,
                                  char ***items, size_t *n, size_t *cap,
                                  int depth) {
  char dir[2048];
  DIR *dp;
  struct dirent *ent;
  if (depth > 4) {
    return;
  }
  if (snprintf(dir, sizeof dir, "%s%s%s", root, rel[0] ? "/" : "", rel) >=
      (int)sizeof dir) {
    return;
  }
  dp = opendir(dir);
  if (dp == NULL) {
    return;
  }
  while ((ent = readdir(dp)) != NULL) {
    char sub[2048];
    char full[4096];
    struct stat st;
    size_t len = strlen(ent->d_name);
    if (ent->d_name[0] == '.') {
      continue;
    }
    if (snprintf(sub, sizeof sub, "%s%s%s", rel, rel[0] ? "/" : "",
                 ent->d_name) >= (int)sizeof sub) {
      continue;
    }
    if (snprintf(full, sizeof full, "%s/%s", root, sub) >= (int)sizeof full ||
        stat(full, &st) != 0) {
      continue;
    }
    if (S_ISDIR(st.st_mode)) {
      objc2_collect_headers(root, sub, items, n, cap, depth + 1);
    } else if (len > 2 && strcmp(ent->d_name + len - 2, ".h") == 0) {
      if (*n == *cap) {
        size_t nc = *cap ? *cap * 2 : 64;
        char **grown = realloc(*items, nc * sizeof(char *));
        if (grown == NULL) {
          continue;
        }
        *items = grown;
        *cap = nc;
      }
      (*items)[(*n)++] = strdup(sub);
    }
  }
  closedir(dp);
}

moonbit_string_t objc2_framework_headers(moonbit_string_t sdk_root,
                                         moonbit_string_t framework,
                                         int32_t catalyst) {
  char *sdk = mbt_string_to_utf8(sdk_root, NULL);
  char *fw = mbt_string_to_utf8(framework, NULL);
  char root[2048];
  char umbrella[2400];
  struct stat st;
  char **items = NULL;
  size_t n = 0, cap = 0, i;
  buf_t b = {0};
  moonbit_string_t result;
  int found = 0;
  if (sdk != NULL && fw != NULL && sdk[0] != '\0' && fw[0] != '\0') {
    if (catalyst != 0 &&
        snprintf(root, sizeof root,
                 "%s/System/iOSSupport/System/Library/Frameworks/%s.framework/Headers",
                 sdk, fw) < (int)sizeof root &&
        stat(root, &st) == 0 && S_ISDIR(st.st_mode)) {
      found = 1;
    } else if (snprintf(root, sizeof root,
                        "%s/System/Library/Frameworks/%s.framework/Headers", sdk,
                        fw) < (int)sizeof root &&
               stat(root, &st) == 0 && S_ISDIR(st.st_mode)) {
      found = 1;
    }
  }
  if (found && snprintf(umbrella, sizeof umbrella, "%s/%s.h", root, fw) <
                   (int)sizeof umbrella &&
      stat(umbrella, &st) != 0) {
    objc2_collect_headers(root, "", &items, &n, &cap, 0);
    qsort(items, n, sizeof(char *), objc2_hdr_cmp);
    for (i = 0; i < n; i++) {
      buf_puts(&b, items[i]);
      buf_puts(&b, "\n");
      free(items[i]);
    }
  }
  free(items);
  free(sdk);
  free(fw);
  result = utf8_to_mbt_string(b.data ? b.data : "", b.len);
  buf_free(&b);
  return result;
}

static int cmp_cstr(const void *a, const void *b) {
  return strcmp(*(char *const *)a, *(char *const *)b);
}

/* Concatenate non-generated `*.mbt` files inside `dir/` (sorted) for `@Pkg` import scan & deterministic stamps. */
moonbit_string_t objc2_read_pkg_handwritten_mbt(moonbit_string_t dir) {
  char *d = mbt_string_to_utf8(dir, NULL);
  DIR *dp;
  struct dirent *ent;
  char **names = NULL;
  size_t count = 0, cap = 0, i;
  buf_t b = {0};
  moonbit_string_t result;
  if (d == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  dp = opendir(d);
  if (dp == NULL) {
    free(d);
    return utf8_to_mbt_string("", 0);
  }
  while ((ent = readdir(dp)) != NULL) {
    size_t n = strlen(ent->d_name);
    if (n < 5 || strcmp(ent->d_name + n - 4, ".mbt") != 0) {
      continue;
    }
    if (n >= 14 && strcmp(ent->d_name + n - 14, ".generated.mbt") == 0) {
      continue;
    }
    if (count == cap) {
      size_t ncap = cap ? cap * 2 : 16;
      char **nn = realloc(names, ncap * sizeof *nn);
      if (nn == NULL) {
        break;
      }
      names = nn;
      cap = ncap;
    }
    names[count++] = strdup(ent->d_name);
  }
  closedir(dp);
  if (count > 1) {
    qsort(names, count, sizeof *names, cmp_cstr);
  }
  for (i = 0; i < count; i++) {
    char path[1024];
    size_t flen = 0;
    char *fbuf;
    if (names[i] != NULL &&
        snprintf(path, sizeof path, "%s/%s", d, names[i]) < (int)sizeof path) {
      fbuf = read_file(path, &flen);
      if (fbuf != NULL) {
        if (b.len > 0) {
          buf_putc(&b, '\n');
        }
        buf_append(&b, fbuf, flen);
        free(fbuf);
      }
    }
    free(names[i]);
  }
  free(names);
  free(d);
  result = utf8_to_mbt_string(b.data ? b.data : "", b.len);
  buf_free(&b);
  return result;
}

static int skip_apple_dir(const char *name) {
  return name[0] == '.' || strcmp(name, "Objc2Runtime") == 0 ||
         strcmp(name, "Objc2Encode") == 0 || strcmp(name, "Objc2Tools") == 0 ||
         strcmp(name, "generated") == 0 || strcmp(name, "examples") == 0 ||
         strncmp(name, "_build", 6) == 0 || strcmp(name, "scratchpad") == 0 ||
         strcmp(name, "scripts") == 0 || strcmp(name, "docs") == 0;
}

/// Newline-separated `pkg/translation-config.toml` paths in cwd (sorted).
/// Every copied Apple crate (195). Each dir is the Apple framework name.
moonbit_string_t objc2_list_translation_configs(void) {
  DIR *d = opendir(".");
  char *paths[512];
  int n = 0;
  int i;
  struct dirent *ent;
  buf_t b = {0};
  moonbit_string_t result;
  if (d == NULL) {
    return utf8_to_mbt_string("", 0);
  }
  while ((ent = readdir(d)) != NULL) {
    char cfg[512];
    struct stat st;
    if (skip_apple_dir(ent->d_name)) {
      continue;
    }
    if (snprintf(cfg, sizeof cfg, "%s/translation-config.toml", ent->d_name) >=
        (int)sizeof cfg) {
      continue;
    }
    if (stat(cfg, &st) != 0 || !S_ISREG(st.st_mode) || n >= 512) {
      continue;
    }
    paths[n] = strdup(cfg);
    if (paths[n] != NULL) {
      n++;
    }
  }
  closedir(d);
  qsort(paths, (size_t)n, sizeof(char *), cmp_cstr);
  for (i = 0; i < n; i++) {
    if (i > 0) {
      buf_putc(&b, '\n');
    }
    buf_puts(&b, paths[i]);
    free(paths[i]);
  }
  result = utf8_to_mbt_string(b.data ? b.data : "", b.len);
  buf_free(&b);
  return result;
}

/// 1 if `dir/moon.pkg` exists.
int32_t objc2_pkg_has_moon_pkg(moonbit_string_t dir) {
  char *d = mbt_string_to_utf8(dir, NULL);
  char path[512];
  struct stat st;
  int32_t ok;
  if (d == NULL) {
    return 0;
  }
  snprintf(path, sizeof path, "%s/moon.pkg", d);
  free(d);
  ok = (stat(path, &st) == 0 && S_ISREG(st.st_mode)) ? 1 : 0;
  return ok;
}

/// 1 if `dir/` contains a `*_test.mbt` (black-box slot).
int32_t objc2_pkg_has_test_mbt(moonbit_string_t dir) {
  char *d = mbt_string_to_utf8(dir, NULL);
  DIR *dp;
  struct dirent *ent;
  int32_t ok = 0;
  if (d == NULL) {
    return 0;
  }
  dp = opendir(d);
  free(d);
  if (dp == NULL) {
    return 0;
  }
  while ((ent = readdir(dp)) != NULL) {
    size_t n = strlen(ent->d_name);
    if (n > 9 && strcmp(ent->d_name + n - 9, "_test.mbt") == 0) {
      ok = 1;
      break;
    }
  }
  closedir(dp);
  return ok;
}

static uint64_t fnv1a_update(uint64_t h, const char *s) {
  if (s == NULL) {
    return h;
  }
  while (*s) {
    h ^= (uint8_t)(*s++);
    h *= 1099511628211ULL;
  }
  h ^= 0xff;
  h *= 1099511628211ULL;
  return h;
}

static int src_eligible_for_foundation_pch(const char *src) {
  if (src == NULL || strstr(src, "#import <") == NULL) {
    return 0;
  }
  if (strstr(src, "<Foundation/Foundation.h>") != NULL ||
      strstr(src, "<CoreFoundation/CoreFoundation.h>") != NULL ||
      strstr(src, "<Security/Security.h>") != NULL ||
      strstr(src, "<Darwin/") != NULL ||
      strstr(src, "<Dispatch/") != NULL ||
      strstr(src, "<objc/") != NULL ||
      strstr(src, "<System/") != NULL ||
      strstr(src, "<os/") != NULL) {
    return 0;
  }
  return 1;
}

static int ensure_umbrella_pch(CXIndex idx, const char *pch_name,
                               const char *pch_src, const char *sdk,
                               const char *triple, int catalyst,
                               const char *ios_inc, const char *ios_fwork,
                               const char *fwork, const char *dev_fwork,
                               char *out_path, size_t out_cap) {
  struct stat st;
  uint64_t h = 14695981039346656037ULL;
  char tmp_path[1024];
  char virt_name[128];
  const char *pch_args[32];
  int pch_nargs = 0;
  struct CXUnsavedFile pch_unsaved;
  CXTranslationUnit pch_tu;
  int save_rc;

  h = fnv1a_update(h, "v1");
  h = fnv1a_update(h, pch_name);
  h = fnv1a_update(h, sdk);
  h = fnv1a_update(h, triple);
  h = fnv1a_update(h, catalyst ? "1" : "0");
  h = fnv1a_update(h, dev_fwork);
  snprintf(out_path, out_cap, "_cache/clang-pch/%s_%016llx.pch", pch_name,
           (unsigned long long)h);
  if (stat(out_path, &st) == 0 && st.st_size > 0) {
    return 1;
  }
  (void)mkdir("_cache", 0755);
  (void)mkdir("_cache/clang-pch", 0755);

  pch_args[pch_nargs++] = "-x";
  pch_args[pch_nargs++] = "objective-c-header";
  pch_args[pch_nargs++] = "-fno-modules";
  pch_args[pch_nargs++] = "-Wno-objc-root-class";
  pch_args[pch_nargs++] = "-Wno-everything";
  pch_args[pch_nargs++] = "-fretain-comments-from-system-headers";
  pch_args[pch_nargs++] = "-target";
  pch_args[pch_nargs++] = triple;
  pch_args[pch_nargs++] = "-isysroot";
  pch_args[pch_nargs++] = sdk;
  if (catalyst) {
    pch_args[pch_nargs++] = "-isystem";
    pch_args[pch_nargs++] = ios_inc;
    pch_args[pch_nargs++] = "-F";
    pch_args[pch_nargs++] = ios_fwork;
  }
  pch_args[pch_nargs++] = "-F";
  pch_args[pch_nargs++] = fwork;
  if (dev_fwork && dev_fwork[0] != '\0') {
    pch_args[pch_nargs++] = "-F";
    pch_args[pch_nargs++] = dev_fwork;
  }

  snprintf(virt_name, sizeof virt_name, "objc2_%s_pch.h", pch_name);
  pch_unsaved.Filename = virt_name;
  pch_unsaved.Contents = pch_src;
  pch_unsaved.Length = (unsigned long)strlen(pch_src);
  pch_tu = p_parseTranslationUnit(
      idx, virt_name, pch_args, pch_nargs, &pch_unsaved, 1,
      (unsigned)(CXTranslationUnit_ForSerialization |
                 CXTranslationUnit_DetailedPreprocessingRecord |
                 CXTranslationUnit_SkipFunctionBodies |
                 CXTranslationUnit_KeepGoing |
                 CXTranslationUnit_IncludeAttributedTypes));
  if (pch_tu == NULL) {
    return 0;
  }
  snprintf(tmp_path, sizeof tmp_path, "%s.%d.tmp", out_path, (int)getpid());
  save_rc = p_saveTranslationUnit(pch_tu, tmp_path,
                                  p_defaultSaveOptions(pch_tu));
  p_disposeTranslationUnit(pch_tu);
  if (save_rc != 0) {
    unlink(tmp_path);
    return 0;
  }
  if (rename(tmp_path, out_path) != 0) {
    unlink(tmp_path);
    return stat(out_path, &st) == 0 && st.st_size > 0;
  }
  return 1;
}

static int is_base_fw_for_ui_pch(const char *fw) {
  static const char *const skip[] = {
      "Foundation",   "CoreFoundation", "AppKit",          "UIKit",
      "CoreGraphics", "QuartzCore",     "ImageIO",         "CoreText",
      "CoreVideo",    "IOSurface",      "Metal",           "Security",
      "AudioToolbox", "CoreMedia",      "CoreAudio",       "CoreAudioTypes",
      "Darwin",       "Dispatch",       "OpenGL",          "OpenGLES",
      NULL};
  if (fw == NULL || fw[0] == '\0' || strcmp(fw, "*") == 0) {
    return 1;
  }
  for (int i = 0; skip[i] != NULL; i++) {
    if (strcmp(fw, skip[i]) == 0) {
      return 1;
    }
  }
  return 0;
}

static void pick_pch_tier(const char *target_fw, const char *triple,
                          int catalyst, const char *ios_fwork,
                          const char *fwork, const char **pch_name_out,
                          const char **pch_src_out) {
  *pch_name_out = "foundation";
  *pch_src_out = "#import <Foundation/Foundation.h>\n";
  if (is_base_fw_for_ui_pch(target_fw)) {
    return;
  }
  char hdr_path[1280];
  char *hdr = NULL;
  if (catalyst && ios_fwork && ios_fwork[0] != '\0') {
    snprintf(hdr_path, sizeof hdr_path, "%s/%s.framework/Headers/%s.h",
             ios_fwork, target_fw, target_fw);
    hdr = read_file(hdr_path, NULL);
  }
  if (hdr == NULL && fwork && fwork[0] != '\0') {
    snprintf(hdr_path, sizeof hdr_path, "%s/%s.framework/Headers/%s.h", fwork,
             target_fw, target_fw);
    hdr = read_file(hdr_path, NULL);
  }
  if (hdr == NULL) {
    return;
  }
  int is_macos = (!catalyst && triple != NULL && strstr(triple, "macos") != NULL);
  if (is_macos && strstr(hdr, "<AppKit/AppKit.h>") != NULL) {
    *pch_name_out = "appkit";
    *pch_src_out = "#import <AppKit/AppKit.h>\n";
  } else if (!is_macos && strstr(hdr, "<UIKit/UIKit.h>") != NULL) {
    *pch_name_out = "uikit";
    *pch_src_out = "#import <UIKit/UIKit.h>\n";
  }
  free(hdr);
}

static moonbit_string_t clang_ir_json_impl(moonbit_string_t filename,
                                           moonbit_string_t source,
                                           const char *sdk,
                                           const char *target_triple,
                                           int catalyst,
                                           char *extra_flags_buf,
                                           const char *target_fw) {
  char err[512];
  char *fname = NULL;
  char *src = NULL;
  char *owned_src = NULL;
  size_t src_len = 0;
  CXIndex idx;
  CXTranslationUnit tu;
  buf_t out = {0};
  tu_ctx_t ctx;
  struct CXUnsavedFile unsaved;
  const char *args[64];
  int nargs = 0;
  char fwork[1024];
  char dev_fwork[1024];
  char ios_inc[1024];
  char ios_fwork[1024];
  char default_triple[128];
  char pch_path[1024];
  const char *effective_triple = NULL;
  dev_fwork[0] = '\0';
  ios_inc[0] = '\0';
  ios_fwork[0] = '\0';
  fwork[0] = '\0';
  pch_path[0] = '\0';
  class_entry *cls;
  int nclasses;
  moonbit_string_t result;

  err[0] = '\0';
  if (!load_libclang(err, sizeof err) || !load_syms(err, sizeof err)) {
    return error_json(err[0] ? err : "libclang load failed");
  }

  fname = mbt_string_to_utf8(filename, NULL);
  src = mbt_string_to_utf8(source, &src_len);
  if (fname == NULL || src == NULL) {
    free(fname);
    free(src);
    return error_json("out of memory");
  }
  if (src_len == 0) {
    owned_src = read_file(fname, &src_len);
    if (owned_src == NULL) {
      snprintf(err, sizeof err, "cannot read %s: %s", fname, strerror(errno));
      free(fname);
      free(src);
      return error_json(err);
    }
    free(src);
    src = owned_src;
  }
  if (fname[0] == '\0') {
    free(fname);
    fname = strdup("Tiny.h");
    if (fname == NULL) {
      free(src);
      return error_json("out of memory");
    }
  }

  args[nargs++] = "-x";
  args[nargs++] = "objective-c";
  args[nargs++] = "-fno-modules";
  args[nargs++] = "-Wno-objc-root-class";
  args[nargs++] = "-Wno-everything";
  args[nargs++] = "-fsyntax-only";
  /* SDK headers are system headers: keep their doc comments. */
  args[nargs++] = "-fretain-comments-from-system-headers";
  if (target_triple && target_triple[0] != '\0') {
    args[nargs++] = "-target";
    args[nargs++] = target_triple;
    effective_triple = target_triple;
  } else if (sdk && sdk[0] != '\0') {
    snprintf(default_triple, sizeof default_triple, "%s-apple-macos14.0",
             host_arch_cstr());
    args[nargs++] = "-target";
    args[nargs++] = default_triple;
    effective_triple = default_triple;
  }
  av_set_target(effective_triple, catalyst);
  if (sdk && sdk[0] != '\0') {
    args[nargs++] = "-isysroot";
    args[nargs++] = sdk;
    if (catalyst) {
      snprintf(ios_inc, sizeof ios_inc, "%s/System/iOSSupport/usr/include",
               sdk);
      snprintf(ios_fwork, sizeof ios_fwork,
               "%s/System/iOSSupport/System/Library/Frameworks", sdk);
      args[nargs++] = "-isystem";
      args[nargs++] = ios_inc;
      args[nargs++] = "-F";
      args[nargs++] = ios_fwork;
    }
    snprintf(fwork, sizeof fwork, "%s/System/Library/Frameworks", sdk);
    args[nargs++] = "-F";
    args[nargs++] = fwork;
    if (resolve_dev_frameworks_dir(sdk, dev_fwork, sizeof dev_fwork)) {
      args[nargs++] = "-F";
      args[nargs++] = dev_fwork;
    }
  }
  if (extra_flags_buf && extra_flags_buf[0] != '\0') {
    char *line = extra_flags_buf;
    while (*line != '\0' && nargs < 60) {
      char *nl = strchr(line, '\n');
      if (nl != NULL) {
        *nl = '\0';
      }
      if (line[0] != '\0') {
        args[nargs++] = line;
      }
      if (nl == NULL) {
        break;
      }
      line = nl + 1;
    }
  }

  if (g_idx == NULL) {
    g_idx = p_createIndex(0, 0);
  }
  idx = g_idx;
  {
    const char *pch_env = getenv("OBJC2_PCH");
    int use_pch = (pch_env == NULL || strcmp(pch_env, "0") != 0);
    if (use_pch && sdk && sdk[0] != '\0' && effective_triple != NULL &&
        (extra_flags_buf == NULL || extra_flags_buf[0] == '\0') &&
        p_saveTranslationUnit != NULL && p_defaultSaveOptions != NULL &&
        src_eligible_for_foundation_pch(src) && nargs + 2 <= 64) {
      const char *pch_name = NULL;
      const char *pch_src = NULL;
      pick_pch_tier(target_fw, effective_triple, catalyst, ios_fwork, fwork,
                    &pch_name, &pch_src);
      if (ensure_umbrella_pch(idx, pch_name, pch_src, sdk, effective_triple,
                              catalyst, ios_inc, ios_fwork, fwork, dev_fwork,
                              pch_path, sizeof pch_path)) {
        args[nargs++] = "-include-pch";
        args[nargs++] = pch_path;
      }
    }
  }
  unsaved.Filename = fname;
  unsaved.Contents = src;
  unsaved.Length = (unsigned long)src_len;
  tu = p_parseTranslationUnit(
      idx, fname, args, nargs, &unsaved, 1,
      (unsigned)(CXTranslationUnit_DetailedPreprocessingRecord |
                 CXTranslationUnit_SkipFunctionBodies |
                 CXTranslationUnit_KeepGoing |
                 CXTranslationUnit_IncludeAttributedTypes));
  if (tu == NULL) {
    free(fname);
    free(src);
    return error_json("clang_parseTranslationUnit failed");
  }

  memset(&ctx, 0, sizeof ctx);
  ctx.ok = 1;
  ctx.tu = tu;
  ctx.target_fw = target_fw;
  ctx.fw_cache = (fw_cache_slot *)calloc(FW_CACHE_CAP, sizeof(fw_cache_slot));
  ctx.filter_unavailable =
      (target_triple != NULL && target_triple[0] != '\0' &&
       strstr(target_triple, "macos") == NULL);
  p_visitChildren(p_getTranslationUnitCursor(tu), visit_tu, &ctx);
  ctx.ok = ctx.ok && buf_puts(&out, "{\"classes\":[");
  nclasses = 0;
  for (cls = ctx.classes; cls; cls = cls->next) {
    if (nclasses > 0) {
      ctx.ok = ctx.ok && buf_putc(&out, ',');
    }
    ctx.ok = ctx.ok && buf_puts(&out, "{\"name\":") &&
              buf_json_str(&out, cls->name) && buf_puts(&out, ",\"super\":");
    if (cls->has_super) {
      ctx.ok = ctx.ok && buf_json_str(&out, cls->super_name);
    } else {
      ctx.ok = ctx.ok && buf_puts(&out, "null");
    }
    ctx.ok = ctx.ok && buf_puts(&out, ",\"framework\":") &&
              buf_json_str(&out, cls->framework) &&
              buf_puts(&out, ",\"methods\":[");
    if (cls->methods.len) {
      ctx.ok = ctx.ok && buf_append(&out, cls->methods.data, cls->methods.len);
    }
    ctx.ok = ctx.ok && buf_putc(&out, ']');
    if (cls->avail.len) {
      ctx.ok = ctx.ok && buf_append(&out, cls->avail.data, cls->avail.len);
    }
    if (cls->doc.len) {
      ctx.ok = ctx.ok && buf_putc(&cls->doc, '\0') &&
               buf_puts(&out, ",\"doc\":") &&
               buf_json_str(&out, cls->doc.data);
    }
    ctx.ok = ctx.ok && buf_putc(&out, '}');
    nclasses++;
  }
  ctx.ok = ctx.ok && buf_puts(&out, "],\"functions\":[");
  if (ctx.functions.len) {
    ctx.ok = ctx.ok &&
             buf_append(&out, ctx.functions.data, ctx.functions.len);
  }
  /* Protocol conformance as pseudo functions `@conforms:Class:Proto`
   * (return spelling = protocol), like `@sym:` / `@typedef:`. */
  for (cls = ctx.classes; cls; cls = cls->next) {
    size_t at = 0;
    while (ctx.ok && at < cls->protos.len) {
      size_t end = at;
      char proto[256];
      char key[600];
      size_t n;
      while (end < cls->protos.len && cls->protos.data[end] != '\n') {
        end++;
      }
      n = end - at;
      if (n > 0 && n < sizeof proto) {
        memcpy(proto, cls->protos.data + at, n);
        proto[n] = '\0';
        snprintf(key, sizeof key, "@conforms:%s:%s", cls->name, proto);
        if (ctx.nfunctions > 0) {
          ctx.ok = ctx.ok && buf_putc(&out, ',');
        }
        ctx.ok = ctx.ok && buf_puts(&out, "{\"name\":") &&
                 buf_json_str(&out, key) &&
                 buf_puts(&out, ",\"framework\":") &&
                 buf_json_str(&out, cls->framework) &&
                 buf_puts(&out, ",\"return\":{\"spelling\":") &&
                 buf_json_str(&out, proto) &&
                 buf_puts(&out, ",\"encode\":\"@\",\"nullability\":null},\"args\":[]}");
        ctx.nfunctions++;
      }
      at = end + 1;
    }
  }
  ctx.ok = ctx.ok && buf_puts(&out, "],\"constants\":[");
  if (ctx.constants.len) {
    ctx.ok = ctx.ok &&
             buf_append(&out, ctx.constants.data, ctx.constants.len);
  }
  ctx.ok = ctx.ok && buf_puts(&out, "]}");
  buf_free(&ctx.functions);
  buf_free(&ctx.constants);
  const_free_all(&ctx);
  flag_free_all(ctx.flag_enums);
  free(ctx.fw_cache);
  free(ctx.class_slots);
  class_free_all(ctx.classes);
  p_disposeTranslationUnit(tu);
  free(fname);
  free(src);

  if (!ctx.ok || out.data == NULL) {
    buf_free(&out);
    return error_json("IR JSON buffer failed");
  }
  result = utf8_to_mbt_string(out.data, out.len);
  buf_free(&out);
  return result;
}

moonbit_string_t objc2_clang_ir_json(moonbit_string_t filename,
                                     moonbit_string_t source) {
  return clang_ir_json_impl(filename, source, find_sdkroot_for("macosx"), NULL,
                            0, NULL, NULL);
}

moonbit_string_t objc2_clang_ir_json_with_target(moonbit_string_t filename,
                                                 moonbit_string_t source,
                                                 moonbit_string_t sdk_root,
                                                 moonbit_string_t target_triple,
                                                 int32_t catalyst,
                                                 moonbit_string_t extra_flags) {
  char *sdk = mbt_string_to_utf8(sdk_root, NULL);
  char *triple = mbt_string_to_utf8(target_triple, NULL);
  char *flags = mbt_string_to_utf8(extra_flags, NULL);
  moonbit_string_t res = clang_ir_json_impl(filename, source, sdk, triple,
                                            catalyst != 0, flags, NULL);
  free(sdk);
  free(triple);
  free(flags);
  return res;
}

moonbit_string_t objc2_clang_ir_json_with_target_fw(
    moonbit_string_t filename, moonbit_string_t source,
    moonbit_string_t sdk_root, moonbit_string_t target_triple, int32_t catalyst,
    moonbit_string_t extra_flags, moonbit_string_t target_fw) {
  char *sdk = mbt_string_to_utf8(sdk_root, NULL);
  char *triple = mbt_string_to_utf8(target_triple, NULL);
  char *flags = mbt_string_to_utf8(extra_flags, NULL);
  char *fw = mbt_string_to_utf8(target_fw, NULL);
  moonbit_string_t res = clang_ir_json_impl(filename, source, sdk, triple,
                                            catalyst != 0, flags, fw);
  free(sdk);
  free(triple);
  free(flags);
  free(fw);
  return res;
}

int32_t objc2_fork(void) {
  fflush(stdout);
  fflush(stderr);
  return (int32_t)fork();
}

int32_t objc2_wait_any(void) {
  int status = 0;
  pid_t p = waitpid(-1, &status, 0);
  if (p <= 0) {
    return -1;
  }
  return (WIFEXITED(status) && WEXITSTATUS(status) == 0) ? 0 : 1;
}

void objc2_exit_now(int32_t code) {
  fflush(stdout);
  fflush(stderr);
  _exit(code);
}