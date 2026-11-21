///|
/// Black-box Symbols. No objc2 `src/tests`. The symbol effects are opaque
/// value objects (no getters, identity `isEqual:`), so the observable surface
/// is: factory class identity, the `NSSymbolEffect` / `NSSymbolContentTransition`
/// hierarchy, and `NSSecureCoding` round-trips through `NSKeyedArchiver`
/// (`NSSymbolEffectOptions` encodes its repeat count, so its archive bytes
/// tell options apart).
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn archive(
  o : @Foundation.NSObject,
) -> @Foundation.NSData raise @Objc2Runtime.CocoaError {
  need(
    @Foundation.NSKeyedArchiver::archived_data_with_root_object_requiring_secure_coding_error(
      o, true,
    ),
    "archive returned nil",
  )
}

///|
fn unarchive(
  cls : @Objc2Runtime.Class,
  d : @Foundation.NSData,
) -> @Foundation.NSObject raise @Objc2Runtime.CocoaError {
  need(
    @Foundation.NSKeyedUnarchiver::unarchived_object_of_class_from_data_error(cls, d),
    "unarchive returned nil",
  )
}

///|
test "NSSymbolPulseEffect byLayer / wholeSymbol derive new effects" {
  let effect = need(@Symbols.NSSymbolPulseEffect::effect(), "pulse")
  let layered = need(effect.effect_with_by_layer(), "byLayer")
  let whole = need(effect.effect_with_whole_symbol(), "wholeSymbol")
  let pulse_cls = need(@Symbols.NSSymbolPulseEffect::static_class(), "pulse class")
  let base_cls = need(@Symbols.NSSymbolEffect::static_class(), "NSSymbolEffect class")
  assert_true(layered.as_nsobject().is_kind_of_class(pulse_cls))
  assert_true(whole.as_nsobject().is_kind_of_class(pulse_cls))
  assert_true(effect.as_nssymboleffect().as_nsobject().is_kind_of_class(base_cls))
  assert_true(@Symbols.NSSymbolPulseEffect::is_subclass_of_class(base_cls))
  // Derivation returns a new object; the receiver is unchanged.
  assert_false(layered == effect)
  assert_false(layered == whole)
}

///|
test "Symbol effect factories return their own classes" {
  let check = fn(o : @Foundation.NSObject, cls : @Objc2Runtime.Class?, what : String) raise {
    assert_true(o.is_kind_of_class(need(cls, what)))
  }
  check(
    need(@Symbols.NSSymbolBounceEffect::bounce_up_effect(), "bounceUp").as_nssymboleffect().as_nsobject(),
    @Symbols.NSSymbolBounceEffect::static_class(),
    "NSSymbolBounceEffect",
  )
  check(
    need(@Symbols.NSSymbolScaleEffect::scale_down_effect(), "scaleDown").as_nssymboleffect().as_nsobject(),
    @Symbols.NSSymbolScaleEffect::static_class(),
    "NSSymbolScaleEffect",
  )
  check(
    need(@Symbols.NSSymbolWiggleEffect::wiggle_custom_angle_effect(45.0), "wiggle").as_nssymboleffect().as_nsobject(),
    @Symbols.NSSymbolWiggleEffect::static_class(),
    "NSSymbolWiggleEffect",
  )
  check(
    need(@Symbols.NSSymbolVariableColorEffect::effect(), "variableColor").as_nssymboleffect().as_nsobject(),
    @Symbols.NSSymbolVariableColorEffect::static_class(),
    "NSSymbolVariableColorEffect",
  )
  let replace = need(
    @Symbols.NSSymbolReplaceContentTransition::replace_down_up_transition(),
    "replaceDownUp",
  )
  let magic = need(
    @Symbols.NSSymbolReplaceContentTransition::magic_transition_with_fallback(replace),
    "magic",
  )
  let transition_cls = need(
    @Symbols.NSSymbolContentTransition::static_class(),
    "NSSymbolContentTransition",
  )
  assert_true(replace.as_nssymbolcontenttransition().as_nsobject().is_kind_of_class(transition_cls))
  check(
    magic.as_nssymbolcontenttransition().as_nsobject(),
    @Symbols.NSSymbolMagicReplaceContentTransition::static_class(),
    "NSSymbolMagicReplaceContentTransition",
  )
}

///|
test "NSSymbolEffectOptions secure-coding round-trip keeps repeat count" {
  let opts_cls = need(@Symbols.NSSymbolEffectOptions::static_class(), "options class")
  let three = need(@Symbols.NSSymbolEffectOptions::options_with_repeat_count_cls(3L), "3")
  let four = need(@Symbols.NSSymbolEffectOptions::options_with_repeat_count_cls(4L), "4")
  let d3 = archive(three.as_nsobject())
  let d4 = archive(four.as_nsobject())
  assert_true(d3.to_bytes() != d4.to_bytes())
  let back = unarchive(opts_cls, d3)
  assert_true(back.is_kind_of_class(opts_cls))
  assert_eq(archive(back).to_bytes(), d3.to_bytes())
  // Chained builders produce a distinct, still-encodable options object.
  let chained = need(
    need(three.options_with_speed(2.0), "speed").options_with_repeating(),
    "repeating",
  )
  assert_true(archive(chained.as_nsobject()).to_bytes() != d3.to_bytes())
}

///|
test "NSSymbolEffect secure-coding round-trip keeps class" {
  let pulse_cls = need(@Symbols.NSSymbolPulseEffect::static_class(), "pulse class")
  let layered = need(
    need(@Symbols.NSSymbolPulseEffect::effect(), "pulse").effect_with_by_layer(),
    "byLayer",
  )
  let d = archive(layered.as_nsobject())
  assert_true(d.length() > 0UL)
  let back = unarchive(pulse_cls, d)
  assert_true(back.is_kind_of_class(pulse_cls))
  assert_eq(archive(back).to_bytes(), d.to_bytes())
}