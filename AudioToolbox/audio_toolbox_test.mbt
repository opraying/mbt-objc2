///|
/// Black-box AudioToolbox. No objc2 `src/tests`. Offline round-trips:
/// `AUParameterTree` factory (create / lookup / value), Apple's `AUDelay`
/// effect instantiated in-process through `AUAudioUnit` + `AudioComponent*`,
/// and a `MusicSequence` (tracks, tempo, beats/seconds, SMF data round-trip).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn f64_le(b : Bytes) -> Double {
  let mut bits = 0UL
  for i = 7; i >= 0; i = i - 1 {
    bits = (bits << 8) | b[i].to_uint64()
  }
  bits.reinterpret_as_double()
}

///|
fn rw_flags() -> @Objc2Runtime.Bitflags[@AudioToolbox.AudioUnitParameterOptions] {
  @AudioToolbox.AudioUnitParameterOptions::flag_is_readable() |
  @AudioToolbox.AudioUnitParameterOptions::flag_is_writable()
}

///|
fn make_param(id : String, name : String, address : UInt64) -> @AudioToolbox.AUParameter {
  need(
    @AudioToolbox.AUParameterTree::create_parameter_with_identifier_name_address_min_max_unit_unit_name_flags_value_strings_dependent_parameters(
      @Foundation.NSString::of(id),
      @Foundation.NSString::of(name),
      address,
      0.0,
      10.0,
      @AudioToolbox.kAudioUnitParameterUnit_Seconds,
      None,
      rw_flags(),
      None,
      None,
    ),
    "createParameterWithIdentifier:",
  )
}

///|
test "AUAudioUnit is NSObject subclass" {
  assert_true(
    @AudioToolbox.AUAudioUnit::is_subclass_of_class(
      @Objc2Runtime.class_get(b"NSObject"),
    ),
  )
}

///|
test "AUParameterTree createTreeWithChildren empty" {
  let tree = need(
    @AudioToolbox.AUParameterTree::create_tree_with_children(
      @Foundation.NSArrayOf::from_array(([] : Array[@AudioToolbox.AUParameterNode])),
    ),
    "AUParameterTree",
  )
  let params = need(tree.as_auparametergroup().all_parameters(), "allParameters")
  assert_eq(params.len(), 0)
}

///|
test "AUParameterTree parameters, groups, lookup and value round-trip" {
  let delay = make_param("delay", "Delay Time", 7UL)
  assert_eq(need(delay.as_auparameternode().identifier(), "identifier").to_str(), "delay")
  assert_eq(need(delay.as_auparameternode().display_name(), "displayName").to_str(), "Delay Time")
  assert_eq(delay.address(), 7UL)
  assert_eq(delay.min_value(), 0.0)
  assert_eq(delay.max_value(), 10.0)
  assert_eq(delay.unit(), @AudioToolbox.kAudioUnitParameterUnit_Seconds)
  assert_eq(delay.flags(), rw_flags())

  let feedback = make_param("feedback", "Feedback", 8UL)
  let group = need(
    @AudioToolbox.AUParameterTree::create_group_with_identifier_name_children(
      @Foundation.NSString::of("fx"),
      @Foundation.NSString::of("Effect"),
      @Foundation.NSArrayOf::from_array([feedback.as_auparameternode()]),
    ),
    "createGroupWithIdentifier:",
  )
  let tree = need(
    @AudioToolbox.AUParameterTree::create_tree_with_children(
      @Foundation.NSArrayOf::from_array([delay.as_auparameternode(), group.as_auparameternode()]),
    ),
    "createTreeWithChildren:",
  )
  let all = need(tree.as_auparametergroup().all_parameters(), "allParameters")
  assert_eq(all.len(), 2)
  assert_eq(need(tree.as_auparametergroup().children(), "children").len(), 2)
  // keyPath reflects group nesting.
  assert_eq(need(delay.as_auparameternode().key_path(), "keyPath").to_str(), "delay")
  assert_eq(
    need(feedback.as_auparameternode().key_path(), "keyPath").to_str(),
    "fx.feedback",
  )
  let found = need(tree.parameter_with_address(8UL), "parameterWithAddress:")
  assert_true(found.as_object() == feedback.as_object())
  assert_true(tree.parameter_with_address(99UL) is None)

  delay.set_value(2.5)
  assert_eq(delay.value(), 2.5)
  assert_eq(need(tree.parameter_with_address(7UL), "lookup").value(), 2.5)
}

///|
test "AUGraphNodeInfo returns the node's AudioUnit slot and description" {
  let graph = @AudioToolbox.new_au_graph()
  let desc = (
    @AudioToolbox.kAudioUnitType_Effect,
    @AudioToolbox.kAudioUnitSubType_Delay,
    @AudioToolbox.kAudioUnitManufacturer_Apple,
    0U,
    0U,
  )
  let (status, node) = @AudioToolbox.au_graph_add_node(graph, desc)
  assert_eq(status, 0)
  let count = Ref(0U)
  assert_eq(@AudioToolbox.au_graph_get_node_count(graph, count), 0)
  assert_eq(count.val, 1)
  // Struct out + AudioUnit * out in one call; the unit is NULL until opened.
  let (_, (ty, sub, manu, _, _)) = @AudioToolbox.au_graph_node_info(graph, node)
  assert_eq(ty, @AudioToolbox.kAudioUnitType_Effect)
  assert_eq(sub, @AudioToolbox.kAudioUnitSubType_Delay)
  assert_eq(manu, @AudioToolbox.kAudioUnitManufacturer_Apple)
  assert_eq(@AudioToolbox.dispose_au_graph(graph), 0)
}

