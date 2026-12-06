#include <moonbit.h>
#include "../Objc2Runtime/runtime.h"
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

static moonbit_bytes_t objc2_sqlite_copy_bytes(const void *data, int32_t len) {
  if (data == NULL || len <= 0) {
    return moonbit_make_bytes_raw(0);
  }
  moonbit_bytes_t out = moonbit_make_bytes_raw(len);
  if (out == NULL) {
    return moonbit_make_bytes_raw(0);
  }
  memcpy(out, data, (size_t)len);
  return out;
}

static moonbit_bytes_t objc2_sqlite_copy_cstr(const char *s) {
  if (s == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  size_t len = strlen(s);
  if (len > (size_t)INT32_MAX) {
    len = (size_t)INT32_MAX;
  }
  return objc2_sqlite_copy_bytes(s, (int32_t)len);
}

#if defined(__APPLE__)

#include <pthread.h>
#include <sqlite3.h>

typedef struct {
  pthread_mutex_t mu;
  sqlite3 *db;
  char *last_error;
} objc2_sqlite_db_t;

typedef struct {
  pthread_mutex_t mu;
  sqlite3_stmt *stmt;
} objc2_sqlite_stmt_t;

static char *objc2_sqlite_dup_cstr(const char *s) {
  if (s == NULL) {
    return NULL;
  }
  size_t len = strlen(s);
  char *copy = (char *)malloc(len + 1);
  if (copy != NULL) {
    memcpy(copy, s, len + 1);
  }
  return copy;
}

static char *objc2_sqlite_bytes_to_cstr(moonbit_bytes_t b, size_t *out_len) {
  if (out_len != NULL) {
    *out_len = 0;
  }
  if (b == NULL) {
    return objc2_sqlite_dup_cstr("");
  }
  int32_t len = (int32_t)Moonbit_array_length(b);
  if (len <= 0) {
    return objc2_sqlite_dup_cstr("");
  }
  size_t n = (size_t)len;
  const char *raw = (const char *)b;
  if (raw[n - 1] == '\0') {
    n--;
  }
  char *copy = (char *)malloc(n + 1);
  if (copy == NULL) {
    return NULL;
  }
  if (n > 0) {
    memcpy(copy, raw, n);
  }
  copy[n] = '\0';
  if (out_len != NULL) {
    *out_len = n;
  }
  return copy;
}

static void objc2_sqlite_db_set_error(objc2_sqlite_db_t *box, const char *msg) {
  if (box == NULL) {
    return;
  }
  if (box->last_error != NULL) {
    free(box->last_error);
    box->last_error = NULL;
  }
  if (msg != NULL) {
    box->last_error = objc2_sqlite_dup_cstr(msg);
  }
}

static void objc2_sqlite_db_finalize(void *self) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)self;
  if (box != NULL) {
    if (box->db != NULL) {
      sqlite3_close_v2(box->db);
      box->db = NULL;
    }
    if (box->last_error != NULL) {
      free(box->last_error);
      box->last_error = NULL;
    }
    pthread_mutex_destroy(&box->mu);
  }
}

static void objc2_sqlite_stmt_finalize_gc(void *self) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)self;
  if (box != NULL) {
    if (box->stmt != NULL) {
      sqlite3_finalize(box->stmt);
      box->stmt = NULL;
    }
    pthread_mutex_destroy(&box->mu);
  }
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_version(void) {
  return objc2_sqlite_copy_cstr(sqlite3_libversion());
}

MOONBIT_FFI_EXPORT
void *objc2_sqlite3_open(moonbit_bytes_t path_cstr, int32_t readonly,
                         int32_t *out_rc) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)moonbit_make_external_object(
      objc2_sqlite_db_finalize, (uint32_t)sizeof(objc2_sqlite_db_t));
  if (box == NULL) {
    if (out_rc != NULL) *out_rc = SQLITE_NOMEM;
    return NULL;
  }
  pthread_mutex_init(&box->mu, NULL);
  box->db = NULL;
  box->last_error = NULL;

  char *path = objc2_sqlite_bytes_to_cstr(path_cstr, NULL);
  if (path == NULL) {
    objc2_sqlite_db_set_error(box, "out of memory");
    if (out_rc != NULL) *out_rc = SQLITE_NOMEM;
    return box;
  }
  int flags = readonly != 0
                  ? SQLITE_OPEN_READONLY
                  : (SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE);
  sqlite3 *db = NULL;
  char *err_copy = NULL;
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = sqlite3_open_v2(path, &db, flags, NULL);
    if (rc != SQLITE_OK) {
      const char *msg = db != NULL ? sqlite3_errmsg(db) : sqlite3_errstr(rc);
      err_copy = objc2_sqlite_dup_cstr(msg);
      if (db != NULL) {
        sqlite3_close_v2(db);
        db = NULL;
      }
    }
  }
  free(path);
  if (rc != SQLITE_OK) {
    objc2_sqlite_db_set_error(box, err_copy);
    free(err_copy);
    if (out_rc != NULL) *out_rc = (int32_t)rc;
    return box;
  }
  box->db = db;
  if (out_rc != NULL) *out_rc = SQLITE_OK;
  return box;
}

