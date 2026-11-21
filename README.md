# objc2

MoonBit bindings to Apple's frameworks.

Each package links to that framework in the [Apple Developer Documentation](https://developer.apple.com/documentation/). Start with [Foundation](Foundation/README.md), [AppKit](AppKit/README.md), [UIKit](UIKit/README.md), and [Metal](Metal/README.md).

The bindings are generated from the SDK. They build and test on macOS and the simulators. Most packages have tests. A public release is still open, and a few packages need a device or a system permission.

## Examples

- [hello](examples/hello) — prints a few Foundation values and exits.
- [showcase](examples/showcase) — opens a window with a list and a Metal shader.
