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

#include <sqlite3.h>

typedef struct {
  sqlite3 *db;
  char *last_error;
} objc2_sqlite_db_t;

typedef struct {
  sqlite3_stmt *stmt;
} objc2_sqlite_stmt_t;

static void objc2_sqlite_db_set_error(objc2_sqlite_db_t *box, const char *msg) {
  if (box == NULL) {
    return;
  }
  if (box->last_error != NULL) {
    free(box->last_error);
    box->last_error = NULL;
  }
  if (msg != NULL) {
    size_t len = strlen(msg);
    char *copy = (char *)malloc(len + 1);
    if (copy != NULL) {
      memcpy(copy, msg, len + 1);
      box->last_error = copy;
    }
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
  }
}

static void objc2_sqlite_stmt_finalize_gc(void *self) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)self;
  if (box != NULL && box->stmt != NULL) {
    sqlite3_finalize(box->stmt);
    box->stmt = NULL;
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
  box->db = NULL;
  box->last_error = NULL;

  const char *path =
      path_cstr != NULL ? (const char *)path_cstr : "";
  int flags = readonly != 0
                  ? SQLITE_OPEN_READONLY
                  : (SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE);
  sqlite3 *db = NULL;
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = sqlite3_open_v2(path, &db, flags, NULL);
    if (rc != SQLITE_OK) {
      const char *msg = db != NULL ? sqlite3_errmsg(db) : sqlite3_errstr(rc);
      objc2_sqlite_db_set_error(box, msg);
      if (db != NULL) {
        sqlite3_close_v2(db);
        db = NULL;
      }
    }
  }
  if (rc != SQLITE_OK) {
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
  if (box->db != NULL) {
    sqlite3 *db = box->db;
    box->db = NULL;
    OBJC2_GIL_RELEASE_SCOPE;
    sqlite3_close_v2(db);
  }
  objc2_sqlite_db_set_error(box, NULL);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_exec(void *raw_db, moonbit_bytes_t sql_cstr) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL || box->db == NULL) {
    objc2_sqlite_db_set_error(box, "database is closed");
    return SQLITE_MISUSE;
  }
  objc2_sqlite_db_set_error(box, NULL);
  const char *sql = sql_cstr != NULL ? (const char *)sql_cstr : "";
  char *errmsg = NULL;
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = sqlite3_exec(box->db, sql, NULL, NULL, &errmsg);
  }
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
  sbox->stmt = NULL;

  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL || box->db == NULL) {
    objc2_sqlite_db_set_error(box, "database is closed");
    if (out_rc != NULL) *out_rc = SQLITE_MISUSE;
    return sbox;
  }
  objc2_sqlite_db_set_error(box, NULL);

  const char *sql = sql_cstr != NULL ? (const char *)sql_cstr : "";
  int32_t raw_len =
      sql_cstr != NULL ? (int32_t)Moonbit_array_length(sql_cstr) : 0;
  int n_byte = raw_len > 0 ? (int)(raw_len - 1) : 0;
  sqlite3_stmt *stmt = NULL;
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = sqlite3_prepare_v2(box->db, sql, n_byte, &stmt, NULL);
    if (rc != SQLITE_OK) {
      objc2_sqlite_db_set_error(box, sqlite3_errmsg(box->db));
      if (stmt != NULL) {
        sqlite3_finalize(stmt);
        stmt = NULL;
      }
    }
  }
  if (rc != SQLITE_OK) {
    if (out_rc != NULL) *out_rc = (int32_t)rc;
    return sbox;
  }
  if (stmt == NULL) {
    objc2_sqlite_db_set_error(box, "empty SQL statement");
    if (out_rc != NULL) *out_rc = SQLITE_MISUSE;
    return sbox;
  }
  sbox->stmt = stmt;
  if (out_rc != NULL) *out_rc = SQLITE_OK;
  return sbox;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_changes(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL || box->db == NULL) {
    return 0;
  }
  return (int32_t)sqlite3_changes(box->db);
}