MOONBIT_FFI_EXPORT
void objc2_sqlite3_close(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    return;
  }
  /* Release GIL BEFORE locking box->mu to maintain lock order. */
  OBJC2_GIL_RELEASE_SCOPE;
  pthread_mutex_lock(&box->mu);
  sqlite3 *db = box->db;
  box->db = NULL;
  objc2_sqlite_db_set_error(box, NULL);
  if (db != NULL) {
    sqlite3_close_v2(db);
  }
  pthread_mutex_unlock(&box->mu);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_exec(void *raw_db, moonbit_bytes_t sql_cstr) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  char *sql = objc2_sqlite_bytes_to_cstr(sql_cstr, NULL);
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (sql == NULL) {
      objc2_sqlite_db_set_error(box, "out of memory");
      rc = SQLITE_NOMEM;
    } else if (box->db == NULL) {
      objc2_sqlite_db_set_error(box, "database is closed");
      rc = SQLITE_MISUSE;
    } else {
      objc2_sqlite_db_set_error(box, NULL);
      char *errmsg = NULL;
      rc = sqlite3_exec(box->db, sql, NULL, NULL, &errmsg);
      if (rc != SQLITE_OK) {
        if (errmsg != NULL) {
          objc2_sqlite_db_set_error(box, errmsg);
          sqlite3_free(errmsg);
        } else {
          objc2_sqlite_db_set_error(box, sqlite3_errmsg(box->db));
        }
      } else if (errmsg != NULL) {
        sqlite3_free(errmsg);
      }
    }
    pthread_mutex_unlock(&box->mu);
  }
  free(sql);
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
void *objc2_sqlite3_prepare(void *raw_db, moonbit_bytes_t sql_cstr,
                            int32_t *out_rc) {
  objc2_sqlite_stmt_t *sbox =
      (objc2_sqlite_stmt_t *)moonbit_make_external_object(
          objc2_sqlite_stmt_finalize_gc,
          (uint32_t)sizeof(objc2_sqlite_stmt_t));
  if (sbox == NULL) {
    if (out_rc != NULL) *out_rc = SQLITE_NOMEM;
    return NULL;
  }
  pthread_mutex_init(&sbox->mu, NULL);
  sbox->stmt = NULL;

  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    if (out_rc != NULL) *out_rc = SQLITE_MISUSE;
    return sbox;
  }

  size_t sql_len = 0;
  char *sql = objc2_sqlite_bytes_to_cstr(sql_cstr, &sql_len);
  sqlite3_stmt *stmt = NULL;
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (sql == NULL) {
      objc2_sqlite_db_set_error(box, "out of memory");
      rc = SQLITE_NOMEM;
    } else if (box->db == NULL) {
      objc2_sqlite_db_set_error(box, "database is closed");
      rc = SQLITE_MISUSE;
    } else {
      objc2_sqlite_db_set_error(box, NULL);
      int n_byte = sql_len <= (size_t)INT32_MAX ? (int)sql_len : INT32_MAX;
      rc = sqlite3_prepare_v2(box->db, sql, n_byte, &stmt, NULL);
      if (rc != SQLITE_OK) {
        objc2_sqlite_db_set_error(box, sqlite3_errmsg(box->db));
        if (stmt != NULL) {
          sqlite3_finalize(stmt);
          stmt = NULL;
        }
      } else if (stmt == NULL) {
        objc2_sqlite_db_set_error(box, "empty SQL statement");
        rc = SQLITE_MISUSE;
      }
    }
    pthread_mutex_unlock(&box->mu);
  }
  free(sql);
  if (rc != SQLITE_OK) {
    if (out_rc != NULL) *out_rc = (int32_t)rc;
    return sbox;
  }
  sbox->stmt = stmt;
  if (out_rc != NULL) *out_rc = SQLITE_OK;
  return sbox;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_changes(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    return 0;
  }
  int32_t n = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->db != NULL) {
      n = (int32_t)sqlite3_changes(box->db);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return n;
}

