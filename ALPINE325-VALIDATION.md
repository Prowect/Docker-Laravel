# Alpine 3.25 / PHP 8.5.14 candidate — not release-ready

Base: `33a268d46a34be0b78cfb92f913454c6363791b4` (v3.0.7).

The candidate uses digest-pinned Alpine 3.25, signed nginx.org Alpine 3.25 packages for NGINX 1.31.11 and its existing dynamic modules, and Alpine's PHP 8.5.14 packages. The NGINX public key is SHA-256-pinned; APK index/package signature checks remain enabled. No Alpine release repositories are mixed. NJS moves to 1.0.3 because that is the published module version. Node.js moves to 26.15.1; npm stays at 11.21.3 with tar 7.5.24. Existing nginx UID/GID 101, PHP paths, service scripts, workdir, log streams and SIGQUIT are retained.

## Exact local builds

Both builds used `docker build --pull --no-cache --platform ...`:

| Architecture | Tag | Local image ID |
| --- | --- | --- |
| ARM64 | `docker-laravel:alpine325-arm64` | `sha256:3173edc8f1580730f05e24cb01da4326b2072de842cf05ec9d9e6449678a0f64` |
| AMD64 | `docker-laravel:alpine325-amd64` | `sha256:e5b30884c71da78c4b82514e8fdcb6add0370b1fd510d6f6b0366dcc9ecd1e2f` |

CLI and `php-fpm -v` report 8.5.14 on both images. Isolated HTTP requests through NGINX to live FPM return **`fpm-fcgi|80514` on both architectures**. These requests ran with `--network none` and tmpfs runtime directories. This is Docker validation, not just an extracted rootfs.

Fresh Laravel 12 and 13 production/Vite builds and application HTTP health tests passed on ARM64. The PR workflow additionally runs Laravel 12/13 on ARM64 as well as AMD64. These local results do not replace CI or existing consumer acceptance tests.

## Blocking regression

The full existing Xdebug configuration causes exit **133 (SIGTRAP)** in the ARM64 candidate. The same command exits **0** with v3.0.7. Loading Xdebug alone and using debug mode alone succeeds; the combined existing profile does not. The runtime test retains the failing assertion; it is moved after the FPM checks so the diagnostic coverage remains visible.

Minimal comparison, using each image as `IMAGE`:

```sh
docker run --rm --ulimit core=0 --entrypoint php "$IMAGE" \
  -d zend_extension=xdebug.so \
  -d xdebug.mode=develop,coverage,debug,profile \
  -d xdebug.start_with_request=trigger \
  -d xdebug.log=/dev/stdout -d xdebug.log_level=0 -m
```

The functional commit's [GitHub CI run](https://github.com/Prowect/Docker-Laravel/actions/runs/50664339572) independently reproduces a failure on native AMD64: npm tests and the live FPM version check pass, then enabling the existing Xdebug configuration exits **132 (SIGILL)**. The local emulated AMD64 diagnostic hung and was stopped (137), so it is not treated as an additional successful test.

This regression requires resolution before merging or releasing. The candidate does not disable Xdebug features to bypass it.

## Infrastructure and consumer coverage

The local Docker filesystem reports **100% usage / zero available bytes** (365.6 GiB filesystem, approximately 348.9 GiB used). Full entrypoint/npm runs encountered `ENOSPC`; one concurrent AMD64 run ended with exit 137. No unrelated Docker images, volumes, containers or global caches were pruned.

Consumer checks therefore use isolated host-mounted temporary source/build/cache directories and the exact ARM64 image above. Existing project Git commits and unchanged Composer/npm lockfile hashes are recorded in the private local validation evidence. No production environment files or services are used. Consumer sources are not modified; dirty working trees are tested using their committed snapshots and are reported as such.

The primary website passed Composer platform checks, client/admin/SSR builds, application PHP-FPM `/up`, SSR `/health`, existing home-rendering tests and Austrian locale checks. Full ICU data was supplied from signed Alpine packages as required by that consumer's existing Dockerfile. The other four requested primary consumers passed Composer/platform and frontend builds (including configured SSR builds). Full derived Dockerfiles, all runtime roles, database-specific tests and all additional discovered consumers are **not** thereby validated. Database-dependent smoke tests require appropriate isolated database fixtures; SQLite limitations are recorded rather than bypassed.

Additional isolated role checks passed: CRM migrations, empty database queue and a Reverb websocket handshake; eDriveLog migrations, scheduler registration and an empty database queue. CCP role bootstrap is blocked by its MySQL-specific `CHANGE` migration under SQLite. WebRestaurant's SQLite foreign-key migration failure was reproduced with v3.0.7. These are limited smoke checks, not complete role acceptance.

Fresh Trivy 0.77.0 scans of both exact candidate images report **21 HIGH (all tar 7.5.24), 0 CRITICAL**. The scanner warns that Alpine 3.25 is not present in its EOL list; the scans are informational and do not replace functional validation. JSON reports are in the private evidence directory.

Detailed private logs, source commits, lockfile SHA-256 hashes, consumer results and candidate IDs are under `/tmp/laravel-alpine325-validation/` on the task host. They are intentionally not copied into this public repository.

## Release recommendation

**Keep this PR as a draft. No merge, tag, image publication or deployment.** Resolve Xdebug, complete the full regression suite on both architectures, and finish consumer/runtime/worker/scheduler/Reverb verification before seeking release approval. A green generic base-image build alone is insufficient. Trivy remains informational under the agreed policy; the fresh candidate scans still show the 21 acknowledged tar findings.
