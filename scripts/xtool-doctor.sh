#!/usr/bin/env bash
# Read-only environment and package check for Jarvis WSL2 + xtool. Run from package root.
set +e
pass=0; missing=0
run_check() {
  label="$1"; shift
  if "$@" >/tmp/jarvis-check.out 2>&1; then printf '[OK]   %s\n' "$label"; pass=$((pass+1));
  else printf '[MISS] %s\n' "$label"; sed -n '1,3p' /tmp/jarvis-check.out | sed 's/^/       /'; missing=$((missing+1)); fi
}
run_check 'Swift 6.4 toolchain' bash -c 'swift --version | grep -q "Swift version 6.4"'
run_check 'xtool CLI' xtool --help
run_check 'usbmuxd' usbmuxd --help
run_check 'ideviceinfo utility' ideviceinfo --version
run_check 'iPhone USB connection' ideviceinfo
run_check 'xtool.yml' test -f xtool.yml
run_check 'SwiftPM package graph' swift package dump-package
if [ -f Package.swift ]; then
  run_check 'JarvisCore tests' swift test
  run_check 'JarvisApp package product' swift build -c release
else
  echo '[SKIP] Run from Jarvis package root'
  missing=$((missing+1))
fi
printf '\nSummary: %s passed, %s missing\n' "$pass" "$missing"
[ "$missing" -eq 0 ]
