#!/usr/bin/env bash
# Check that `repeat-heading` repeats the heading chain on the slides that `---`
# starts, with Quarto 1 and, when `q2` is on the path, with Quarto 2.
set -euo pipefail

cd "$(dirname "$0")"
rsync -a --delete ../_extensions/ _extensions/

log="$(mktemp)"
trap 'rm -f "${log}"' EXIT

fail=0
report() {
  echo "FAIL: $1" >&2
  fail=1
}

# Print each heading of the slides as `level text`, one on each line.
headings() {
  tr '\n' ' ' <"$1" | grep -oE '<h[1-6][^>]*> *[^<]*' | grep -v 'class="title"' |
    sed -E 's/<h([1-6])[^>]*> */\1 /; s/ +$//'
}

# Expect the number of slides that show a heading.
expect() {
  local count
  count="$(headings "$1" | grep -cxF "$2" || true)"
  if [ "${count}" != "$3" ]; then
    report "$1, ${engine}: '$2' shows ${count} times, expected $3."
  fi
}

engines=(quarto)
if command -v q2 >/dev/null 2>&1; then
  engines+=(q2)
else
  echo "SKIP: q2 is not on PATH, so only Quarto 1 is checked."
fi

for engine in "${engines[@]}"; do
  for fixture in q2-repeat-heading q2-repeat-heading-off; do
    rm -rf "${fixture}.html" "${fixture}_files"
    if ! QUARTO_SCHEMA_STRICT=1 "${engine}" render "${fixture}.qmd" </dev/null >"${log}" 2>&1; then
      report "${fixture}.qmd does not render with ${engine}."
      cat "${log}" >&2
    fi
  done
  page=q2-repeat-heading.html
  if [ -f "${page}" ]; then
    expect "${page}" '1 Part' 1
    expect "${page}" '2 Section A' 4
    expect "${page}" '3 Topic 1' 3
    expect "${page}" '3 Topic 2' 1
    twice="$(grep -oE ' id="[^"]*"' "${page}" | sort | uniq -d)"
    if [ -n "${twice}" ]; then
      report "${page}, ${engine}: identifiers that appear twice:${twice}"
    fi
  fi
  page=q2-repeat-heading-off.html
  if [ -f "${page}" ]; then
    expect "${page}" '2 Section A' 1
    expect "${page}" '3 Topic 1' 1
  fi
done

if [ "${fail}" -eq 0 ]; then
  echo "OK: the heading chain is repeated."
fi
exit "${fail}"
