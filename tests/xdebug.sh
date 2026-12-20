#!/bin/sh
set -eu
IMAGE=${1:-docker-laravel:test}
TEST_DIRECTORY=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
docker run --rm -i --ulimit core=0 --network none \
    --tmpfs /tmp:rw,size=64m --tmpfs /data/www:rw,size=8m \
    --tmpfs /run --tmpfs /var/log/nginx \
    -v "$TEST_DIRECTORY:/tests:ro" --entrypoint /bin/sh "$IMAGE" -s <<'CONTAINER'
set -eu
ln -sf "$PHP_INI_DIR/templates/xdebug.ini" "$PHP_INI_DIR/conf.d/xdebug.ini"
php -m | grep -Fx xdebug
php /tests/xdebug.php
mkdir -p /data/www/public
cat > /data/www/public/index.php <<'PHP'
<?php
echo PHP_SAPI.'|'.PHP_VERSION_ID.'|'.ini_get('xdebug.mode').'|'.ini_get('xdebug.log');
PHP
expected="fpm-fcgi|$(php -r 'echo PHP_VERSION_ID;')|develop,coverage,debug,profile|"
php-fpm -F -y "$PHP_INI_DIR/php-fpm.conf" -c "$PHP_INI_DIR" &
fpm_pid=$!
nginx -g 'daemon off;' &
nginx_pid=$!
trap 'kill "$nginx_pid" "$fpm_pid" 2>/dev/null || true' EXIT
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    result=$(curl --fail --silent http://127.0.0.1/index.php || true)
    if [ "$result" = "$expected" ]; then
        echo "Live FPM with Xdebug passed: $result"
        exit 0
    fi
    sleep 1
done
echo "Unexpected FPM response with Xdebug: $result" >&2
exit 1
CONTAINER
