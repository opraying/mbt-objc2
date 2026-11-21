// Shared helpers for the black-box tests in this package.
// One MoonBit test file per subject; this is not a separate test layer.
// port-status: accepted
///|
fn port_ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
/// Pointer identity through public API: `+[NSValue valueWithNonretainedObject:]`
/// stores the object pointer, and `-isEqualToValue:` compares those bytes.
fn port_same(a : @Foundation.NSObject, b : @Foundation.NSObject) -> Bool {
  let va = need(@Foundation.NSValue::value_with_nonretained_object(an_object=a), "va")
  let vb = need(@Foundation.NSValue::value_with_nonretained_object(an_object=b), "vb")
  va.is_equal_to_value(vb)
}

///|
fn port_i32(n : Int) -> @Foundation.NSNumber {
  need(@Foundation.NSNumber::new_i32(n), "new_i32")
}

///|
fn port_sample_array(len : Int) -> @Foundation.NSArray {
  let objs : Array[@Foundation.NSObject] = []
  for _ in 0..<len {
    objs.push(need(@Foundation.NSObject::new(), "NSObject::new"))
  }
  need(@Foundation.NSArray::from_objects(objs), "sample_array")
}

///|
fn port_sample_number_array(len : Int) -> @Foundation.NSArray {
  let objs : Array[@Foundation.NSObject] = []
  for i in 0..<len {
    objs.push(port_i32(i).as_nsobject())
  }
  need(@Foundation.NSArray::from_objects(objs), "sample_number_array")
}

///|
fn port_exc_text(exc : @Objc2Runtime.Exception) -> String {
  let sb = StringBuilder()
  for b in @Objc2Runtime.exception_message(exc) {
    sb.write_char(b.to_int().unsafe_to_char())
  }
  sb.to_string()
}

///|
fn port_str_of(o : @Foundation.NSObject?) -> String {
  @Foundation.NSString::from_object(need(o, "string object").as_object()).to_str()
}

// ---------------------------------------------------------------- array.rs

///|
fn port_sample_dict(key : String) -> @Foundation.NSDictionary {
  need(
    @Foundation.NSDictionary::from_objects(
      [port_ns(key).as_nsobject()],
      [need(@Foundation.NSObject::new(), "obj")],
    ),
    "sample_dict",
  )
}

///|
fn port_sample_mut_dict() -> @Foundation.NSMutableDictionary {
  need(
    @Foundation.NSMutableDictionary::dictionary_with_objects_for_keys_count(
      [
        need(@Foundation.NSObject::new(), "a"),
        need(@Foundation.NSObject::new(), "b"),
        need(@Foundation.NSObject::new(), "c"),
      ],
      [port_i32(1).as_nsobject(), port_i32(2).as_nsobject(), port_i32(3).as_nsobject()],
    ),
    "sample_dict",
  )
}

///|
fn port_value(bytes : Bytes, encoding : String) -> @Foundation.NSValue {
  need(@Foundation.NSValue::value_with_bytes(bytes, obj_c_type=encoding), "value")
}

///|
fn port_mdata(bytes : Bytes) -> @Foundation.NSMutableData {
  need(@Foundation.NSMutableData::from_bytes(bytes), "mutable data")
}

///|
fn port_attr(s : String) -> @Foundation.NSAttributedString {
  need(
    need(@Foundation.NSAttributedString::alloc(), "alloc").init_with_string(
      port_ns(s),
    ),
    "initWithString:",
  )
}

///|
fn port_attr_str(s : @Foundation.NSAttributedString) -> String {
  need(s.string(), "string").to_str()
}

///|
/// objc2 `tests/dictionary.rs` `base_class_builder`: a root class (no
/// NSObject) with `+new`, throwing `-doesNotRecognizeSelector:` /
/// `-forwardInvocation:` (objc2 panics there), and `-release` →
/// `object_dispose`.
fn port_base_class(name : Bytes) -> @Objc2Runtime.Class {
  let cls = need(@Objc2Runtime.define_root_class(name), "root class")
  port_add(cls, b"new", ClassNew)
  port_add(cls, b"doesNotRecognizeSelector:", DoesNotRecognizeSelector)
  port_add(cls, b"forwardInvocation:", ForwardInvocation)
  port_add(cls, b"release", ReleaseDisposes)
  cls
}

///|
fn port_add(
  cls : @Objc2Runtime.Class,
  sel : Bytes,
  imp : @Objc2Runtime.RootImp,
) -> Unit {
  if !@Objc2Runtime.root_class_add_method(
      cls,
      @Objc2Runtime.sel_register(sel),
      imp,
    ) {
    abort("class_addMethod failed")
  }
}

