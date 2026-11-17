# Rendering locations

The single JDBC XML renderer is `../maintenance/runtime.py:render_xml`; secrets
are supplied in memory and never rendered into this repository. Its escaping is
covered by offline tests. Systemd source templates live in `../systemd/`.

Configuration is versioned under `../../../config/shared/` and platform examples
under `../../../config/linux/`. Runtime output goes to protected system paths.
