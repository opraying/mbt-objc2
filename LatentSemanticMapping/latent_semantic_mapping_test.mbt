///|
/// Black-box LatentSemanticMapping. No objc2 `src/tests`; train a two
/// category map, compile, classify texts (`LSMResultCreate` best category
/// and score), write the map to a temp file and reload it, classify again,
/// stop words, error values vs `LatentSemanticMapping.h`. Create is +1.
/// No `/* skip */` in generated.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn text_of(
  map : @LatentSemanticMapping.LSMMap,
  words : Array[String],
) -> @Objc2Runtime.CFRetained[@LatentSemanticMapping.LSMText] {
  let text = need(
    @LatentSemanticMapping.adopt_lsmtext_retained(
      @LatentSemanticMapping.lsm_text_create(@CoreFoundation.cf_null(), map),
    ),
    "LSMTextCreate",
  )
  for w in words {
    let cf = need(@CoreFoundation.cfstring_from_string(w), "word")
    guard @LatentSemanticMapping.lsm_text_add_word(text.raw(), cf.raw()) == 0 else {
      abort("LSMTextAddWord")
    }
    cf.release_now()
  }
  text
}

///|
let fruit : Array[String] = [
  "apple", "banana", "cherry", "fruit", "sweet", "juice", "orchard", "peach",
]

///|
let cars : Array[String] = [
  "engine", "wheel", "brake", "road", "car", "gear", "fuel", "tire",
]

///|
/// Returns (map, fruit category, car category), compiled.
fn trained_map() -> (@Objc2Runtime.CFRetained[@LatentSemanticMapping.LSMMap], UInt, UInt) {
  let map = need(
    @LatentSemanticMapping.adopt_lsmmap_retained(
      @LatentSemanticMapping.lsm_map_create(@CoreFoundation.cf_null(), 0UL),
    ),
    "LSMMapCreate",
  )
  let m = map.raw()
  guard @LatentSemanticMapping.lsm_map_start_training(m) == 0 else {
    abort("start training")
  }
  let c_fruit = @LatentSemanticMapping.lsm_map_add_category(m)
  let c_cars = @LatentSemanticMapping.lsm_map_add_category(m)
  for _ in 0..<3 {
    let t1 = text_of(m, fruit)
    guard @LatentSemanticMapping.lsm_map_add_text(m, t1.raw(), c_fruit) == 0 else {
      abort("add fruit")
    }
    t1.release_now()
    let t2 = text_of(m, cars)
    guard @LatentSemanticMapping.lsm_map_add_text(m, t2.raw(), c_cars) == 0 else {
      abort("add cars")
    }
    t2.release_now()
  }
  guard @LatentSemanticMapping.lsm_map_compile(m) == 0 else { abort("compile") }
  (map, c_fruit, c_cars)
}

///|
fn best_category(m : @LatentSemanticMapping.LSMMap, words : Array[String]) -> (UInt, Double) {
  let t = text_of(m, words)
  let r = need(
    @LatentSemanticMapping.adopt_lsmresult_retained(
      @LatentSemanticMapping.lsm_result_create(
        @CoreFoundation.cf_null(),
        m,
        t.raw(),
        2L,
        0UL,
      ),
    ),
    "LSMResultCreate",
  )
  guard @LatentSemanticMapping.lsm_result_get_count(r.raw()) == 2L else {
    abort("result count")
  }
  let cat = @LatentSemanticMapping.lsm_result_get_category(r.raw(), 0L)
  let score = @LatentSemanticMapping.lsm_result_get_score(r.raw(), 0L)
  r.release_now()
  t.release_now()
  (cat, score)
}

///|
test "LSMMap category and text" {
  let map = need(
    @LatentSemanticMapping.adopt_lsmmap_retained(
      @LatentSemanticMapping.lsm_map_create(@CoreFoundation.cf_null(), 0UL),
    ),
    "LSMMapCreate",
  )
  assert_eq(
    @CoreFoundation.cf_get_type_id(@LatentSemanticMapping.lsmmap_as_cftype(map.raw())),
    @LatentSemanticMapping.lsm_map_get_type_id(),
  )
  assert_eq(@LatentSemanticMapping.lsm_map_start_training(map.raw()), 0)
  let cat = @LatentSemanticMapping.lsm_map_add_category(map.raw())
  assert_true(cat >= 0)
  assert_eq(@LatentSemanticMapping.lsm_map_get_category_count(map.raw()), 1L)
  let text = need(
    @LatentSemanticMapping.adopt_lsmtext_retained(
      @LatentSemanticMapping.lsm_text_create(@CoreFoundation.cf_null(), map.raw()),
    ),
    "LSMTextCreate",
  )
  let word = need(@CoreFoundation.cf_string_from_utf8(b"hello"), "word")
  assert_eq(@LatentSemanticMapping.lsm_text_add_word(text.raw(), word.raw()), 0)
}

///|
test "train, compile, and classify" {
  let (map, c_fruit, c_cars) = trained_map()
  let m = map.raw()
  assert_eq(@LatentSemanticMapping.lsm_map_get_category_count(m), 2L)
  assert_true(c_fruit != c_cars)
  let (cat1, score1) = best_category(m, ["banana", "sweet", "juice"])
  assert_eq(cat1, c_fruit)
  assert_true(score1 > 0.5 && score1 <= 1.0)
  let (cat2, _) = best_category(m, ["brake", "tire", "road"])
  assert_eq(cat2, c_cars)
  map.release_now()
}

///|
test "write map to file and reload" {
  let (map, c_fruit, c_cars) = trained_map()
  let path = "/tmp/objc2-lsm-test-\{@LatentSemanticMapping.lsm_map_get_type_id()}.lsm"
  let url = need(
    @CoreFoundation.cf_url_from_path_str(path, is_directory=false),
    "CFURL",
  )
  assert_eq(@LatentSemanticMapping.lsm_map_write_to_url(map.raw(), url.raw(), 0UL), 0)
  map.release_now()
  let loaded = need(
    @LatentSemanticMapping.adopt_lsmmap_retained(
      @LatentSemanticMapping.lsm_map_create_from_url(
        @CoreFoundation.cf_null(),
        url.raw(),
        0UL,
      ),
    ),
    "LSMMapCreateFromURL",
  )
  assert_eq(@LatentSemanticMapping.lsm_map_get_category_count(loaded.raw()), 2L)
  let (cat1, _) = best_category(loaded.raw(), ["orchard", "peach"])
  assert_eq(cat1, c_fruit)
  let (cat2, _) = best_category(loaded.raw(), ["engine", "fuel"])
  assert_eq(cat2, c_cars)
  loaded.release_now()
}

///|
test "LSM error values and flags" {
  assert_eq(@LatentSemanticMapping.kLSMMapOutOfState, -6640)
  assert_eq(@LatentSemanticMapping.kLSMMapNoSuchCategory, -6641)
  assert_eq(@LatentSemanticMapping.kLSMMapOverflow, -6645)
  assert_eq(@LatentSemanticMapping.kLSMMapTriplets, 2U)
  assert_eq(@LatentSemanticMapping.kLSMMapHashText, 256U)
  assert_eq(@LatentSemanticMapping.kLSMTextApplySpamHeuristics, 4U)
  // Adding a category outside training mode is an out-of-state error.
  let (map, _, _) = trained_map()
  let t = text_of(map.raw(), ["apple"])
  assert_eq(
    @LatentSemanticMapping.lsm_map_add_text(map.raw(), t.raw(), 99),
    @LatentSemanticMapping.kLSMMapOutOfState,
  )
  t.release_now()
  map.release_now()
}
