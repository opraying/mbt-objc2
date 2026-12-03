///|
/// - **Overlay**: c-procedural
///
/// SQLite3 C library bindings (`<sqlite3.h>`, `-lsqlite3` on Apple targets).

///|
/// SQLite fundamental column type codes (`sqlite3_column_type`).
pub const SQLITE_INTEGER : Int32 = 1

///|
pub const SQLITE_FLOAT : Int32 = 2

///|
pub const SQLITE_TEXT : Int32 = 3

///|
pub const SQLITE_BLOB : Int32 = 4

///|
pub const SQLITE_NULL : Int32 = 5

///|
const SQLITE_OK : Int32 = 0

///|
const SQLITE_ROW : Int32 = 100

///|
const SQLITE_DONE : Int32 = 101

///|
/// Error raised by `Sqlite3` operations when SQLite returns a failure code.
pub suberror SqliteError {
  SqliteError(code~ : Int32, message~ : String)
}

///|
pub impl Show for SqliteError with fn output(self, logger) {
  let SqliteError(code~, message~) = self
  logger.write_string("SqliteError(\{code}): \{message}")
}

///|
pub extend SqliteError with Show::{output, to_string}

///|
type RawDb

///|
type RawStmt

///|
/// An open SQLite3 database connection (`sqlite3 *`).
pub struct Database {
  priv raw : RawDb
}

///|
/// A compiled SQLite3 prepared statement (`sqlite3_stmt *`).
pub struct Statement {
  priv raw : RawStmt
  priv db : Database
}

///|
extern "C" fn objc2_sqlite3_version_ffi() -> Bytes = "objc2_sqlite3_version"

///|
#borrow(path_cstr, out_rc)
extern "C" fn objc2_sqlite3_open_ffi(
  path_cstr : Bytes,
  read_only : Int32,
  out_rc : FixedArray[Int32],
) -> RawDb = "objc2_sqlite3_open"

///|
#borrow(db)
extern "C" fn objc2_sqlite3_close_ffi(db : RawDb) -> Unit = "objc2_sqlite3_close"

///|
#borrow(db, sql_cstr)
extern "C" fn objc2_sqlite3_exec_ffi(db : RawDb, sql_cstr : Bytes) -> Int32 = "objc2_sqlite3_exec"

///|
#borrow(db, sql_cstr, out_rc)
extern "C" fn objc2_sqlite3_prepare_ffi(
  db : RawDb,
  sql_cstr : Bytes,
  out_rc : FixedArray[Int32],
) -> RawStmt = "objc2_sqlite3_prepare"

///|
#borrow(db)
extern "C" fn objc2_sqlite3_changes_ffi(db : RawDb) -> Int32 = "objc2_sqlite3_changes"

///|
#borrow(db)
extern "C" fn objc2_sqlite3_last_insert_rowid_ffi(db : RawDb) -> Int64 = "objc2_sqlite3_last_insert_rowid"

///|
#borrow(db)
extern "C" fn objc2_sqlite3_db_errmsg_ffi(db : RawDb) -> Bytes = "objc2_sqlite3_db_errmsg"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_stmt_errmsg_ffi(stmt : RawStmt) -> Bytes = "objc2_sqlite3_stmt_errmsg"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_bind_null_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Int32 = "objc2_sqlite3_bind_null"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_bind_int64_ffi(
  stmt : RawStmt,
  index : Int32,
  value : Int64,
) -> Int32 = "objc2_sqlite3_bind_int64"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_bind_double_ffi(
  stmt : RawStmt,
  index : Int32,
  value : Double,
) -> Int32 = "objc2_sqlite3_bind_double"

///|
#borrow(stmt, utf8)
extern "C" fn objc2_sqlite3_bind_text_ffi(
  stmt : RawStmt,
  index : Int32,
  utf8 : Bytes,
) -> Int32 = "objc2_sqlite3_bind_text"

