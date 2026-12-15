#!/bin/sh
set -eu

IMAGE=${1:-docker-laravel:test}
MAJOR=${2:-12}
case "$MAJOR" in
    12|13) ;;
    *) echo "Usage: tests/laravel.sh [image] [12|13]" >&2; exit 2 ;;
esac

TEST_DIRECTORY=$(mktemp -d)
cleanup() {
    docker run --rm --entrypoint chown -v "$TEST_DIRECTORY:/fixtures" "$IMAGE" \
        -R "$(id -u):$(id -g)" /fixtures > /dev/null 2>&1 || true
    rm -rf "$TEST_DIRECTORY"
}
trap cleanup EXIT

# Resolve fresh public skeletons; never copy credentials from a local project.
docker run --rm -e "LARAVEL_MAJOR=$MAJOR" \
    -v "$TEST_DIRECTORY:/fixtures" --entrypoint /bin/sh "$IMAGE" -c '
    set -eu
    export COMPOSER_ALLOW_SUPERUSER=1
    composer create-project --no-interaction --prefer-dist --no-install --no-scripts \
        laravel/laravel /fixtures/app "^${LARAVEL_MAJOR}.0"
    cd /fixtures/app
    composer install --no-interaction --prefer-dist --no-progress --no-dev --no-scripts
    php -r '\''$f=".env.example"; file_put_contents($f, preg_replace("/^APP_KEY=.*$/m", "APP_KEY=base64:".base64_encode(random_bytes(32)), file_get_contents($f)));'\''
    if [ -f package.json ]; then
        npm install --package-lock-only --ignore-scripts --no-audit --no-fund
    fi
    php -r '\''require "vendor/autoload.php"; if (explode(".", Illuminate\Foundation\Application::VERSION)[0] !== getenv("LARAVEL_MAJOR")) { exit(1); }'\''
    '

TEST_APP_HTTP_PATH=/up ./tests/integration.sh "$IMAGE" "$TEST_DIRECTORY/app" "laravel-$MAJOR"