MOONBIT_FFI_EXPORT
int64_t objc2_sqlite3_last_insert_rowid(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    return 0;
  }
  int64_t rowid = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->db != NULL) {
      rowid = (int64_t)sqlite3_last_insert_rowid(box->db);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return rowid;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_db_errmsg(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    return objc2_sqlite_copy_cstr("database is closed");
  }
  char *copy = NULL;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->last_error != NULL) {
      copy = objc2_sqlite_dup_cstr(box->last_error);
    } else if (box->db == NULL) {
      copy = objc2_sqlite_dup_cstr("database is closed");
    } else {
      copy = objc2_sqlite_dup_cstr(sqlite3_errmsg(box->db));
    }
    pthread_mutex_unlock(&box->mu);
  }
  moonbit_bytes_t out = objc2_sqlite_copy_cstr(copy != NULL ? copy : "");
  free(copy);
  return out;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_stmt_errmsg(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return objc2_sqlite_copy_cstr("statement is finalized");
  }
  char *copy = NULL;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt == NULL) {
      copy = objc2_sqlite_dup_cstr("statement is finalized");
    } else {
      sqlite3 *db = sqlite3_db_handle(box->stmt);
      copy = objc2_sqlite_dup_cstr(
          db != NULL ? sqlite3_errmsg(db) : "database is closed");
    }
    pthread_mutex_unlock(&box->mu);
  }
  moonbit_bytes_t out = objc2_sqlite_copy_cstr(copy != NULL ? copy : "");
  free(copy);
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_null(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_bind_null(box->stmt, (int)index);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_int64(void *raw_stmt, int32_t index, int64_t val) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_bind_int64(box->stmt, (int)index, (sqlite3_int64)val);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_double(void *raw_stmt, int32_t index, double val) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_bind_double(box->stmt, (int)index, val);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_text(void *raw_stmt, int32_t index,
                                moonbit_bytes_t utf8) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int32_t len = utf8 != NULL ? (int32_t)Moonbit_array_length(utf8) : 0;
  const char *ptr = (utf8 != NULL && len > 0) ? (const char *)utf8 : "";
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_bind_text(box->stmt, (int)index, ptr, (int)len,
                             SQLITE_TRANSIENT);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_blob(void *raw_stmt, int32_t index,
                                moonbit_bytes_t blob) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int32_t len = blob != NULL ? (int32_t)Moonbit_array_length(blob) : 0;
  const void *ptr =
      (blob != NULL && len > 0) ? (const void *)blob : (const void *)"";
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_bind_blob(box->stmt, (int)index, ptr, (int)len,
                             SQLITE_TRANSIENT);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_step(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_step(box->stmt);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_reset(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_MISUSE;
  }
  int rc = SQLITE_MISUSE;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      rc = sqlite3_reset(box->stmt);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
void objc2_sqlite3_finalize(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return;
  }
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    sqlite3_stmt *stmt = box->stmt;
    box->stmt = NULL;
    if (stmt != NULL) {
      sqlite3_finalize(stmt);
    }
    pthread_mutex_unlock(&box->mu);
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_column_count(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return 0;
  }
  int32_t n = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      n = (int32_t)sqlite3_column_count(box->stmt);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return n;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_name(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  char *copy = NULL;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      copy = objc2_sqlite_dup_cstr(sqlite3_column_name(box->stmt, (int)index));
    }
    pthread_mutex_unlock(&box->mu);
  }
  moonbit_bytes_t out = copy != NULL ? objc2_sqlite_copy_cstr(copy)
                                     : moonbit_make_bytes(0, 0);
  free(copy);
  return out;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_column_type(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return SQLITE_NULL;
  }
  int32_t t = SQLITE_NULL;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      t = (int32_t)sqlite3_column_type(box->stmt, (int)index);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return t;
}

MOONBIT_FFI_EXPORT
int64_t objc2_sqlite3_column_int64(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return 0;
  }
  int64_t v = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      v = (int64_t)sqlite3_column_int64(box->stmt, (int)index);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return v;
}