///|
#borrow(stmt, blob)
extern "C" fn objc2_sqlite3_bind_blob_ffi(
  stmt : RawStmt,
  index : Int32,
  blob : Bytes,
) -> Int32 = "objc2_sqlite3_bind_blob"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_step_ffi(stmt : RawStmt) -> Int32 = "objc2_sqlite3_step"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_reset_ffi(stmt : RawStmt) -> Int32 = "objc2_sqlite3_reset"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_finalize_ffi(stmt : RawStmt) -> Unit = "objc2_sqlite3_finalize"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_count_ffi(stmt : RawStmt) -> Int32 = "objc2_sqlite3_column_count"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_name_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Bytes = "objc2_sqlite3_column_name"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_type_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Int32 = "objc2_sqlite3_column_type"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_int64_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Int64 = "objc2_sqlite3_column_int64"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_double_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Double = "objc2_sqlite3_column_double"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_text_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Bytes = "objc2_sqlite3_column_text"

///|
#borrow(stmt)
extern "C" fn objc2_sqlite3_column_blob_ffi(
  stmt : RawStmt,
  index : Int32,
) -> Bytes = "objc2_sqlite3_column_blob"

///|
fn string_to_utf8(s : String, nul_terminate~ : Bool) -> Bytes {
  if nul_terminate {
    return @Objc2Runtime.cstring(s)
  }
  let buf : Array[Byte] = []
  for ch in s {
    let cp = ch.to_int()
    if cp <= 0x7F {
      buf.push(cp.to_byte())
    } else if cp <= 0x7FF {
      buf.push((0xC0 | (cp >> 6)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    } else if cp <= 0xFFFF {
      buf.push((0xE0 | (cp >> 12)).to_byte())
      buf.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    } else {
      buf.push((0xF0 | (cp >> 18)).to_byte())
      buf.push((0x80 | ((cp >> 12) & 0x3F)).to_byte())
      buf.push((0x80 | ((cp >> 6) & 0x3F)).to_byte())
      buf.push((0x80 | (cp & 0x3F)).to_byte())
    }
  }
  if nul_terminate {
    buf.push(b'\x00')
  }
  Bytes::from_array(buf[:])
}

///|
fn utf8_bytes_to_string(bytes : Bytes) -> String {
  let len = bytes.length()
  if len == 0 {
    return ""
  }
  let sb = StringBuilder()
  let mut i = 0
  while i < len {
    let b0 = bytes[i].to_int()
    if b0 < 0x80 {
      sb.write_char(Int32::unsafe_to_char(b0))
      i = i + 1
    } else if b0 >= 0xC2 && b0 <= 0xDF && i + 1 < len {
      let b1 = bytes[i + 1].to_int()
      if (b1 & 0xC0) == 0x80 {
        let cp = ((b0 & 0x1F) << 6) | (b1 & 0x3F)
        sb.write_char(Int32::unsafe_to_char(cp))
        i = i + 2
      } else {
        sb.write_char('\uFFFD')
        i = i + 1
      }
    } else if b0 >= 0xE0 && b0 <= 0xEF && i + 2 < len {
      let b1 = bytes[i + 1].to_int()
      let b2 = bytes[i + 2].to_int()
      if (b1 & 0xC0) == 0x80 &&
        (b2 & 0xC0) == 0x80 &&
        !(b0 == 0xE0 && b1 < 0xA0) &&
        !(b0 == 0xED && b1 >= 0xA0) {
        let cp = ((b0 & 0x0F) << 12) | ((b1 & 0x3F) << 6) | (b2 & 0x3F)
        sb.write_char(Int32::unsafe_to_char(cp))
        i = i + 3
      } else {
        sb.write_char('\uFFFD')
        i = i + 1
      }
    } else if b0 >= 0xF0 && b0 <= 0xF4 && i + 3 < len {
      let b1 = bytes[i + 1].to_int()
      let b2 = bytes[i + 2].to_int()
      let b3 = bytes[i + 3].to_int()
      if (b1 & 0xC0) == 0x80 &&
        (b2 & 0xC0) == 0x80 &&
        (b3 & 0xC0) == 0x80 &&
        !(b0 == 0xF0 && b1 < 0x90) &&
        !(b0 == 0xF4 && b1 > 0x8F) {
        let cp = ((b0 & 0x07) << 18) |
          ((b1 & 0x3F) << 12) |
          ((b2 & 0x3F) << 6) |
          (b3 & 0x3F)
        sb.write_char(Int32::unsafe_to_char(cp))
        i = i + 4
      } else {
        sb.write_char('\uFFFD')
        i = i + 1
      }
    } else {
      sb.write_char('\uFFFD')
      i = i + 1
    }
  }
  sb.to_string()
}

///|
/// Return the runtime SQLite library version string (`sqlite3_libversion`).
pub fn sqlite_version() -> String {
  utf8_bytes_to_string(objc2_sqlite3_version_ffi())
}

///|
fn open_with_mode(
  path : String,
  read_only : Int32,
) -> Database raise SqliteError {
  let out_rc = FixedArray::make(1, 0)
  let raw = objc2_sqlite3_open_ffi(
    string_to_utf8(path, nul_terminate=true),
    read_only,
    out_rc,
  )
  let rc = out_rc[0]
  if rc != SQLITE_OK {
    let msg = utf8_bytes_to_string(objc2_sqlite3_db_errmsg_ffi(raw))
    raise SqliteError(code=rc, message=msg)
  }
  { raw, }
}

///|
/// Open (or create) a read-write SQLite database at `path`.
pub fn Database::open(path : String) -> Database raise SqliteError {
  open_with_mode(path, 0)
}

///|
/// Open an existing SQLite database at `path` in read-only mode.
pub fn Database::open_readonly(path : String) -> Database raise SqliteError {
  open_with_mode(path, 1)
}

///|
/// Open a transient in-memory SQLite database (`:memory:`).
pub fn Database::open_memory() -> Database raise SqliteError {
  open_with_mode(":memory:", 0)
}

///|
/// Close `self` (`sqlite3_close_v2`). Idempotent.
pub fn Database::close(self : Database) -> Unit {
  objc2_sqlite3_close_ffi(self.raw)
}

///|
/// Execute one or more semicolon-separated SQL statements (`sqlite3_exec`).
pub fn Database::exec(self : Database, sql : String) -> Unit raise SqliteError {
  let rc = objc2_sqlite3_exec_ffi(
    self.raw,
    string_to_utf8(sql, nul_terminate=true),
  )
  if rc != SQLITE_OK {
    raise SqliteError(code=rc, message=self.errmsg())
  }
}

///|
/// Compile a SQL statement into a prepared `Statement` (`sqlite3_prepare_v2`).
pub fn Database::prepare(
  self : Database,
  sql : String,
) -> Statement raise SqliteError {
  let out_rc = FixedArray::make(1, 0)
  let raw = objc2_sqlite3_prepare_ffi(
    self.raw,
    string_to_utf8(sql, nul_terminate=true),
    out_rc,
  )
  let rc = out_rc[0]
  if rc != SQLITE_OK {
    raise SqliteError(code=rc, message=self.errmsg())
  }
  { raw, db: self, }
}

///|
/// Number of rows modified by the most recent `INSERT`/`UPDATE`/`DELETE`.
pub fn Database::changes(self : Database) -> Int32 {
  objc2_sqlite3_changes_ffi(self.raw)
}

///|
/// Rowid of the most recent successful `INSERT` on `self`.
pub fn Database::last_insert_rowid(self : Database) -> Int64 {
  objc2_sqlite3_last_insert_rowid_ffi(self.raw)
}

///|
/// English-language error message for the most recent failed call on `self`.
pub fn Database::errmsg(self : Database) -> String {
  utf8_bytes_to_string(objc2_sqlite3_db_errmsg_ffi(self.raw))
}

///|
fn Statement::check_rc(self : Statement, rc : Int32) -> Unit raise SqliteError {
  if rc != SQLITE_OK {
    let msg = utf8_bytes_to_string(objc2_sqlite3_stmt_errmsg_ffi(self.raw))
    raise SqliteError(code=rc, message=msg)
  }
}

///|
/// Bind SQL `NULL` to 1-based parameter `index`.
pub fn Statement::bind_null(
  self : Statement,
  index : Int32,
) -> Unit raise SqliteError {
  self.check_rc(objc2_sqlite3_bind_null_ffi(self.raw, index))
}

///|
/// Bind a 64-bit signed integer to 1-based parameter `index`.
pub fn Statement::bind_int64(
  self : Statement,
  index : Int32,
  value : Int64,
) -> Unit raise SqliteError {
  self.check_rc(objc2_sqlite3_bind_int64_ffi(self.raw, index, value))
}

///|
/// Bind a 64-bit IEEE-754 float to 1-based parameter `index`.
pub fn Statement::bind_double(
  self : Statement,
  index : Int32,
  value : Double,
) -> Unit raise SqliteError {
  self.check_rc(objc2_sqlite3_bind_double_ffi(self.raw, index, value))
}

///|
/// Bind a UTF-8 string to 1-based parameter `index`.
pub fn Statement::bind_text(
  self : Statement,
  index : Int32,
  value : String,
) -> Unit raise SqliteError {
  let utf8 = string_to_utf8(value, nul_terminate=false)
  self.check_rc(objc2_sqlite3_bind_text_ffi(self.raw, index, utf8))
}

///|
/// Bind a binary blob (`Bytes`) to 1-based parameter `index`.
pub fn Statement::bind_blob(
  self : Statement,
  index : Int32,
  value : Bytes,
) -> Unit raise SqliteError {
  self.check_rc(objc2_sqlite3_bind_blob_ffi(self.raw, index, value))
}

///|
/// Evaluate one step of `self`. Returns `true` when a row is ready
/// (`SQLITE_ROW`), or `false` when execution finished (`SQLITE_DONE`).
pub fn Statement::step(self : Statement) -> Bool raise SqliteError {
  ignore(self.db)
  let rc = objc2_sqlite3_step_ffi(self.raw)
  if rc == SQLITE_ROW {
    true
  } else if rc == SQLITE_DONE {
    false
  } else {
    let msg = utf8_bytes_to_string(objc2_sqlite3_stmt_errmsg_ffi(self.raw))
    raise SqliteError(code=rc, message=msg)
  }
}

///|
/// Reset `self` back to its initial state so it can be re-executed.
pub fn Statement::reset(self : Statement) -> Unit raise SqliteError {
  self.check_rc(objc2_sqlite3_reset_ffi(self.raw))
}

///|
/// Finalize `self` (`sqlite3_finalize`). Idempotent.
pub fn Statement::finalize(self : Statement) -> Unit {
  objc2_sqlite3_finalize_ffi(self.raw)
}

///|
/// Number of columns in the result set of `self`.
pub fn Statement::column_count(self : Statement) -> Int32 {
  objc2_sqlite3_column_count_ffi(self.raw)
}

///|
/// Name of 0-based result column `index`.
pub fn Statement::column_name(self : Statement, index : Int32) -> String {
  utf8_bytes_to_string(objc2_sqlite3_column_name_ffi(self.raw, index))
}

///|
/// SQLite datatype code of 0-based result column `index`
/// (`SQLITE_INTEGER=1`, `SQLITE_FLOAT=2`, `SQLITE_TEXT=3`, `SQLITE_BLOB=4`, `SQLITE_NULL=5`).
pub fn Statement::column_type(self : Statement, index : Int32) -> Int32 {
  objc2_sqlite3_column_type_ffi(self.raw, index)
}

///|
/// Read 0-based result column `index` as `Int64`.
pub fn Statement::column_int64(self : Statement, index : Int32) -> Int64 {
  objc2_sqlite3_column_int64_ffi(self.raw, index)
}

///|
/// Read 0-based result column `index` as `Double`.
pub fn Statement::column_double(self : Statement, index : Int32) -> Double {
  objc2_sqlite3_column_double_ffi(self.raw, index)
}

///|
/// Read 0-based result column `index` as UTF-8 `String`.
pub fn Statement::column_text(self : Statement, index : Int32) -> String {
  utf8_bytes_to_string(objc2_sqlite3_column_text_ffi(self.raw, index))
}

///|
/// Read 0-based result column `index` as `Bytes`.
pub fn Statement::column_blob(self : Statement, index : Int32) -> Bytes {
  objc2_sqlite3_column_blob_ffi(self.raw, index)
}
