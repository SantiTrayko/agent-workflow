#!/usr/bin/env bash
# Falla si en los archivos staged aparece un término que no debería estar en el kit
# (nombres de empresas, clientes, repos o herramientas internas).
# La lista es personal y vive FUERA del repo, para no publicarla:
#   ~/.config/agent-workflow/deny-terms   (un término por línea, sin distinguir mayúsculas; # para comentarios)
# Uso: scripts/check-agnostic.sh [--all]   (--all revisa todo el repo en vez de lo staged)
set -euo pipefail
LIST="${AGENT_WORKFLOW_DENY_TERMS:-$HOME/.config/agent-workflow/deny-terms}"
[ -f "$LIST" ] || exit 0
terms="$(grep -vE '^\s*(#|$)' "$LIST" | paste -sd'|' -)"
[ -n "$terms" ] || exit 0
cd "$(git rev-parse --show-toplevel)"
if [ "${1:-}" = "--all" ]; then files="$(git ls-files)"; else files="$(git diff --cached --name-only --diff-filter=ACMR)"; fi
[ -n "$files" ] || exit 0
hits="$(printf '%s\n' "$files" | grep -vE '\.(pdf|png|jpg)$' | while read -r f; do
  [ -f "$f" ] && grep -nIiE "$terms" "$f" | sed "s|^|$f:|" || true
done)"
if [ -n "$hits" ]; then
  echo "✗ El kit tiene que ser agnóstico y apareció algo de la lista ($LIST):" >&2
  echo "$hits" >&2
  echo "  Cambialo por un ejemplo neutro, o commiteá con --no-verify si es a propósito." >&2
  exit 1
fi