MOONBIT_FFI_EXPORT
double objc2_sqlite3_column_double(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return 0.0;
  }
  double v = 0.0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      v = sqlite3_column_double(box->stmt, (int)index);
    }
    pthread_mutex_unlock(&box->mu);
  }
  return v;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_text(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  uint8_t stack_buf[256];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = NULL;
  int32_t len = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      const unsigned char *text = sqlite3_column_text(box->stmt, (int)index);
      int n = sqlite3_column_bytes(box->stmt, (int)index);
      if (text != NULL && n > 0) {
        len = (int32_t)n;
        if ((size_t)n <= sizeof(stack_buf)) {
          memcpy(stack_buf, text, (size_t)n);
          src = stack_buf;
        } else {
          heap_buf = (uint8_t *)malloc((size_t)n);
          if (heap_buf != NULL) {
            memcpy(heap_buf, text, (size_t)n);
            src = heap_buf;
          } else {
            len = 0;
          }
        }
      }
    }
    pthread_mutex_unlock(&box->mu);
  }
  moonbit_bytes_t out =
      (src != NULL && len > 0) ? objc2_sqlite_copy_bytes(src, len)
                               : moonbit_make_bytes(0, 0);
  free(heap_buf);
  return out;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_blob(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  uint8_t stack_buf[256];
  uint8_t *heap_buf = NULL;
  const uint8_t *src = NULL;
  int32_t len = 0;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    pthread_mutex_lock(&box->mu);
    if (box->stmt != NULL) {
      const void *blob = sqlite3_column_blob(box->stmt, (int)index);
      int n = sqlite3_column_bytes(box->stmt, (int)index);
      if (blob != NULL && n > 0) {
        len = (int32_t)n;
        if ((size_t)n <= sizeof(stack_buf)) {
          memcpy(stack_buf, blob, (size_t)n);
          src = stack_buf;
        } else {
          heap_buf = (uint8_t *)malloc((size_t)n);
          if (heap_buf != NULL) {
            memcpy(heap_buf, blob, (size_t)n);
            src = heap_buf;
          } else {
            len = 0;
          }
        }
      }
    }
    pthread_mutex_unlock(&box->mu);
  }
  moonbit_bytes_t out =
      (src != NULL && len > 0) ? objc2_sqlite_copy_bytes(src, len)
                               : moonbit_make_bytes(0, 0);
  free(heap_buf);
  return out;
}

#else

/* Non-Apple stub: compiles warning-free without <sqlite3.h> or -lsqlite3. */
#define OBJC2_SQLITE_MISUSE 21
#define OBJC2_SQLITE_NULL 5

static void objc2_sqlite_stub_noop_finalize(void *self) { (void)self; }

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_version(void) {
  return objc2_sqlite_copy_cstr("");
}

MOONBIT_FFI_EXPORT
void *objc2_sqlite3_open(moonbit_bytes_t path_cstr, int32_t readonly,
                         int32_t *out_rc) {
  (void)path_cstr;
  (void)readonly;
  if (out_rc != NULL) *out_rc = OBJC2_SQLITE_MISUSE;
  return moonbit_make_external_object(objc2_sqlite_stub_noop_finalize, 1);
}

MOONBIT_FFI_EXPORT
void objc2_sqlite3_close(void *raw_db) { (void)raw_db; }

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_exec(void *raw_db, moonbit_bytes_t sql_cstr) {
  (void)raw_db;
  (void)sql_cstr;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
void *objc2_sqlite3_prepare(void *raw_db, moonbit_bytes_t sql_cstr,
                            int32_t *out_rc) {
  (void)raw_db;
  (void)sql_cstr;
  if (out_rc != NULL) *out_rc = OBJC2_SQLITE_MISUSE;
  return moonbit_make_external_object(objc2_sqlite_stub_noop_finalize, 1);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_changes(void *raw_db) {
  (void)raw_db;
  return 0;
}

MOONBIT_FFI_EXPORT
int64_t objc2_sqlite3_last_insert_rowid(void *raw_db) {
  (void)raw_db;
  return 0;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_db_errmsg(void *raw_db) {
  (void)raw_db;
  return objc2_sqlite_copy_cstr("sqlite3 is only available on Apple targets");
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_stmt_errmsg(void *raw_stmt) {
  (void)raw_stmt;
  return objc2_sqlite_copy_cstr("sqlite3 is only available on Apple targets");
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_null(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_int64(void *raw_stmt, int32_t index, int64_t val) {
  (void)raw_stmt;
  (void)index;
  (void)val;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_double(void *raw_stmt, int32_t index, double val) {
  (void)raw_stmt;
  (void)index;
  (void)val;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_text(void *raw_stmt, int32_t index,
                                moonbit_bytes_t utf8) {
  (void)raw_stmt;
  (void)index;
  (void)utf8;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_blob(void *raw_stmt, int32_t index,
                                moonbit_bytes_t blob) {
  (void)raw_stmt;
  (void)index;
  (void)blob;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_step(void *raw_stmt) {
  (void)raw_stmt;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_reset(void *raw_stmt) {
  (void)raw_stmt;
  return OBJC2_SQLITE_MISUSE;
}

MOONBIT_FFI_EXPORT
void objc2_sqlite3_finalize(void *raw_stmt) { (void)raw_stmt; }

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_column_count(void *raw_stmt) {
  (void)raw_stmt;
  return 0;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_name(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return moonbit_make_bytes(0, 0);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_column_type(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return OBJC2_SQLITE_NULL;
}

MOONBIT_FFI_EXPORT
int64_t objc2_sqlite3_column_int64(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return 0;
}

MOONBIT_FFI_EXPORT
double objc2_sqlite3_column_double(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return 0.0;
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_text(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return moonbit_make_bytes(0, 0);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_blob(void *raw_stmt, int32_t index) {
  (void)raw_stmt;
  (void)index;
  return moonbit_make_bytes(0, 0);
}

#endif
