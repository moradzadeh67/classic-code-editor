#!/bin/zsh -l
# Runs the analyzer and the unit tests, and keeps the output in
# .theme_backup/check.txt so it can be read afterwards. Changes nothing else.
cd "${0:A:h}/.." || exit 1
mkdir -p .theme_backup
out=.theme_backup/check.txt
export PATH="$PATH:$HOME/flutter/bin:$HOME/development/flutter/bin:$HOME/Developer/flutter/bin:/opt/homebrew/bin"
{
  echo "START $(date)"
  flutter --version
  echo "== ANALYZE"; flutter analyze; echo "ANALYZE EXIT $?"
  echo "== TEST"; flutter test --reporter expanded; echo "TEST EXIT $?"
  echo "FINISHED $(date)"
} 2>&1 | tee "$out"
