///|
test "Sqlite3 version, open_memory, exec, changes, and last_insert_rowid" {
  let ver = @Sqlite3.sqlite_version()
  assert_true(ver.length() > 0)

  let db = @Sqlite3.Database::open_memory()
  defer db.close()

  db.exec(
    "CREATE TABLE items (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, qty INTEGER);",
  )
  db.exec("INSERT INTO items (name, qty) VALUES ('alpha', 10);")
  assert_eq(db.changes(), 1)
  assert_eq(db.last_insert_rowid(), 1L)

  db.exec("INSERT INTO items (name, qty) VALUES ('beta', 20), ('gamma', 30);")
  assert_eq(db.changes(), 2)
  assert_eq(db.last_insert_rowid(), 3L)

  db.exec("UPDATE items SET qty = qty + 1 WHERE qty >= 20;")
  assert_eq(db.changes(), 2)
}

///|
test "Sqlite3 prepared statement Int64/Double/String/Bytes/NULL roundtrip and reset" {
  let db = @Sqlite3.Database::open_memory()
  defer db.close()

  db.exec(
    "CREATE TABLE records (id INTEGER PRIMARY KEY, i INTEGER, f REAL, t TEXT, b BLOB, n TEXT);",
  )

  let ins = db.prepare(
    "INSERT INTO records (id, i, f, t, b, n) VALUES (?1, ?2, ?3, ?4, ?5, ?6);",
  )
  defer ins.finalize()

  let payload = b"\x00\x01\xFE\xFFhello\x00world"
  ins.bind_int64(1, 1L)
  ins.bind_int64(2, -9223372036854775807L)
  ins.bind_double(3, 3.141592653589793)
  ins.bind_text(4, "hello 世界 🚀")
  ins.bind_blob(5, payload)
  ins.bind_null(6)
  assert_false(ins.step())

  // Re-bind and insert a second row with empty text and empty blob
  ins.reset()
  ins.bind_int64(1, 2L)
  ins.bind_int64(2, 42L)
  ins.bind_double(3, -0.5)
  ins.bind_text(4, "")
  ins.bind_blob(5, Bytes::new(0))
  ins.bind_null(6)
  assert_false(ins.step())

  let sel = db.prepare("SELECT id, i, f, t, b, n FROM records ORDER BY id;")
  defer sel.finalize()

  assert_eq(sel.column_count(), 6)
  assert_eq(sel.column_name(0), "id")
  assert_eq(sel.column_name(1), "i")
  assert_eq(sel.column_name(2), "f")
  assert_eq(sel.column_name(3), "t")
  assert_eq(sel.column_name(4), "b")
  assert_eq(sel.column_name(5), "n")

  assert_true(sel.step())
  assert_eq(sel.column_type(0), @Sqlite3.SQLITE_INTEGER)
  assert_eq(sel.column_type(1), @Sqlite3.SQLITE_INTEGER)
  assert_eq(sel.column_type(2), @Sqlite3.SQLITE_FLOAT)
  assert_eq(sel.column_type(3), @Sqlite3.SQLITE_TEXT)
  assert_eq(sel.column_type(4), @Sqlite3.SQLITE_BLOB)
  assert_eq(sel.column_type(5), @Sqlite3.SQLITE_NULL)

  assert_eq(sel.column_int64(0), 1L)
  assert_eq(sel.column_int64(1), -9223372036854775807L)
  assert_eq(sel.column_double(2), 3.141592653589793)
  assert_eq(sel.column_text(3), "hello 世界 🚀")
  assert_eq(sel.column_blob(4), payload)
  assert_eq(sel.column_text(5), "")
  assert_eq(sel.column_blob(5), Bytes::new(0))

  assert_true(sel.step())
  assert_eq(sel.column_int64(0), 2L)
  assert_eq(sel.column_int64(1), 42L)
  assert_eq(sel.column_double(2), -0.5)
  assert_eq(sel.column_type(3), @Sqlite3.SQLITE_TEXT)
  assert_eq(sel.column_text(3), "")
  assert_eq(sel.column_type(4), @Sqlite3.SQLITE_BLOB)
  assert_eq(sel.column_blob(4), Bytes::new(0))
  assert_eq(sel.column_type(5), @Sqlite3.SQLITE_NULL)

  assert_false(sel.step())
}

