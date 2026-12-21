# Alpine 3.25 / PHP 8.5.14 validation — v3.1.0

Base: `33a268d46a34be0b78cfb92f913454c6363791b4` (v3.0.7).

The candidate uses digest-pinned Alpine 3.25, signed nginx.org Alpine 3.25 packages for NGINX 1.31.11 and its existing dynamic modules, and Alpine's PHP 8.5.14 packages. The NGINX public key is SHA-256-pinned; APK index/package signature checks remain enabled. No Alpine release repositories are mixed. NJS moves to 1.0.3 because that is the published module version. Node.js moves to 26.15.1; npm stays at 11.21.3 with tar 7.5.24. Existing nginx UID/GID 101, PHP paths, service scripts, workdir, log streams and SIGQUIT are retained.

## Final version check and adoption

On 2026-12-21, the [official Node.js download page](https://nodejs.org/en/download) and [release index](https://nodejs.org/dist/index.json) list **26.15.1 LTS** as the latest stable version; Node 27 is an alpha. Both exact fixed candidates below already contain Node 26.15.1-r0. Refreshing signed Alpine 3.25 indices on both architectures reports the same Node, PHP 8.5.14-r0 and Xdebug 3.5.3-r0 versions, with no installed APK upgrades available. npm remains at the approved 11.21.3 / tar 7.5.24 combination. No additional runtime package update was needed for release preparation; the Dockerfile and runtime regression test now require Node 26.15.1 rather than 26.15.0.

The final preparation reran the complete entrypoint/runtime/npm/Xdebug suite successfully on both exact fixed candidates. A direct Node-version check of all ten accepted complete production images (five consumers × two architectures) confirmed `v26.15.1`; there is no new Node runtime version relative to the existing acceptance results.

Compared with v3.0.7: Alpine 3.24 → 3.25, PHP CLI/FPM 8.5.13 → 8.5.14 and Node 24.24.0 → 26.15.1; NGINX 1.31.11, Composer 2.11.4, npm 11.21.3 and tar 7.5.24 stay at their tested versions. This is v3.1.0 rather than a routine v3.0.x patch because the Node major changes.

Adopt the versioned image gradually, with project-specific builds and smoke tests:

- Review Node engine constraints and rebuild native Node modules with the unchanged project lockfile; do not reuse old `node_modules` across Node majors.
- Enable `INERTIA_SSR_ENABLED=true` during both build and runtime when external SSR packages are required. The separately tested consumer packaging fix is not part of this base-image repository.
- Put custom INI files in the inherited `PHP_INI_DIR` (currently `/etc/php85`); avoid duplicate global `server_tokens` declarations in derived NGINX configs. Older PHP-8.3 consumers need their own configuration adaptation.
- Use hostnames for Reverb allowed origins and PHP-8.5-compatible PDO MySQL constants in consumer configuration. The separately prepared consumer fixes are not automatically included or deployed by this release.
- Keep `xdebug.log` empty until the packaged logger regression is fixed upstream. PHP error logging remains active; non-empty dedicated Xdebug log overrides can still crash.
- Existing Composer constraints rejecting PHP 8.5 need separate dependency work. The extra lockfile-only checks below are not full runtime acceptance for all consumers.

Main-branch and daily successful CI runs publish `latest`; version-tag runs publish `prowect/laravel:v3.1.0`. No consuming project is repinned or deployed by these base-image changes.

## Exact local builds

Both builds used `docker build --pull --no-cache --platform ...`:

| Architecture | Tag | Local image ID |
| --- | --- | --- |
| ARM64 | `docker-laravel:alpine325-arm64` | `sha256:3173edc8f1580730f05e24cb01da4326b2072de842cf05ec9d9e6449678a0f64` |
| AMD64 | `docker-laravel:alpine325-amd64` | `sha256:e5b30884c71da78c4b82514e8fdcb6add0370b1fd510d6f6b0366dcc9ecd1e2f` |

CLI and `php-fpm -v` report 8.5.14 on both images. Isolated HTTP requests through NGINX to live FPM return **`fpm-fcgi|80514` on both architectures**. These requests ran with `--network none` and tmpfs runtime directories. This is Docker validation, not just an extracted rootfs.

Fresh Laravel 12 and 13 production/Vite builds and application HTTP health tests passed on ARM64. The PR workflow additionally runs Laravel 12/13 on ARM64 as well as AMD64. These local results do not replace CI or existing consumer acceptance tests.

## Xdebug logger compatibility fix

The failure was isolated to **non-empty `xdebug.log`**, rather than a combination of modes. All individual modes and their combined configuration start successfully with the default empty log target. `/dev/stdout`, `/dev/stderr`, `/proc/self/fd/1`, `/proc/self/fd/2` and a regular writable file reproduce the startup trap. The earlier native AMD64 CI exited 132; ARM64 exited 133; v3.0.7 passed the same comparison.

The template now explicitly retains the default empty `xdebug.log`. This avoids the broken dedicated logger while keeping `develop,coverage,debug,profile`, trigger semantics, IDE settings and `xdebug.log_level` unchanged. Xdebug documents that critical errors and errors also use PHP's error logging: https://xdebug.org/docs/all_settings#log_level . This is a configuration workaround for the package combination, not a claim that arbitrary non-empty custom log targets are fixed. Consumers overriding this setting must also leave it empty pending an upstream/package fix.

Exact local fixed images (previous candidate plus only the updated Xdebug template):

| Architecture | Tag | Local image ID |
| --- | --- | --- |
| ARM64 | `docker-laravel:xdebug-fix-arm64` | `sha256:f859f43899b29ceba55d662f044ce9fa1ef2f88276a825c0555e573ef1a82460` |
| AMD64 | `docker-laravel:xdebug-fix-amd64` | `sha256:1464e5f169fcb6da77e9bd30b5baa5c188e849b3d082891abce70591611979e4` |

`tests/xdebug.sh` passes on both fixed images. It verifies the unchanged modes, module-list startup, an actual local DBGp init/detach handshake, executed/unexecuted coverage lines, a triggered valid profiler artifact, and a live NGINX-to-FPM request reporting `fpm-fcgi|80514` with Xdebug loaded. Tests run without external network access; temporary profiling data is cleaned up. The full runtime suite invokes this test in addition to the existing `XDEBUG_ENABLED=true` entrypoint test. The complete Docker rebuild and regression suite are run again by the PR workflow.

## Storage recovery and complete consumer images

The Docker VM initially had only about **1.1 GiB available** on its 365.6 GiB filesystem, despite approximately 217 GiB free on the host. Inventory showed about 176 GB in volumes, 159 GB in images, and 607 dangling images. The narrowly scoped command `docker image prune --force --filter until=168h` reclaimed **30.66 GB**, leaving about **33.5 GiB available** before the full builds. It removes untagged/unreferenced images of the specified creation age. No volume prune, container prune, Docker reset or disk resizing was performed. All 879 pre-existing volumes and 118 pre-existing containers were retained at the subsequent check; own test services are separately removed after validation.

**All twelve final complete consumer builds passed without Docker cache:** five production images on ARM64 and AMD64, plus the API's CI target on both architectures. Committed source snapshots and unchanged Composer/npm lockfiles were used; dirty consumer working trees were preserved. For the original full build matrix, only the `FROM prowect/laravel:…` references were substituted in temporary Dockerfiles with the exact fixed local candidate for each architecture. The older consumer's final builds also used its existing CI's non-secret realtime build arguments. Its additional AMD64 CI-argument rebuild encountered a host-wide loss of public network connectivity. The successful offline retry used existing exact package archives through temporary build-stage cache mounts; lockfiles and install/build scripts were not bypassed, Docker layer caching stayed disabled, and the caches were not copied into the final image. npm audit could not run offline; no new security scan is claimed. `--pull=false` retained those exact local bases; all final image RootFS layer prefixes were checked against their candidate image IDs.

The following table records the initial complete-image results **before** the separately validated consumer corrections in the next section. Those two initial failures are resolved by those corrections.

Application code and vendor directories came from the **complete derived images**, without source/vendor bind mounts. Production-runtime tests used the original image entrypoints and configurations. For PHPUnit, locked dev dependencies were added only inside disposable production-image test containers when absent; the final images were not changed. The API's real CI images were tested directly with their existing dev dependencies. Database fixtures were initialized by their unchanged migrations before running suites.

| Consumer scope | PHP suite per architecture | Complete-image outcome |
| --- | --- | --- |
| Primary website | 501 tests, 25 existing skips | Build passed. MySQL 5.7.44, actual NGINX/FPM requests, real admin login route, SSR health and existing public-page HTTP/SEO smoke tests, Horizon job and scheduler callback passed. Full ICU data was installed by the actual consumer Dockerfile. Earlier isolated source acceptance also covered MySQL 8.4.11. |
| Existing SSR application | 1,214 tests, 13 existing skips | Build and PHP tests passed. MySQL 9.0.1, HTTP login, jobs on all three configured queues and scheduler work. **Explicit SSR startup fails in the complete image:** `node_modules` is removed because SSR is not enabled during the Dockerfile build, while the SSR bundle imports external Vue/Inertia packages. |
| Existing control panel | 319 tests | Build, MySQL 5.7.44, login, actual Redis job, scheduler callback and qpdf handling of a real PDF passed. Actual APK installation was used; no staged tools or libraries were mounted. Its production target removes npm as already specified by that project's Dockerfile. |
| Older PHP 8.3 consumer | 132 tests, 2 deprecations | Build passed with existing CI realtime arguments. Its unchanged NGINX config duplicates the base image's `server_tokens` directive and blocks HTTP startup; reproduced previously with v3.0.6/v3.0.7. Its PHP 8.3 INI destination and URL-valued Reverb origin whitelist still require adaptation when moving to v3. |
| Existing API | 288 tests, strict warning/risky/deprecation flags | Both production and CI targets passed. PostgreSQL 16.16, original production entrypoint, own NGINX/FPM configuration/workdir, HTTP readiness, separate queue/scheduler containers from the same production image, real database job and scheduler callback passed. |

The SSR application's new packaging finding is **also reproduced with a complete v3.0.7 image and Node 24.24.0**: its SSR process cannot resolve `vue`. This is not a new Node-26 regression. Its existing Compose files do not currently enable SSR, so HTTP/queue operation without SSR is distinguished from the specifically requested SSR capability. The earlier bind-mounted acceptance had preserved `node_modules` through an explicit SSR build setting; that did not validate the project's default Dockerfile cleanup. No consumer file or base entrypoint was silently changed to hide the failure.

The older consumer's two deprecated PDO constants were reproduced on PHP 8.5.13/v3.0.7. Earlier separate role checks proved actual Redis processing and full Reverb protocol/event delivery with explicit host-only local origin values; its unchanged URL-valued whitelist is rejected by both the candidate and v3.0.7. Those role checks do not approve its unchanged full-image HTTP configuration.

All application/database tests used an internal network, synthetic credentials and empty ephemeral database schemas plus existing project fixtures. No production services/data/secrets were used. Redis validation used 7.4.12. Local ARM64 was native; local AMD64 used Docker emulation; the earlier base-image CI also covered native AMD64. No production-data migration, browser E2E, deployment or rollback acceptance is implied.

Fifteen additional local consumer repository snapshots received production Composer **lockfile platform checks only** on both architectures: ten passed; five older dependency sets reject PHP 8.5 and fail with v3.0.7 as well. This does not establish their active deployment status, frontend compatibility or runtime acceptance.

Previously recorded Trivy 0.77.0 scans of the candidate bases report **21 HIGH (all tar 7.5.24), 0 CRITICAL**. The scanner warned that Alpine 3.25 was absent from its EOL list. Scans remain informational; no new scan of these derived images is claimed in this build-validation step and no suppression was added.

Detailed private full-image evidence is under `/tmp/laravel-full-images/RESULTS.md` and adjacent JSON/log files: source commits, unchanged lockfile hashes, exact build commands, Dockerfile diffs, full image IDs, layer-prefix checks, JUnit, runtime and storage-preservation evidence. Earlier bind-mounted acceptance remains under `/tmp/laravel-fixed-consumers/`; earlier base-build/Trivy evidence remains under `/tmp/laravel-alpine325-validation/`. Private consumer details are intentionally not copied into this public repository.

## Consumer corrections validated

The two complete-image blockers described above have now been corrected in separate, **uncommitted** consumer worktrees. All four corrected complete images passed no-cache builds, platform checks, unchanged-lockfile verification and runtime acceptance on native ARM64 / emulated AMD64 with the exact fixed candidate bases.

- The SSR application explicitly enables SSR during its build so required Vue/Inertia dependencies survive packaging. Its new shipped-image smoke test fails against the old defective image and passes against both corrected images; both existing build jobs run that check before their unchanged push steps. All 1,214 PHP cases passed per architecture with the same 13 existing skips. Actual SSR login HTML, three Horizon queues and scheduler processing passed.
- The older consumer uses its inherited PHP version for the custom INI destination and conditionally deduplicates `server_tokens` while preserving `off` on old/new bases. `nginx -t` is part of the build. PDO CA options were verified without deprecations under PHP 8.3.29 and 8.5.14. Reverb accepts explicitly configured hosts and normalizes legacy URL entries; new cases cover defaults, malformed/empty input and existing patterns. Both complete images passed login, correct PHP-INI loading, headers without NGINX version disclosure, Redis queue and scheduler checks. Separate Reverb containers passed full event delivery with host/legacy-URL values and rejected an unlisted lookalike origin. All 141 PHP cases passed per architecture with strict warning/risky/deprecation flags and no remaining PDO deprecations.

Composer/npm lockfiles and package versions were not changed. Published base-image pins in consumer source files remain unchanged; only isolated build contexts selected the fixed local candidate. Existing dirty main worktrees were preserved and checked by diff/status hashes. No consumer commit, push, merge, release or deployment was made. Private patches, exact image IDs, source baselines, JUnit and runtime proofs are under `/private/tmp/laravel-consumer-fixes/RESULTS.md` and adjacent files. This is not a claim of a remote CI run or full browser E2E acceptance.

## Release recommendation

The recorded tests support a **versioned base-image release and gradual adoption**, with the migration requirements and known limitations above. The default-config Xdebug crash is addressed and feature-tested on both architectures. The no-cache base-image workflow and Laravel 12/13 checks passed for the logger-fix commit in [CI run 50665507037](https://github.com/Prowect/Docker-Laravel/actions/runs/50665507037). The release-preparation commit reruns the same workflow before merge; the final PR and tag CI results are authoritative for publication.

All five priority consumers passed the tested complete-image functional scope on both architectures, including the two separate consumer corrections documented above. Those corrections remain outside this PR and must be integrated before those consumers switch images. Private evidence and patches remain outside this public repository; no private application source or source commits are published here. Finish project-specific acceptance for other active consumers during the gradual rollout. No full browser E2E, production-data migration, deployment or rollback approval is implied.

The acknowledged 21 HIGH npm/tar findings remain visible and informational under the agreed policy; a successful scan does not mean zero vulnerabilities. Version selection and release notes explicitly disclose the Node major change and custom Xdebug logger limitation. The user authorized base-image merge and release on 2026-12-21; consuming-project rollouts are a separate step.