///|
/// objc2 `test_from_base_class`: two root instances as keys of
/// `+dictionaryWithObjects:forKeys:count:` (keys are copied, hashed and
/// compared). `Some(message)` if the send threw, `None` if the dictionary
/// was built with both entries.
fn port_from_base_class(cls : @Objc2Runtime.Class) -> String? {
  // Fake cast, as in objc2 (`type Base = NSString`): only sends matter.
  let obj1 = @Foundation.NSObject::from_object(
    need(@Objc2Runtime.class_create_instance(cls), "obj1"),
  )
  let obj2 = @Foundation.NSObject::from_object(
    need(@Objc2Runtime.class_create_instance(cls), "obj2"),
  )
  ignore(@Objc2Runtime.take_exception())
  let dict = @Foundation.NSDictionary::dictionary_with_objects_for_keys_count(
    [need(@Foundation.NSObject::new(), "v1"), need(@Foundation.NSObject::new(), "v2")],
    [obj1, obj2],
  )
  match @Objc2Runtime.take_exception() {
    Some(exc) => Some(port_exc_text(exc))
    None => {
      if need(dict, "dictionary").len() != 2L {
        abort("dictionary should hold both root-object keys")
      }
      None
    }
  }
}

///|
fn port_lt(a : String, b : String) -> Bool {
  port_ns(a).compare_to(port_ns(b)) ==
  @Foundation.NSComparisonResult::ordered_ascending()
}

///|
/// Black-box cover. Spec: `Foundation/src/tests/*.rs` on handwritten
/// entry points (`from_str`, `from_objects`, `from_bytes`, `NSRange`, …)
/// which call generated methods. Generated selectors stay available.

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