///|
test "Sqlite3 invalid SQL and closed/finalized error handling" {
  let db = @Sqlite3.Database::open_memory()
  let exec_err = try {
    db.exec("SELECT * FROM missing_table;")
    None
  } catch {
    @Sqlite3.SqliteError(code~, message~) => Some((code, message))
  }
  match exec_err {
    Some((code, msg)) => {
      assert_true(code != 0)
      assert_true(msg.contains("missing_table"))
      assert_true(db.errmsg().length() > 0)
    }
    None => abort("expected SqliteError for missing_table")
  }

  let prep_err = try {
    ignore(db.prepare("SYNTAX ERROR HERE ???"))
    None
  } catch {
    @Sqlite3.SqliteError(code~, message~) => Some((code, message))
  }
  match prep_err {
    Some((code, msg)) => {
      assert_true(code != 0)
      assert_true(msg.length() > 0)
    }
    None => abort("expected SqliteError for invalid SQL")
  }

  // Finalizing twice is safe; stepping finalized statement raises SqliteError
  let stmt = db.prepare("SELECT 1;")
  stmt.finalize()
  stmt.finalize()
  let step_after_finalize = try {
    ignore(stmt.step())
    false
  } catch {
    @Sqlite3.SqliteError(code~, ..) => code != 0
  }
  assert_true(step_after_finalize)

  // Closing twice is safe; exec on closed db raises SqliteError
  db.close()
  db.close()
  let exec_after_close = try {
    db.exec("SELECT 1;")
    false
  } catch {
    @Sqlite3.SqliteError(code~, ..) => code != 0
  }
  assert_true(exec_after_close)
}

///|
test "Sqlite3 open file persistence and open_readonly" {
  let tmp_dir = @Foundation.ns_temporary_directory()
  let sep = if tmp_dir.has_suffix("/") { "" } else { "/" }
  let path = "\{tmp_dir}\{sep}objc2_sqlite3_wave20_test.sqlite"
  let fm = @Foundation.NSFileManager::default_manager()
  try {
    fm.remove_item_at_path(path)
  } catch {
    _ => ()
  }
  defer (try {
    fm.remove_item_at_path(path)
  } catch {
    _ => ()
  })

  // Missing file fails under open_readonly
  let missing_ro = try {
    let d = @Sqlite3.Database::open_readonly(path)
    d.close()
    false
  } catch {
    @Sqlite3.SqliteError(code~, ..) => code != 0
  }
  assert_true(missing_ro)

  // Create and populate file DB
  let db1 = @Sqlite3.Database::open(path)
  db1.exec("CREATE TABLE kv (k TEXT PRIMARY KEY, v TEXT);")
  let ins = db1.prepare("INSERT INTO kv (k, v) VALUES (?1, ?2);")
  ins.bind_text(1, "greeting")
  ins.bind_text(2, "persisted")
  assert_false(ins.step())
  ins.finalize()
  db1.close()

  // Reopen read-only and verify data persisted; writes must fail
  let db2 = @Sqlite3.Database::open_readonly(path)
  defer db2.close()
  let sel = db2.prepare("SELECT v FROM kv WHERE k = ?1;")
  defer sel.finalize()
  sel.bind_text(1, "greeting")
  assert_true(sel.step())
  assert_eq(sel.column_text(0), "persisted")
  assert_false(sel.step())

  let ro_write_err = try {
    db2.exec("INSERT INTO kv (k, v) VALUES ('fail', 'nope');")
    false
  } catch {
    @Sqlite3.SqliteError(code~, ..) => code != 0
  }
  assert_true(ro_write_err)
}
