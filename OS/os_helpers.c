// Hand-written: os_log / os_signpost are macros that need a string-literal
// format and the caller's __dso_handle, so MoonBit calls these fixed-format
// wrappers instead of the private _os_log_impl entry points.
#include <os/log.h>
#include <os/signpost.h>
#include <stdint.h>

void objc2_os_log_message(void *log, int32_t type, const char *msg) {
  os_log_t l = log ? (os_log_t)log : OS_LOG_DEFAULT;
  os_log_with_type(l, (os_log_type_t)type, "%{public}s", msg ? msg : "");
}

void *objc2_os_log_default(void) { return (void *)OS_LOG_DEFAULT; }

void objc2_os_signpost(void *log, int32_t kind, uint64_t id, const char *msg) {
  os_log_t l = log ? (os_log_t)log : OS_LOG_DEFAULT;
  const char *m = msg ? msg : "";
  switch (kind) {
  case 0:
    os_signpost_interval_begin(l, (os_signpost_id_t)id, "mbt", "%{public}s", m);
    break;
  case 1:
    os_signpost_interval_end(l, (os_signpost_id_t)id, "mbt", "%{public}s", m);
    break;
  default:
    os_signpost_event_emit(l, (os_signpost_id_t)id, "mbt", "%{public}s", m);
    break;
  }
}
