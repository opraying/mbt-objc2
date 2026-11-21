///|
test "init methods get an alloc+init new_with companion" {
  let out = sp_out()
  let i = out.mbt.find("pub fn Host::new_with_tag_action(").unwrap_or(-1)
  inspect(i >= 0, content="true")
  inspect(out.mbt.contains("pub fn Host::alloc() -> Host?"), content="true")
  let body = out.mbt[i:].to_owned().split("\n").take(6).map(x => x.to_owned()).collect().join("\n")
  inspect(
    body,
    content=(
      #|pub fn Host::new_with_tag_action(tag : Int32, action : Sel?) -> Host? {
      #|  match Host::alloc() {
      #|    None => None
      #|    Some(objc2_allocated) => Host::init_with_tag_action(objc2_allocated, tag, action)
      #|  }
      #|}
    ),
  )
}

///|
test "split_top_commas keeps tuples whole" {
  inspect(split_top_commas("a : (Double, Double), b : Int").join("|"), content="a : (Double, Double)|b : Int")
}