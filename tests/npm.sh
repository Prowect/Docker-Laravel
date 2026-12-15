#!/bin/sh
set -eu

IMAGE=${1:-docker-laravel:test}

# Local tarballs exercise npm's archive API without a registry dependency.
docker run --rm -i --entrypoint /bin/sh "$IMAGE" -s <<'SH'
set -eu
test "$(readlink -f /usr/bin/npm)" = "$(readlink -f /usr/local/bin/npm)"
test "$(readlink -f /usr/bin/npx)" = "$(readlink -f /usr/local/bin/npx)"
node-gyp --version
node - "$(npm root -g)/npm" <<'JS'
const assert = require('node:assert/strict');
const root = process.argv[2];
const version = require(`${root}/node_modules/tar/package.json`).version;
assert.equal(version.split('.')[0], '7', 'npm still requires the tar 7 API');
const [, minor, patch] = version.split('.').map(Number);
assert.ok(minor > 5 || (minor === 5 && patch >= 24));
const tar = require(`${root}/node_modules/tar`);
assert.equal(typeof tar.x, 'function');
assert.equal(typeof tar.c, 'function');
assert.equal(require('/usr/lib/node_modules/npm/node_modules/tar/package.json').version, version);
JS
test "$(find /usr -type f -path '*/tar/package.json' | wc -l)" -eq 1

test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT
mkdir -p "$test_dir/package" "$test_dir/app" "$test_dir/home"
cat > "$test_dir/package/package.json" <<'JSON'
{"name":"prowect-npm-smoke","version":"1.0.0","bin":{"prowect-npm-smoke":"cli.js"}}
JSON
printf '#!/usr/bin/env node\nconsole.log("npm-archive-ok");\n' > "$test_dir/package/cli.js"
chmod +x "$test_dir/package/cli.js"
cd "$test_dir/package"
npm pack --ignore-scripts --pack-destination "$test_dir" > /dev/null
cd "$test_dir/app"
printf '{"private":true,"dependencies":{"prowect-npm-smoke":"file:../prowect-npm-smoke-1.0.0.tgz"}}\n' > package.json
npm install --package-lock-only --ignore-scripts --no-audit --no-fund
chown -R nginx:nginx "$test_dir"
# Vite and development installs run as nginx in consuming projects.
chpst -u nginx env HOME="$test_dir/home" npm ci --no-audit --no-fund
test "$(chpst -u nginx env HOME="$test_dir/home" npx --no-install prowect-npm-smoke)" = npm-archive-ok
SH

echo "npm archive, lockfile, ci and npx tests passed."
