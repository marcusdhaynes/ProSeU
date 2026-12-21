#!/usr/bin/env bash

# SUR CI diagnostics: capture output, re-emit redacted tail as annotation on failure (logs 403 unauthenticated)
if [ -z "${SUR_CI_WRAPPED:-}" ]; then
  export SUR_CI_WRAPPED=1; LOG=$(mktemp); set +e; bash "$0" "$@" >"$LOG" 2>&1; rc=$?; cat "$LOG"
  if [ $rc -ne 0 ]; then K=error; else K=notice; fi
  python3 sur/tools/ci-annotate.py "$LOG" $K 2>/dev/null || python sur/tools/ci-annotate.py "$LOG" $K 2>/dev/null || true
  exit $rc
fi
set -euo pipefail
cd "$(dirname "$0")/.."
node --version
node --test sur/tests/sur.test.mjs
# SECRET-FREE build: no keys in env, ever. Web config untouched.
unset GEMINI_API_KEY VITE_GEMINI_API_KEY NEXT_PUBLIC_GEMINI_API_KEY GOOGLE_API_KEY OPENAI_API_KEY SUPABASE_SERVICE_ROLE_KEY KRAKEN_API_KEY KRAKEN_API_SECRET GITHUB_PAGES SOMNIEL_WEB || true
export CI=true
npm install --no-audit --no-fund
npm run build:web

test -f dist/index.html
python3 sur/tools/scan-secrets.py dist proseu
rm -rf sur/dist/bundle && mkdir -p sur/dist/bundle
node sur/tools/build-bundle.mjs --src dist --out sur/dist/bundle --version 1.0.0 --build "${GITHUB_RUN_NUMBER:-1}" --created "$(date -u +%FT%TZ)" --blob-base https://marcusdhaynes.github.io/ProSeU/sur/objects/
cp -R dist sur/dist/bundle/interface
rm -f sur/dist/bundle/interface/sw.js sur/dist/bundle/interface/service-worker.js sur/dist/bundle/interface/server.cjs
find sur/dist/bundle/interface -name '*.map' -delete
python3 sur/tools/verify-artifact.py bundle sur/dist/bundle
tar -czf sur/dist/sur-bundle.tar.gz -C sur/dist/bundle .
ls -l sur/dist/sur-bundle.tar.gz && cat sur/dist/bundle/bundled-release.json
du -sh dist; find dist -type f | wc -l
