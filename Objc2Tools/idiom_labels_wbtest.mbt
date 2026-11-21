///|
fn with_selectors(pairs : Array[(String, String)], f : () -> String) -> String {
  active_method_selectors.val = Map::from_array(pairs)
  let out = f()
  reset_method_selectors()
  out
}

///|
test "labelled form: base from the first selector piece, deprecated long name" {
  let src =
    #|pub fn W::init_with_rect_style_defer(self : W, rect : Int, style : Int, flag : Bool) -> W? {
    #|  W::adopt(w_initWithRect_style_defer_(self, rect, style, flag))
    #|}
    #|
    #|pub fn W::make(self : W) -> W? {
    #|  W::init_with_rect_style_defer(self, 1, 2, true)
    #|}
  let out = with_selectors([("W::init_with_rect_style_defer", "initWithRect:style:defer:")], fn() {
    add_labelled_forms(src, "")
  })
  inspect(
    out,
    content=(
      #|pub fn W::init_with_rect(self : W, rect : Int, style~ : Int, defer_~ : Bool) -> W? {
      #|  let flag = defer_
      #|  W::adopt(w_initWithRect_style_defer_(self, rect, style, flag))
      #|}
      #|
      #|///|
      #|#deprecated("Use `W::init_with_rect` with labelled arguments.")
      #|pub fn W::init_with_rect_style_defer(self : W, rect : Int, style : Int, flag : Bool) -> W? {
      #|  W::init_with_rect(self, rect, style=style, defer_=flag)
      #|}
      #|
      #|pub fn W::make(self : W) -> W? {
      #|  W::init_with_rect(self, 1, style=2, defer_=true)
      #|}
    ),
  )
}

///|
test "labelled form: the optional-extending member owns the base, others retry" {
  let src =
    #|pub fn P::count_parent_pending(n : Int, p : Int, k : Int) -> P? {
    #|  x
    #|}
    #|
    #|pub fn P::count_parent(n : Int, p : Int) -> P? {
    #|  x
    #|}
    #|
    #|pub fn W::init_with_rect_style(self : W, rect : Int, style : Int) -> W? {
    #|  x
    #|}
    #|
    #|pub fn W::init_with_rect_style_screen(self : W, rect : Int, style : Int, screen? : Int) -> W? {
    #|  x
    #|}
  let out = with_selectors(
    [
      ("P::count_parent_pending", "count:parent:pending:"),
      ("P::count_parent", "count:parent:"),
      ("W::init_with_rect_style", "initWithRect:style:"),
      ("W::init_with_rect_style_screen", "initWithRect:style:screen:"),
    ],
    fn() { add_labelled_forms(src, "") },
  )
  let heads = out
    .split("\n")
    .filter(fn(l) { l.has_prefix("pub fn") })
    .map(fn(l) { l.to_owned() })
    .to_array()
  inspect(
    heads.join("\n"),
    content=(
      #|pub fn P::count_parent_pending(n : Int, p : Int, k : Int) -> P? {
      #|pub fn P::count(n : Int, parent~ : Int) -> P? {
      #|pub fn P::count_parent(n : Int, p : Int) -> P? {
      #|pub fn W::init_with_rect_style(self : W, rect : Int, style : Int) -> W? {
      #|pub fn W::init_with_rect(self : W, rect : Int, style~ : Int, screen? : Int) -> W? {
      #|pub fn W::init_with_rect_style_screen(self : W, rect : Int, style : Int, screen? : Int) -> W? {
    ),
  )
}

///|
test "labelled form: never takes a hand-written name" {
  let src =
    #|pub fn W::init_with_rect_style(self : W, rect : Int, style : Int) -> W? {
    #|  x
    #|}
  let out = with_selectors([("W::init_with_rect_style", "initWithRect:style:")], fn() {
    add_labelled_forms(src, "pub fn W::init_with_rect(self : W) -> W {")
  })
  inspect(out == src, content="true")
}
