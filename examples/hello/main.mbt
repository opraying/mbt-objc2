// Headless smoke test. CI runs this and expects it to exit 0 and print `hello: ok`.
// The windowed AppKit + Metal demo is `examples/showcase`.

///|
fn[T] expect(value : T?, what : String) -> T {
  match value {
    Some(x) => x
    None => {
      println("missing \{what}")
      abort(what)
    }
  }
}

///|
fn smoke_foundation() -> Unit {
  let hello = @Foundation.NSString::of("hello, objc2")
  println("NSString length=\{hello.length()} text=\{hello.to_string()}")
  let same = @Foundation.NSString::of("hello, objc2")
  println("NSString equal=\{hello == same}")
  println("NSString hash=\{hello.hash()}")
  let bytes = b"objc2"
  let data = @Foundation.NSData::from_bytes(bytes)
  println("NSData length=\{data.length()}")
  let arr = @Foundation.NSArray::of([hello])
  println("NSArray count=\{arr.count()}")
  let first : @Foundation.NSString? = arr.get_as(0)
  match first {
    None => println("NSArray[0] none")
    Some(item) => {
      println("NSArray[0] equal=\{item == hello}")
      let cast_ok = @Foundation.NSString::cast(item) is Some(_)
      println("NSString cast=\{cast_ok}")
    }
  }
  let lower = hello.lowercase_string()
  println("NSString lower length=\{lower.length()}")
  let mut_arr = @Foundation.NSMutableArray::of([hello])
  println("NSMutableArray count=\{mut_arr.as_nsarray().count()}")
  let num = @Foundation.NSNumber::number_with_integer(12)
  let dict = @Foundation.NSDictionary::of_pairs([(hello, num)])
  let got_num : @Foundation.NSNumber? = dict.get_str("hello, objc2")
  match got_num {
    None => println("NSDictionary miss")
    Some(v) => println("NSDictionary value=\{v.integer_value()}")
  }
  let mut_dict = @Foundation.NSMutableDictionary::dictionary()
  mut_dict.put_obj(hello, num)
  println("NSMutableDictionary count=\{mut_dict.as_nsdictionary().count()}")
  let err = @Foundation.NSError::error_with_domain(
    hello,
    code=42,
    user_info=dict,
  )
  println("NSError code=\{err.code()} domain=\{err.domain_str()}")
  let url = expect(@Foundation.NSURL::parse("https://example.com/a"), "NSURL")
  match url.path_str() {
    Some(p) => println("NSURL path=\{p}")
    None => println("NSURL path=none")
  }
  let now = @Foundation.NSDate::date()
  println("NSDate epoch=\{now.time_interval_since1970() > 0.0}")
  let mut_s = @Foundation.NSMutableString::of("")
  mut_s.append_string(hello)
  println("NSMutableString length=\{mut_s.as_nsstring().length()}")
}

///|
fn smoke_cf() -> Unit {
  let s = expect(
    @CoreFoundation.cfstring_from_string("hello, objc2"),
    "CFString",
  )
  println("CFString length=\{@CoreFoundation.cfstring_length(s.raw())}")
}

///|
fn smoke_layer() -> Unit {
  let layer = @QuartzCore.CAMetalLayer::new()
  layer.set_drawable_size(@CoreGraphics.CGSize::new(128.0, 64.0))
  let color = expect(@CoreGraphics.cg_color_srgb(1.0, 0.0, 0.0, 1.0), "CGColor")
  layer.as_calayer().set_background_color(Some(color.raw()))
  let size = layer.drawable_size()
  println("CAMetalLayer drawable=\{size.width}x\{size.height}")
}

///|
fn smoke_metal_cv() -> Unit {
  match @Metal.mtl_system_default_device() {
    None => println("Metal device none")
    Some(device) => {
      let device = @Metal.MTLDevice::from_object(device)
      let name = device.name()
      println("MTLDevice name length=\{name.length()}")
      match device.new_command_queue() {
        None => println("MTLCommandQueue none")
        Some(_) => println("MTLCommandQueue ok")
      }
      match @CoreVideo.cv_cache_from_device(device.as_object()) {
        None => println("CVMetalTextureCache none")
        Some(cache) => {
          println("CVMetalTextureCache ok")
          let pb = expect(
            @CoreVideo.cv_pixel_buffer_32bgra(64, 64),
            "CVPixelBuffer",
          )
          match
            @CoreVideo.cv_texture_from_image(
              cache.raw(),
              pb.raw(),
              @Metal.MTL_PIXEL_FORMAT_BGRA8_UNORM,
              64,
              64,
            ) {
            None => println("CVMetalTexture none")
            Some(cvtex) => {
              match @CoreVideo.cv_metal_texture(cvtex.raw()) {
                None => println("MTLTexture none")
                Some(tex) => {
                  let tex = @Metal.MTLTexture::from_object(tex)
                  println("MTLTexture \{tex.width()}x\{tex.height()}")
                }
              }
              cvtex.release()
            }
          }
          match @CoreVideo.cv_pixel_buffer_iosurface(pb.raw()) {
            None => println("IOSurface skip")
            Some(surf) => {
              let (w, h) = @IOSurface.iosurface_plane_size(surf, 0)
              println("IOSurface plane0=\{w}x\{h}")
            }
          }
          pb.release()
          cache.release()
        }
      }
    }
  }
}

///|
fn main {
  println("== foundation")
  smoke_foundation()
  println("== cf")
  smoke_cf()
  println("== layer")
  smoke_layer()
  println("== metal/cv")
  smoke_metal_cv()
  println("hello: ok")
}
