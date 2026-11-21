# showcase

A macOS window built only from the objc2 bindings: an `NSTableView` of
shaders, a speed slider, an animate checkbox, a reset button, and a
`CAMetalLayer` running a fullscreen Metal fragment shader.

`examples/hello` stays a headless smoke test (CI runs it and expects it to
exit). This one runs until the window closes.

```bash
moon run examples/showcase --target native
```

Quit with the window's close button, or Cmd-Q.

`OBJC2_SHOWCASE_FRAMES=n` draws `n` frames and then stops. Useful when you
only want to see that the shader compiled and a drawable was presented:

```bash
OBJC2_SHOWCASE_FRAMES=8 moon run examples/showcase --target native
```