// objc2 test map
// 173 Rust #[test]s: ported 124 / covered 16 / n/a 33 / BLOCKED 0
// (decimal_number::zero is a partial port: NSDecimal is a bitfield struct, Cannot.)
// /* skip */ triage, generated/Foundation (37):
//   Cannot: `^?` function pointers (NSPointerFunctions x12, methodForSelector: /
//     instanceMethodForSelector:, sorted/sortUsingFunction: x3, invokeUsingIMP:,
//     NSCreateHashTable* / NSCreateMapTable* callback structs x4); NSDecimal
//     bitfields (NSNumber/NSDecimalNumber decimalValue, initWithDecimal:,
//     decimalNumberWithDecimal:).
//   Not yet, covered by cover API: countByEnumeratingWithState:objects:count: x2
//     -> @Objc2Runtime.FastEnumerator (NSArray::iter, NSSet::iter,
//     NSDictionary::keys_iter / objects_iter); `^@` out-arrays getObjects: /
//     getObjects:range: x2 / getObjects:andKeys:(count:) x2 -> objectAtIndex:,
//     to_objects, allKeys / allValues.
//   Not yet, no upstream test: NSInputStream getBuffer:length: (`^*`),
//     NSEnumerateHashTable / NSEnumerateMapTable (`{?=QQ^v}` returns),
//     NSSpellServerDelegate checkGrammarInString: (struct return + `id *`).
// range::test_from_range -> n/a: Rust From<Range<usize>> conversion; NSRange::new location/length are plain fields
// range::test_from_range_inverted -> n/a: Rust should_panic on From<Range> with end < start
// range::test_contains -> covered by "NSRange contains and NSValue"
// range::test_end -> covered by "NSRange contains and NSValue"
// range::test_end_large -> n/a: Rust overflow panic in NSRange::end (usize::MAX)
// tests/measurement::create -> ported "measurement: create"
// tests/proxy::dummy -> ported "proxy: dummy" (NSProxy root class now emitted)
// tests/mutable_dictionary::dict_from_mutable -> ported "mutable_dictionary: dict_from_mutable"
// tests/mutable_dictionary::test_new -> ported "mutable_dictionary: test_new"
// tests/mutable_dictionary::test_get -> ported "mutable_dictionary: test_get"
// tests/mutable_dictionary::test_to_vecs -> ported "mutable_dictionary: test_to_vecs and test_to_array"
// tests/mutable_dictionary::test_insert -> ported "mutable_dictionary: test_insert"
// tests/mutable_dictionary::test_remove -> ported "mutable_dictionary: test_remove"
// tests/mutable_dictionary::test_clear -> ported "mutable_dictionary: test_clear"
// tests/mutable_dictionary::test_to_array -> ported "mutable_dictionary: test_to_vecs and test_to_array"
// tests/mutable_dictionary::test_iter_mutation_detection -> ported "panic mutable_dictionary: test_iter_mutation_detection" (NSDictionary::keys_iter over @Objc2Runtime.FastEnumerator; raising form in "mutable_dictionary: keys_iter and objects_iter")
// tests/decimal_number::zero -> ported "decimal_number: zero" (partial: NSDecimalNumber zero == 0e0; initWithDecimal:/decimalValue take the NSDecimal bitfield struct {?=b8b4b1b1b18[8S]} — Cannot per TRANSLATOR.md, bitfields have no ABI)
// tests/number::basic -> ported "number: basic"
// tests/number::roundtrip -> ported "number: roundtrip" (i8/u8 lanes in "number: i8 and u8 lanes")
// tests/number::cast_between_types -> ported "number: cast_between_types"
// tests/number::equality -> ported "number: equality"
// tests/number::nan_equality -> ported "number: nan_equality"
// tests/number::float_int_equality -> ported "number: float_int_equality"
// tests/number::display_debug -> ported "number: display_debug" (Display only; Debug n/a)
// tests/error::basic -> ported "error: basic"
// tests/error::custom_domain -> ported "error: custom_domain"
// tests/thread::test_main_thread -> ported "thread: test_main_thread"
// tests/thread::test_not_main_thread -> ported "thread: test_not_main_thread"
// tests/thread::test_debug -> n/a: Rust Debug formatting of NSThread
// tests/bundle::try_running_functions -> ported "bundle: try_running_functions"
// tests/copying::copy -> ported "copying: copy and copy_mutable"
// tests/copying::copy_mutable -> ported "copying: copy and copy_mutable"
// tests/exception::create_and_query -> ported "exception: create_and_query" (Debug/Display n/a)
// tests/exception::unwrap -> ported "exception: unwrap"
// tests/task::class_cluster_and_wait_method -> ported "task: class_cluster_and_wait_method"
// tests/uuid::default_is_random -> covered by "NSUUID UUID is random"
// tests/uuid::test_new -> covered by "NSUUID UUID is random"
// tests/uuid::nil -> ported "uuid: nil"
// tests/uuid::test_bytes -> ported "uuid: test_bytes and display_debug"
// tests/uuid::display_debug -> ported "uuid: test_bytes and display_debug"
// tests/mutable_array::test_creation -> ported "array: test_creation"
// tests/mutable_array::test_containing_another_array -> ported "mutable_array: test_containing_another_array"
// tests/mutable_array::test_allowed_mutation_while_iterating -> ported "mutable_array: test_allowed_mutation_while_iterating"
// tests/mutable_array::test_iter_mutation_detection -> ported "panic mutable_array: test_iter_mutation_detection" (NSArray::iter over @Objc2Runtime.FastEnumerator; raising form in "mutable_array: fast enumeration iter and try_next mutation error")
// tests/mutable_array::test_threaded -> ported "mutable_array: test_threaded"
// tests/mutable_array::test_to_vec -> ported "mutable_array: test_to_vec"
// tests/mutable_array::test_sort -> ported "mutable_array: test_sort"
// tests/mutable_array::null_itemsptr -> n/a: objc2 fast-enumeration iterator internals (itemsPtr NULL panic)
// tests/data::test_bytes -> ported "data: test_bytes"
// tests/data::test_no_bytes -> ported "data: test_no_bytes"
// tests/data::test_from_vec -> n/a: Rust Vec ownership hand-off (no-copy from a Vec allocation)
// tests/data::test_debug -> n/a: Rust Debug formatting
// tests/data::test_collect -> n/a: Rust FromIterator
// tests/attributed_string::test_new -> ported "attributed_string: test_new"
// tests/attributed_string::test_string_bound_to_attributed -> ported "attributed_string: test_string_bound_to_attributed"
// tests/attributed_string::test_from_nsstring -> ported "attributed_string: test_from_nsstring"
// tests/attributed_string::test_copy -> ported "attributed_string: test_copy"
// tests/attributed_string::test_debug -> n/a: Rust Debug formatting
// tests/attributed_string::test_new_mutable -> ported "attributed_string: test_new_mutable"
// tests/attributed_string::test_copy_mutable -> ported "attributed_string: test_copy_mutable"
// tests/mutable_data::test_bytes_mut -> ported "mutable_data: test_bytes_mut"
// tests/mutable_data::test_set_len -> ported "mutable_data: test_set_len"
// tests/mutable_data::test_append -> ported "mutable_data: test_append"
// tests/mutable_data::test_replace -> ported "mutable_data: test_replace"
// tests/mutable_data::test_from_data -> ported "mutable_data: test_from_data"
// tests/mutable_data::test_with_capacity -> ported "mutable_data: test_with_capacity"
// tests/mutable_data::test_extend -> ported "mutable_data: test_extend"
// tests/string::test_equality -> covered by "NSString equality"
// tests/string::display_debug -> ported "string: display_debug" (Display only; Debug n/a)
// tests/string::test_empty -> covered by "NSString empty"
// tests/string::test_utf8 -> ported "string: test_utf8"
// tests/string::test_nul -> ported "string: test_nul"
// tests/string::test_interior_nul -> covered by "NSString from_str keeps interior NUL"
// tests/string::test_copy -> ported "string: test_copy"
// tests/string::test_copy_nsstring_is_same -> ported "string: test_copy_nsstring_is_same"
// tests/string::test_strips_first_leading_zero_width_no_break_space -> ported "string: test_strips_first_leading_zero_width_no_break_space"
// tests/string::test_hash -> ported "string: test_hash"
// tests/string::test_prefix_suffix -> ported "string: test_prefix_suffix"
// tests/string::test_cmp -> ported "string: test_cmp"
// tests/string::test_append -> ported "string: test_append"
// tests/string::test_macro -> ported "string: test_macro" (ns_string! -> NSString::of)
// tests/string::test_macro_in_unsafe -> n/a: Rust unused_unsafe lint on ns_string!
// tests/string::class_cluster_and_init_method -> ported "string: class_cluster_and_init_method"
// tests/string::toll_free_bridging -> ported "string: toll_free_bridging"
// tests/value::basic -> ported "value: basic"
// tests/value::test_equality -> ported "value: test_equality"
// tests/value::test_equality_across_types -> ported "value: test_equality_across_types"
// tests/value::test_debug -> n/a: Rust Debug formatting
// tests/value::nsrange -> covered by "NSValue geometry and checked getters"
// tests/value::nspoint -> covered by "NSValue geometry and checked getters"
// tests/value::nssize -> covered by "NSValue geometry and checked getters"
// tests/value::nsrect -> covered by "NSValue geometry and checked getters"
// tests/value::store_str -> ported "value: store_str and store_cstr"
// tests/value::store_cstr -> ported "value: store_str and store_cstr"
// tests/set::test_new -> ported "set: test_new"
// tests/set::test_from_retained_slice -> ported "set: test_from_retained_slice"
// tests/set::test_from_slice -> ported "set: test_from_retained_slice" (slice vs retained slice is a Rust ownership distinction)
// tests/set::test_len -> ported "set: test_len"
// tests/set::test_get -> ported "set: test_get"
// tests/set::test_get_return_lifetime -> ported "set: test_get"
// tests/set::test_get_any -> ported "set: test_get_any"
// tests/set::test_contains -> covered by "NSSet from_objects"
// tests/set::test_is_subset -> covered by "NSSet from_objects"
// tests/set::test_intersection -> ported "set: test_intersection"
// tests/set::test_to_array -> ported "set: test_to_array"
// tests/set::test_iter -> ported "set: test_iter and test_into_vec"
// tests/set::test_into_iter -> n/a: Rust by-value IntoIterator (same elements as test_iter)
// tests/set::test_into_vec -> ported "set: test_iter and test_into_vec"
// tests/set::test_equality -> ported "set: test_equality"
// tests/set::test_copy -> ported "set: test_copy"
// tests/set::test_debug -> n/a: Rust Debug formatting
// tests/set::new_from_nsobject -> ported "set: test_new"
// tests/array::test_two_empty -> ported "array: test_two_empty"
// tests/array::test_creation -> ported "array: test_creation"
// tests/array::test_len -> ported "array: test_len"
// tests/array::test_equality -> ported "array: test_equality"
// tests/array::test_debug -> n/a: Rust Debug formatting
// tests/array::test_get -> ported "array: test_get"
// tests/array::test_iter -> ported "array: test_iter"
// tests/array::test_iter_fused -> n/a: Rust Iterator::next past the end (FusedIterator)
// tests/array::test_two_iters -> n/a: Rust Iterator::zip of two borrowing iterators
// tests/array::test_objects_in_range -> ported "array: test_objects_in_range"
// tests/array::test_generic_ownership_traits -> n/a: Rust PartialEq trait bound (compile-only)
// tests/array::test_trait_retainable -> n/a: Rust ProtocolObject / extern_protocol! generics (compile-only)
// tests/array::test_access_anyobject -> ported "array: test_access_anyobject"
// tests/array::test_cast -> ported "array: test_cast"
// tests/array::toll_free_bridging -> ported "array: toll_free_bridging"
// tests/dictionary::test_len -> covered by "NSDictionary from_objects get"
// tests/dictionary::test_get -> covered by "NSDictionary from_objects get"
// tests/dictionary::test_keys_and_objects -> ported "dictionary: test_keys_and_objects and test_arrays"
// tests/dictionary::test_iter_keys -> ported "dictionary: test_iter_keys and test_iter_objects"
// tests/dictionary::test_iter_objects -> ported "dictionary: test_iter_keys and test_iter_objects"
// tests/dictionary::test_arrays -> ported "dictionary: test_keys_and_objects and test_arrays"
// tests/dictionary::test_debug -> n/a: Rust Debug formatting
// tests/dictionary::new_different_lengths -> ported "dictionary: new_different_lengths" (NSInvalidArgumentException instead of Rust slice-length panic)
// tests/dictionary::no_copy -> ported "dictionary: no_copy" (@Objc2Runtime.define_root_class; objc2's panicking doesNotRecognizeSelector: throws an NSException caught by the stub)
// tests/dictionary::no_is_equal_hash -> ported "dictionary: no_is_equal_hash" (copyWithZone: is a stock runtime C IMP that ignores the zone; no NSZone crosses into MoonBit)
// tests/dictionary::root_object -> ported "dictionary: root_object"
// tests/mutable_set::test_insert -> ported "mutable_set: test_insert"
// tests/mutable_set::test_insert_number -> ported "mutable_set: test_insert_number"
// tests/mutable_set::test_remove -> ported "mutable_set: test_remove"
// tests/mutable_set::test_clear -> ported "mutable_set: test_clear"
// tests/mutable_set::test_to_vec -> ported "mutable_set: test_to_vec"
// tests/mutable_set::test_extend -> ported "mutable_set: test_extend"
// tests/mutable_set::test_mutable_copy -> ported "mutable_set: test_mutable_copy"
// tests/auto_traits::test_generic_auto_traits -> n/a: Rust auto traits (Send/Sync/Unpin)
// tests/auto_traits::send_sync_unwindsafe -> n/a: Rust auto traits (Send/Sync/UnwindSafe)
// tests/lock::lock_unlock -> ported "lock: lock_unlock"
// tests/bitflags::externally_defined_flags -> n/a: Rust bitflags all() on a foreign NSUInteger enum
// tests/mutable_string::display_debug -> ported "mutable_string: display_debug" (Display only; Debug n/a)
// tests/mutable_string::test_from_nsstring -> ported "mutable_string: test_from_nsstring"
// tests/mutable_string::test_append -> ported "mutable_string: test_append"
// tests/mutable_string::test_set -> covered by "NSMutableString from_str append and set"
// tests/mutable_string::test_with_capacity -> ported "mutable_string: test_with_capacity"
// tests/mutable_string::test_copy -> ported "mutable_string: test_copy"
// tests/mutable_string::counterpart -> n/a: Rust CopyingHelper associated types (TypeId)
// tests/mutable_string::test_copy_with_zone -> n/a: NSZone (Cannot); copy/mutableCopy covered by "string: test_copy"
// tests/mutable_string::write_same_string -> n/a: Rust core::fmt::Write / Debug impls
// tests/mutable_string::append_same_string -> ported "mutable_string: append_same_string"
// tests/process_info::debug -> n/a: Rust Debug formatting (processName covered by "NSProcessInfo processName")
// tests/process_info::encoding_operating_system_version -> ported "process_info: encoding_operating_system_version"
// iter::test_enumerator_helper -> n/a: Rust size_of of iterator structs
// iter::test_enumerator -> ported "iter: test_enumerator"
// iter::test_into_enumerator -> n/a: Rust by-value IntoIterator (same check as test_enumerator)
// __ns_macros/ns_dictionary::empty -> ported "ns_dictionary: empty"
// __ns_macros/ns_dictionary::duplicate_keys -> ported "ns_dictionary: duplicate_keys"
// __ns_macros/ns_string::test_is_ascii -> n/a: Rust const-eval helper of ns_string!
// __ns_macros/ns_string::test_decode_utf8 -> n/a: Rust const-eval UTF-8 decoder of ns_string! (#[ignore])
// __ns_macros/ns_string::encode_utf16 -> n/a: Rust const-eval UTF-16 encoder of ns_string! (#[ignore])
// geometry::test_partial_eq -> ported "geometry: test_partial_eq"
// url::invalid_path -> n/a: Rust Path/OsStr validation in NSURL::from_file_path (empty / interior NUL rejected before Foundation)
// url::roundtrip -> ported "url: roundtrip"
// url::special_paths -> n/a: needs an HFS+ file system (#[ignore])