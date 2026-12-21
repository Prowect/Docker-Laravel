# Changelog

All notable changes to this project are documented in this file.

## [3.1.0] - 2026-12-21

### Changed

- Move from Alpine 3.24 to digest-pinned Alpine 3.25 and require PHP CLI/FPM 8.5.14; retain PHP 8.5 paths and all existing extensions.
- Update Node.js 24 to the current stable LTS 26.15.1; require at least that patch within Node 26. npm remains 11.21.3 with its API-compatible tar 7.5.24 patch.
- Install NGINX 1.31.11 and existing modules from the signed nginx.org Alpine 3.25 repository with a checksum-pinned signing key; update NJS to 1.0.3.
- Avoid the packaged Xdebug logger startup crash by leaving `xdebug.log` empty. Existing develop/debug/coverage/profile modes and PHP error logging remain available; custom non-empty Xdebug log targets remain affected.

### Validation and adoption

- Verify CLI and live NGINX-to-FPM PHP version, real Xdebug DBGp/coverage/profiling, npm archives/lockfiles/ci/npx, and Laravel 12/13 production builds and HTTP on AMD64 and ARM64.
- Complete no-cache production-image builds and database, HTTP, frontend/SSR, queue, scheduler and realtime checks for five existing consumers on both architectures with unchanged lockfiles. Two consumers required separate packaging/configuration corrections, which must be adopted before switching their base image. See [validation and migration notes](ALPINE325-VALIDATION.md).
- Rebuild native Node dependencies for Node 26 and check project engine constraints. PHP dependency sets rejecting PHP 8.5 require separate project updates.
- Keep 21 acknowledged HIGH findings in npm's tar dependency visible and non-blocking; 0 CRITICAL in the recorded candidate scans. No suppressions or tar-8 API substitution.
- Retain users, permissions, workdir, entrypoint, service scripts and the combined build/production image. Daily rebuilds refresh `latest`; versioned tags support gradual project adoption.

## [3.0.7] - 2026-12-15

### Security

- Require fixed BusyBox, OpenSSL, libxml2, Node.js 24 and SQLite packages from Alpine 3.24.
- Patch npm's internal tar to the API-compatible 7.5.24 release and remove the older duplicate Alpine npm installation while preserving tool paths. The 21 findings requiring tar 8 remain acknowledged and unresolved.
- Scan AMD64 and ARM64 images with Trivy 0.77.0. HIGH/CRITICAL findings remain visible in workflow warnings, the job summary and JSON reports without blocking publication or hiding unfixed findings.

### Changed

- Update NGINX from 1.31.9 to 1.31.11 with a pinned multi-architecture digest, Composer from 2.11.2 to the verified 2.11.4 release, and Node.js from 24.22.3 to 24.24.0.
- Retain PHP 8.5.13, npm 11.21.3, all existing PHP extensions and the combined development/build/production image.
- Restrict the Docker build context to runtime sources and remove the npm installation cache.

### Added

- Daily fresh security rebuilds and a manual CI trigger; builds, functional tests and scan execution must succeed. Vulnerability findings are informational.
- Renovate configuration for compatible NGINX, npm, tar, Trivy and GitHub Actions updates without automatic merges.
- npm archive/lockfile/ci/npx tests and real Laravel 12/13 production-build and HTTP tests.
- Security update report with before/after package versions, scan results and compatibility limits. Existing Laravel 12.20.0 examples fail on the same PHP constraints with v3.0.6 and this release; their dependencies require a project-level update.

## [3.0.6] - 2026-11-20

### Security

- Require PHP 8.5.13 or newer within PHP 8.5 from Alpine 3.24; verify CLI, FPM, and extensions on AMD64 and ARM64.

## Unreleased

### Security

- Require the fixed Alpine 3.24 packages for Brotli, curl/libcurl, and Node.js 24 during image builds.

### Changed

- Updated the NGINX Alpine 3.24 base image to 1.31.8.
- Updated GitHub checkout and Docker Actions to their Node.js 24 releases.

## [3.0.3] - 2026-10-21

### Changed

- Replaced the custom PHP build with Alpine 3.24's PHP 8.5.12 packages on AMD64 and ARM64.
- Custom PHP configuration mounts use `/etc/php85` again.

## [3.0.2] - 2026-10-21

### Changed

- Updated the Alpine 3.24 base image to NGINX 1.31.7 and Composer to 2.10.3.
- Kept Node.js on the 24 LTS line and npm on Alpine's current packages; `apk upgrade` refreshes all installed Alpine packages during the build.
- Use the official PHP 8.5.12 image and compile extensions against it. PHP-FPM and CLI both use the fixed release.
- Custom PHP configuration mounts must use `/usr/local/etc/php` instead of Alpine's `/etc/php85` paths.

### Added

- CI builds and tests the image on AMD64 and ARM64 before publishing the multi-architecture image.

## [3.0.1] - 2026-07-20

### Security

- Upgraded NGINX from 1.31.2 to 1.31.3 to fix the `map` and regular-expression heap buffer overflow tracked as CVE-2026-42533.
- The NGINX update also fixes CVE-2026-60005 in `ngx_http_slice_module` and CVE-2026-56434 in `ngx_http_ssi_module`.
- Updated and pinned the NGINX base image to Alpine Linux 3.24 to prevent packages from different Alpine releases being mixed.
- Kept the bundled Node.js runtime on the 24 LTS release line while updating Alpine packages.

## [3.0.0] - 2026-07-19

### Breaking changes

- Upgraded the runtime from PHP 8.3 to PHP 8.5. Applications must use Composer dependencies compatible with PHP 8.5.
- Upgraded Alpine Linux from 3.22 to 3.23, NGINX from 1.29 to 1.31, and the bundled Node.js runtime to 24.15.
- The entrypoint now uses strict error handling and exits as soon as a setup command fails. Builds or containers that depended on ignored Composer, npm, Artisan, migration, or seeding failures must be corrected.
- Production build mode now runs `composer install --no-dev --optimize-autoloader` and always runs `npm ci` when a `package.json` is present. Lock files must be present and compatible.
- `ONSTART_SEEDER_WAIT` now defaults to `true`, so seeder failures stop startup by default.
- Custom `/entrypoint.sh` scripts now receive the image command and all arguments through `"$@"`.
- The Docker healthcheck now uses the reserved internal endpoint `http://127.0.0.1:8081/healthz`.

### Added

- Added deterministic, verified Composer 2.10.2 installation.
- Added build-only Laravel defaults that avoid external cache, session, queue, and database dependencies unless explicitly configured.
- Added local base-image and derived-Laravel test scripts, including repeatable parallel builds.
- Added a Trivy vulnerability scan to GitHub Actions for high and critical vulnerabilities.
- Added an isolated NGINX health server that remains available when derived images replace the public server configuration.

### Security

- Disabled NGINX version tokens globally.
- Disabled PHP version exposure and removed the `X-Powered-By` response header globally.
- Disabled `cgi.fix_pathinfo`.
- Updated Alpine packages during the image build.

### Fixed

- Composer dependencies are installed deterministically during every image build, preventing intermittent missing `vendor` directories in derived images.
- Entrypoint failures now propagate their original exit code.
- Synchronous seeder failures now stop startup.
- Queue workers no longer start when no asynchronous queue connection is configured.
- Inertia SSR builds retain runtime Node.js dependencies only when explicitly enabled.
