## Context

The inventory opens from both Home and Settings. A transient U1 status also gates access to sending after restart.

## Decisions

Home opens inventory; Settings opens the same connection editor as inventory. Check edited values with a temporary client. Save only after success. Use the saved U1 address to decide whether setup is needed and query toolheads when sending. Keep language and QIDI writes separate from tag editor defaults.
