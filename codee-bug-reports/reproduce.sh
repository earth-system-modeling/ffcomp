#!/usr/bin/env bash
#
# Reproduce Codee formatter bugs found while formatting the TEMPO microphysics
# sources. See README.md.
#
# Usage: ./reproduce.sh [path/to/.codee-format]
#
# Each file in cases/ is copied to a temporary directory and formatted three
# times with `codee format`. The script prints Codee's messages and the changes
# made by each pass. The files in cases/ are never modified.
#
# Without an argument, Codee uses its default preset, because the temporary
# directory has no .codee-format. Set CODEE to the codee binary if it is not
# on PATH.

set -euo pipefail

CODEE=${CODEE:-codee}
here=$(cd "$(dirname "$0")" && pwd)

config_args=()
if [[ $# -gt 0 ]]; then
  config_args=(--config "$(realpath "$1")")
  echo "Configuration: $(realpath "$1")"
else
  echo "Configuration: Codee default preset"
fi

work=$(mktemp -d)
trap 'rm -rf "${work}"' EXIT

"${CODEE}" --version | head -n 1

for case in "${here}"/cases/*.F90; do
  name=$(basename "${case}")
  cp "${case}" "${work}/${name}"
  echo
  echo "=================== ${name}"
  for pass in 1 2 3; do
    cp "${work}/${name}" "${work}/before.txt"
    echo "------------------- pass ${pass}"
    "${CODEE}" format --verbose "${config_args[@]}" "${work}/${name}" 2>&1 \
      | grep -E 'Syntax error|formatted file' | sed -e 's/^.*codee: //' -e "s|${work}/||g" || true
    if diff -q "${work}/before.txt" "${work}/${name}" > /dev/null; then
      echo "(no changes)"
    else
      diff "${work}/before.txt" "${work}/${name}" || true
    fi
  done
done
