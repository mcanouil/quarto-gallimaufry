# Gallimaufry

A Quarto filter extension bundling a gallimaufry of opt-in Lua filters.

## Installation

```bash
quarto add mcanouil/quarto-gallimaufry
```

## Usage

```yaml
filters:
  - gallimaufry
extensions:
  gallimaufry:
    count-cite: true
```

All filters are disabled by default.
Enable a filter by setting its flag to `true` under `extensions.gallimaufry`.
Format-specific filters self-gate on the output format, so enabling a Typst-only filter while rendering to HTML is a safe no-op.

## Turn off the filter

Set `enabled: false` under `extensions.gallimaufry` to turn off every module on a page.
The page stays as it is, even when a module flag is `true`.
The default is `true`.

```yaml
extensions:
  gallimaufry:
    enabled: false
```

Use this switch in the front matter of one page to turn off the filter on that page only.
Set it in `_quarto.yml` to turn off the filter for a whole project.

## Examples

- Per-filter examples in [examples/](examples/).
