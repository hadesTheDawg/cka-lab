#!/usr/bin/env bash
# Run on your laptop. Copies the exam runner + grader to cka-cp1:~/cka-exam/.
# The answer key (private/answers.md) is deliberately NOT copied — it stays on your laptop.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="${1:-cka-cp1}"

files="exam.sh lib.sh README.md questions-easy.md questions-medium.md questions-hard.md"
priv=""
for f in check.sh sabotage.sh; do [ -f "$DIR/private/$f" ] && priv="$priv private/$f"; done
[ -n "$priv" ] || echo "!! private/check.sh and private/sabotage.sh not found — grading and M8/H2/H3 won't work"

# shellcheck disable=SC2086
tar -C "$DIR" -cf - $files $priv \
  | ssh "$TARGET" 'mkdir -p ~/cka-exam && tar -C ~/cka-exam -xf - && chmod 700 ~/cka-exam ~/cka-exam/private 2>/dev/null; chmod +x ~/cka-exam/exam.sh; ls -R ~/cka-exam'
echo
echo "Done. On $TARGET:  ~/cka-exam/exam.sh setup easy"