MOONBIT_FFI_EXPORT
int64_t objc2_sqlite3_last_insert_rowid(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL || box->db == NULL) {
    return 0;
  }
  return (int64_t)sqlite3_last_insert_rowid(box->db);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_db_errmsg(void *raw_db) {
  objc2_sqlite_db_t *box = (objc2_sqlite_db_t *)raw_db;
  if (box == NULL) {
    return objc2_sqlite_copy_cstr("database is closed");
  }
  if (box->last_error != NULL) {
    return objc2_sqlite_copy_cstr(box->last_error);
  }
  if (box->db == NULL) {
    return objc2_sqlite_copy_cstr("database is closed");
  }
  return objc2_sqlite_copy_cstr(sqlite3_errmsg(box->db));
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_stmt_errmsg(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return objc2_sqlite_copy_cstr("statement is finalized");
  }
  sqlite3 *db = sqlite3_db_handle(box->stmt);
  if (db == NULL) {
    return objc2_sqlite_copy_cstr("database is closed");
  }
  return objc2_sqlite_copy_cstr(sqlite3_errmsg(db));
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_null(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  return (int32_t)sqlite3_bind_null(box->stmt, (int)index);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_int64(void *raw_stmt, int32_t index, int64_t val) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  return (int32_t)sqlite3_bind_int64(box->stmt, (int)index, (sqlite3_int64)val);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_double(void *raw_stmt, int32_t index, double val) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  return (int32_t)sqlite3_bind_double(box->stmt, (int)index, val);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_text(void *raw_stmt, int32_t index,
                                moonbit_bytes_t utf8) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  int32_t len = utf8 != NULL ? (int32_t)Moonbit_array_length(utf8) : 0;
  const char *ptr = (utf8 != NULL && len > 0) ? (const char *)utf8 : "";
  return (int32_t)sqlite3_bind_text(box->stmt, (int)index, ptr, (int)len,
                                     SQLITE_TRANSIENT);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_bind_blob(void *raw_stmt, int32_t index,
                                moonbit_bytes_t blob) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  int32_t len = blob != NULL ? (int32_t)Moonbit_array_length(blob) : 0;
  const void *ptr = (blob != NULL && len > 0) ? (const void *)blob : (const void *)"";
  return (int32_t)sqlite3_bind_blob(box->stmt, (int)index, ptr, (int)len,
                                     SQLITE_TRANSIENT);
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_step(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = sqlite3_step(box->stmt);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_reset(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_MISUSE;
  }
  int rc;
  {
    OBJC2_GIL_RELEASE_SCOPE;
    rc = sqlite3_reset(box->stmt);
  }
  return (int32_t)rc;
}

MOONBIT_FFI_EXPORT
void objc2_sqlite3_finalize(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL) {
    return;
  }
  if (box->stmt != NULL) {
    sqlite3_stmt *stmt = box->stmt;
    box->stmt = NULL;
    OBJC2_GIL_RELEASE_SCOPE;
    sqlite3_finalize(stmt);
  }
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_column_count(void *raw_stmt) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return 0;
  }
  return (int32_t)sqlite3_column_count(box->stmt);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_name(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  return objc2_sqlite_copy_cstr(sqlite3_column_name(box->stmt, (int)index));
}

MOONBIT_FFI_EXPORT
int32_t objc2_sqlite3_column_type(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return SQLITE_NULL;
  }
  return (int32_t)sqlite3_column_type(box->stmt, (int)index);
}

MOONBIT_FFI_EXPORT
int64_t objc2_sqlite3_column_int64(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return 0;
  }
  return (int64_t)sqlite3_column_int64(box->stmt, (int)index);
}

MOONBIT_FFI_EXPORT
double objc2_sqlite3_column_double(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return 0.0;
  }
  return sqlite3_column_double(box->stmt, (int)index);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_text(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  const unsigned char *text = sqlite3_column_text(box->stmt, (int)index);
  int len = sqlite3_column_bytes(box->stmt, (int)index);
  if (text == NULL || len <= 0) {
    return moonbit_make_bytes(0, 0);
  }
  return objc2_sqlite_copy_bytes(text, (int32_t)len);
}

MOONBIT_FFI_EXPORT
moonbit_bytes_t objc2_sqlite3_column_blob(void *raw_stmt, int32_t index) {
  objc2_sqlite_stmt_t *box = (objc2_sqlite_stmt_t *)raw_stmt;
  if (box == NULL || box->stmt == NULL) {
    return moonbit_make_bytes(0, 0);
  }
  const void *blob = sqlite3_column_blob(box->stmt, (int)index);
  int len = sqlite3_column_bytes(box->stmt, (int)index);
  if (blob == NULL || len <= 0) {
    return moonbit_make_bytes(0, 0);
  }
  return objc2_sqlite_copy_bytes(blob, (int32_t)len);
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
