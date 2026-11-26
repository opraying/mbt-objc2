///|
test "doc links: class, method, property getter / isX / setter fallback" {
  let (m, d) = parse_doc_links(
    "# header\nclass:NSWindow\tappkit/nswindow\nmethod:NSWindow -makeKeyAndOrderFront:\tappkit/nswindow/makekeyandorderfront(_:)\nprop:NSWindow title\tappkit/nswindow/title\nprop:NSView hidden\tappkit/nsview/ishidden\n",
  )
  inspect(d.has_prefix("4:"), content="true")
  let saved = (doc_links.val, doc_links_digest.val)
  set_doc_links(m, d)
  let docs : Map[String, String] = Map([("class:NSWindow", "A window.")])
  inspect(
    docs_and_link(true, docs, "class:NSWindow").unwrap_or("-"),
    content="A window.\n\nDocs: https://developer.apple.com/documentation/appkit/nswindow",
  )
  inspect(
    doc_link_path("method:NSWindow -setTitle:").unwrap_or("-"),
    content="appkit/nswindow/title",
  )
  inspect(
    doc_link_path("method:NSWindow -title").unwrap_or("-"),
    content="appkit/nswindow/title",
  )
  inspect(
    doc_link_path("method:NSView -isHidden").unwrap_or("-"),
    content="appkit/nsview/ishidden",
  )
  inspect(
    doc_link_path("method:NSView -setFrame:display:") is None,
    content="true",
  )
  inspect(docs_and_link(true, docs, "fn:Nope") is None, content="true")
  // Inherited: MKShape -> NSObject via the unit's supers, then NSObject.
  let (m2, d2) = parse_doc_links(
    "method:NSObject +load\tobjectivec/nsobject/load()\n",
  )
  set_doc_links(m2, d2)
  inspect(
    with_link(
      None,
      method_doc_link_path(
        true,
        Map([("MKPolygon", "MKShape")]),
        "MKPolygon",
        true,
        "load",
      ),
    ).unwrap_or("-"),
    content="Docs: https://developer.apple.com/documentation/objectivec/nsobject/load()",
  )
  set_doc_links(saved.0, saved.1)
}
