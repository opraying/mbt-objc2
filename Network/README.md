# Network

MoonBit bindings to the [Network](https://developer.apple.com/documentation/network) framework.

Part of [objc2](../README.md).

<!-- hand-written: kept by the generator -->
## Typed handles

Every `nw_*_t` object has a distinct type (`NWEndpoint`, `NWParameters`,
`NWConnection`, `NWListener`, `NWPath`, `NWError`, …) with receiver
methods over the C API; constructors come from `nw_*_create*`:

```moonbit
let conn = NWConnection::new(NWEndpoint::host("127.0.0.1", "8080").unwrap(), params).unwrap()
conn.set_queue(@Network.main_queue())
conn.set_state_changed_handler(fn(state, err) { … })
conn.start()
conn.send(Some(@Dispatch.DispatchData::of_bytes(b"hi")), NWContentContext::default_message(), true, fn(err) { … })
```

Handlers are MoonBit closures copied into a heap Block that the object keeps
until it replaces or cancels them. They run on the object's queue under the
runtime GIL, so any queue works; with `main_queue()` they also run in order
with the rest of the UI (run the main loop). Queues and payloads are
`@Dispatch.DispatchQueue` / `@Dispatch.DispatchData` (`main_queue()` is
`DispatchQueue::main()`; `receive` hands `DispatchData?`, `.to_bytes()`). `NWAsyncListener` / `NWAsyncConnection` (`nw_async.mbt`)
are the coroutine layer; `.handle()` gives their typed handle.
