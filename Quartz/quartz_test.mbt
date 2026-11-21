///|
/// Black-box Quartz (Quartz Composer + ImageKit + QuartzFilters). No objc2
/// `src/tests` (thin `lib.rs`). Shared QCCompositionRepository, system
/// QuartzFilters (list, URL and property round-trips), `IKSaveOptions`,
/// and SDK string constants. `IKImageView` state (zoom, tool mode,
/// scrollers) reads back defaults until it is window-backed, so it is not
/// asserted here. No picture-taker or filter-browser panels.
/// Skips: 2 QCPlugInContext outputImageProviderFrom{Buffer,Texture}...
/// take a release callback (`^?` function pointer) = Cannot.
// port-status: accepted

///|
fn[T] need(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => abort(what)
  }
}

///|
fn ns(s : String) -> @Foundation.NSString {
  @Foundation.NSString::of(s)
}

///|
fn system_filters() -> @Foundation.NSArray {
  ignore(need(@Quartz.QuartzFilterManager::filter_manager(), "filterManager"))
  let domain = need(
    @Quartz.k_quartz_filter_application_domain(),
    "kQuartzFilterApplicationDomain",
  )
  need(
    @Quartz.QuartzFilterManager::filters_in_domains(
      @Foundation.NSArray::of([domain]),
    ),
    "filtersInDomains:",
  )
}

///|
test "QCCompositionRepository shared" {
  let repo = need(
    @Quartz.QCCompositionRepository::shared_composition_repository(),
    "sharedCompositionRepository",
  )
  let again = need(
    @Quartz.QCCompositionRepository::shared_composition_repository(),
    "shared again",
  )
  assert_true(repo.as_nsobject().is_equal(again.as_nsobject()))
  ignore(need(repo.all_compositions(), "allCompositions"))
}

///|
test "QuartzFilterManager lists system filters" {
  let filters = system_filters()
  assert_true(filters.count() > 0UL)
  let first : @Quartz.QuartzFilter = need(
    @Objc2Runtime.cast(need(filters.object_at_index(0UL), "filters[0]")),
    "cast QuartzFilter",
  )
  assert_true(need(first.localized_name(), "localizedName").length() > 0UL)
  assert_true(need(first.properties(), "properties").count() > 0UL)
  let path = need(need(first.url(), "url").path_str(), "path")
  assert_true(path.has_suffix(".qfilter"))
}

///|
test "QuartzFilter URL and properties round-trip" {
  let filters = system_filters()
  let first : @Quartz.QuartzFilter = need(
    @Objc2Runtime.cast(need(filters.object_at_index(0UL), "filters[0]")),
    "cast QuartzFilter",
  )
  let name = need(first.localized_name(), "localizedName").to_str()
  let by_url = need(
    @Quartz.QuartzFilter::quartz_filter_with_url(need(first.url(), "url")),
    "quartzFilterWithURL:",
  )
  assert_eq(need(by_url.localized_name(), "localizedName").to_str(), name)
  let props = need(first.properties(), "properties")
  let by_props = need(
    @Quartz.QuartzFilter::quartz_filter_with_properties(props),
    "quartzFilterWithProperties:",
  )
  assert_true(
    need(by_props.properties(), "properties")
    .as_nsobject()
    .is_equal(props.as_nsobject()),
  )
}

///|
test "IKSaveOptions UT type" {
  let empty = @Foundation.NSDictionary::of_pairs(
    ([] : Array[(@Foundation.NSString, @Foundation.NSString)]),
  )
  let opts = need(
    need(@Quartz.IKSaveOptions::alloc(), "alloc").init_with_image_properties_image_ut_type(
      empty,
      ns("public.png"),
    ),
    "initWithImageProperties:imageUTType:",
  )
  assert_eq(need(opts.image_ut_type(), "imageUTType").to_str(), "public.png")
  // rememberLastSetting / userSelection are driven by the accessory view,
  // which is never built here.
  ignore(opts.image_properties())
}

///|
test "Quartz string constants" {
  assert_eq(need(@Quartz.ik_tool_mode_crop(), "crop").to_str(), "IKToolModeCrop")
  assert_eq(
    need(@Quartz.qc_port_type_number(), "QCPortTypeNumber").to_str(),
    "QCPortTypeNumber",
  )
  assert_eq(
    need(@Quartz.k_quartz_filter_printing_domain(), "printing").to_str(),
    "QuartzFilterPrintingDomain",
  )
}