# sdk-consumer demo

One objc2 module, several packages (`Foundation`, `CoreFoundation`, `Objc2Runtime`).

## Linking

objc2 is a **single MoonBit module**. You depend on it once. `moon.pkg` lists
packages; `scripts/prebuild.mbtx` adds `-framework` flags only for the import
closure. Generated stubs live once under `generated/` (symlinked into packages).

## Run in this repo

```bash
moon run examples/sdk-consumer --target native
```

This directory is a package of `opraying/objc2`, same as `examples/hello`.

## Run against a packed release

```bash
./scripts/pack-sdk.sh
./scripts/demo-sdk-consumer.sh
```