///|
test "AUAudioUnit instantiates Apple AUDelay in-process" {
  let au = match
    need(@AudioToolbox.AUAudioUnit::alloc(), "alloc").init_with_component_description_error(
      (
        @AudioToolbox.kAudioUnitType_Effect,
        @AudioToolbox.kAudioUnitSubType_Delay,
        @AudioToolbox.kAudioUnitManufacturer_Apple,
        0,
        0,
      ),
    ) {
    Some(u) => u
    None => abort("AUAudioUnit nil")
  }
  let (ty, sub, manu, _, _) = au.component_description()
  assert_eq(ty, @AudioToolbox.kAudioUnitType_Effect)
  assert_eq(sub, @AudioToolbox.kAudioUnitSubType_Delay)
  assert_eq(manu, @AudioToolbox.kAudioUnitManufacturer_Apple)
  assert_eq(au.component_description().1, sub)
  assert_true(need(au.component_name(), "componentName").to_str().contains("AUDelay"))
  assert_eq(need(au.manufacturer_name(), "manufacturerName").to_str(), "Apple")

  // C AudioComponent API on the same component.
  let comp = au.component()
  let name_cf = need(@AudioToolbox.audio_component_copy_name(comp), "AudioComponentCopyName")
  let name : @Foundation.NSString = need(@Objc2Runtime.bridge_from_cf(name_cf.raw()), "AudioComponentCopyName")
  assert_true(name.to_str().contains("AUDelay"))
  name_cf.release_now()
  let (status, ver) = @AudioToolbox.audio_component_get_version(comp)
  assert_eq(status, 0)
  assert_eq(ver, au.component_version())

  // Parameter tree bridged from the v2 unit.
  let tree = need(au.parameter_tree(), "parameterTree")
  let mix = need(
    tree.parameter_with_id_scope_element(
      @AudioToolbox.kDelayParam_WetDryMix,
      @AudioToolbox.kAudioUnitScope_Global,
      0,
    ),
    "WetDryMix",
  )
  assert_eq(mix.min_value(), 0.0)
  assert_eq(mix.max_value(), 100.0)
  // The bridged tree only weakly references the unit: keep `au` alive below.
  assert_eq(mix.value(), 50.0)
  mix.set_value(25.0)
  assert_eq(mix.value(), 25.0)
  assert_true(need(tree.as_auparametergroup().all_parameters(), "all").len() >= 2)
  assert_true(need(au.parameter_tree(), "parameterTree").as_object() == tree.as_object())
}

///|
test "MusicSequence tracks, tempo, and Standard MIDI File round-trip" {
  let seq = @AudioToolbox.new_music_sequence()
  assert_true(@AudioToolbox.adopt_musicsequence(seq) is Some(_))
  let count = Ref(0U)
  assert_eq(@AudioToolbox.music_sequence_get_track_count(seq, count), 0)
  assert_eq(count.val, 0)
  let t1 = @AudioToolbox.music_sequence_new_track(seq)
  let t2 = @AudioToolbox.music_sequence_new_track(seq)
  assert_true(@AudioToolbox.adopt_musictrack(t1) is Some(_))
  assert_eq(@AudioToolbox.music_sequence_get_track_count(seq, count), 0)
  assert_eq(count.val, 2)
  let (status, idx) = @AudioToolbox.music_sequence_get_track_index(seq, t2)
  assert_eq(status, 0)
  assert_eq(idx, 1)
  assert_true(@AudioToolbox.music_sequence_get_ind_track(seq, 0) == t1)
  assert_true(@AudioToolbox.music_track_get_sequence(t1) == seq)

  let (status, ty) = @AudioToolbox.music_sequence_get_sequence_type(seq)
  assert_eq(status, 0)
  assert_eq(ty, @AudioToolbox.kMusicSequenceType_Beats)

  // 120 BPM: 4 beats == 2 seconds.
  let tempo = @AudioToolbox.music_sequence_get_tempo_track(seq)
  assert_eq(@AudioToolbox.music_track_new_extended_tempo_event(tempo, 0.0, 120.0), 0)
  let secs = Bytes::make(8, b'\x00')
  assert_eq(@AudioToolbox.music_sequence_get_seconds_for_beats(seq, 4.0, secs), 0)
  assert_eq(f64_le(secs), 2.0)
  let beats = Bytes::make(8, b'\x00')
  assert_eq(@AudioToolbox.music_sequence_get_beats_for_seconds(seq, 3.0, beats), 0)
  assert_eq(f64_le(beats), 6.0)

  // Write SMF data, check the header, and load it into a fresh sequence.
  let data_cf = need(
    @AudioToolbox.music_sequence_file_create_data(
      seq,
      @AudioToolbox.kMusicSequenceFile_MIDIType,
      @Objc2Runtime.Bitflags::new(0L),
      480,
    ),
    "SMF data",
  )
  let data : @Foundation.NSData = need(@Objc2Runtime.bridge_from_cf(data_cf.raw()), "SMF data")
  let bytes = data.to_bytes()
  assert_true(bytes.length() > 14)
  assert_eq(bytes[0:4].to_owned(), b"MThd")
  let seq2 = @AudioToolbox.new_music_sequence()
  assert_eq(
    @AudioToolbox.music_sequence_file_load_data(
      seq2,
      data_cf.raw(),
      @AudioToolbox.kMusicSequenceFile_MIDIType,
      @Objc2Runtime.Bitflags::new(0L),
    ),
    0,
  )
  data_cf.release_now()
  let secs2 = Bytes::make(8, b'\x00')
  assert_eq(@AudioToolbox.music_sequence_get_seconds_for_beats(seq2, 4.0, secs2), 0)
  assert_eq(f64_le(secs2), 2.0)
  assert_eq(@AudioToolbox.dispose_music_sequence(seq2), 0)
  assert_eq(@AudioToolbox.dispose_music_sequence(seq), 0)
}