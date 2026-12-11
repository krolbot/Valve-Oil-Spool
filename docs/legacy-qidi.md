# Legacy QIDI tags

Valve Oil is the default format. Old QIDI authoring is disabled until you enable **Settings → Legacy QIDI tags** (**Настройки → Старые метки QIDI**).

The switch is saved across app restarts. With it enabled, the write page offers Valve Oil and QIDI legacy, and Settings shows the QIDI CFG import and legacy lists. Turning it off returns the write format to Valve Oil; it does not delete imported CFG, selected materials or saved tags.

Previously saved or imported legacy tags remain visible and exportable while disabled. Reading an old tag does not enable legacy writing. Writing that payload, including from a saved record, requires explicit opt-in.

OpenSpool and Snapmaker U1 remain available in the tag-format selector. Switching formats keeps the in-memory OpenSpool draft; this does not promise draft recovery after Android terminates the application.
