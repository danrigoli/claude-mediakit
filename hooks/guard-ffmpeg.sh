#!/usr/bin/env bash
# PreToolUse guard for Bash commands.
# Blocks an ffmpeg invocation whose OUTPUT path is also one of its -i INPUTS
# (a destructive in-place overwrite that silently corrupts the source).
# Best-effort: if the payload can't be parsed, the command is allowed through.
set -euo pipefail

PAYLOAD="$(cat)"

# Extract the bash command from the hook JSON, trying jq then node, else give up (allow).
extract_command() {
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$PAYLOAD" | jq -r '.tool_input.command // ""' 2>/dev/null && return 0
  fi
  if command -v node >/dev/null 2>&1; then
    printf '%s' "$PAYLOAD" | node -e '
      let s=""; process.stdin.on("data",d=>s+=d).on("end",()=>{
        try { process.stdout.write((JSON.parse(s).tool_input||{}).command||""); } catch { process.stdout.write(""); }
      });' 2>/dev/null && return 0
  fi
  printf ''
}

CMD="$(extract_command)"
[ -z "$CMD" ] && exit 0
case "$CMD" in
  *ffmpeg*) ;;
  *) exit 0 ;;
esac

# Tokenize and collect -i inputs and the trailing output (last token that isn't a flag/flag-value).
# This is a heuristic over a single ffmpeg invocation.
read -ra TOKENS <<< "$CMD"
inputs=()
output=""
prev=""
for tok in "${TOKENS[@]}"; do
  if [ "$prev" = "-i" ]; then
    inputs+=("$tok")
  fi
  case "$tok" in
    -*) : ;;            # a flag; not the output
    *) output="$tok" ;; # last non-flag token wins (the output URL)
  esac
  prev="$tok"
done

[ -z "$output" ] && exit 0

basename_of() { printf '%s' "${1##*/}"; }
for in in "${inputs[@]}"; do
  if [ "$in" = "$output" ] || [ "$(basename_of "$in")" = "$(basename_of "$output")" ]; then
    echo "claude-mediakit: refusing ffmpeg that writes its output over an input file (\"$output\")." >&2
    echo "Write to a new path instead, e.g. \"${output%.*}.out.${output##*.}\"." >&2
    exit 2   # exit code 2 blocks the tool call and feeds stderr back to Claude
  fi
done

exit 0
