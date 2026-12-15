FROM nginx:1.31.11-alpine3.24@sha256:25a0ee122bb000ec1286aa01f6dd34c8e01fb1a2c730e723398c513093cdc2c8

LABEL org.opencontainers.image.title="Docker Laravel by Prowect"
LABEL org.opencontainers.image.description="Docker image for Laravel applications"
LABEL org.opencontainers.image.authors="office@prowect.com"
LABEL org.opencontainers.image.source="https://github.com/Prowect/Docker-Laravel"

ENV ALPINE_VERSION=v3.24
ENV PHP_VERSION=php85
ENV PHP_FPM_VERSION=php-fpm85
ENV PHP_INI_DIR=/etc/php85

# renovate: datasource=npm depName=npm
ARG NPM_VERSION=11.21.3
# Keep tar on npm's supported API until npm migrates to tar 8.
# renovate: datasource=npm depName=tar
ARG NPM_TAR_VERSION=7.5.24

RUN set -eux; \
    apk upgrade --no-cache; \
    apk add --no-cache 'busybox>=1.37.0-r32' \
        'libssl3>=3.5.10-r0' 'libcrypto3>=3.5.10-r0' \
        'libxml2>=2.13.9-r5' 'sqlite-libs>=3.54.1-r0' \
        'brotli-libs>=1.2.1-r0' 'curl>=8.23.0-r0' \
        'libcurl>=8.23.0-r0' exiftool imagemagick nghttp2 runit vim \
        'nodejs>=24.24.0-r0' 'nodejs<25' 'npm<12'; \
    npm install --global --ignore-scripts --no-audit --no-fund \
        npm@${NPM_VERSION} tar@${NPM_TAR_VERSION}; \
    npm_root=$(npm root -g); \
    rm -rf "$npm_root/npm/node_modules/tar"; \
    mv "$npm_root/tar" "$npm_root/npm/node_modules/tar"; \
    # Remove Alpine's older npm copy and retain its public tool paths.
    apk del --no-cache npm; \
    ln -s /usr/local/bin/npm /usr/bin/npm; \
    ln -s /usr/local/bin/npx /usr/bin/npx; \
    ln -s "$npm_root/npm/node_modules/node-gyp/bin/node-gyp.js" /usr/bin/node-gyp; \
    mkdir -p /usr/lib/node_modules; \
    ln -s "$npm_root/npm" /usr/lib/node_modules/npm; \
    npm cache clean --force; \
    apk add --no-cache \
        ${PHP_VERSION}-ctype \
        ${PHP_VERSION}-curl \
        ${PHP_VERSION}-dom \
        ${PHP_VERSION}-exif \
        ${PHP_VERSION}-fileinfo \
        ${PHP_VERSION}-fpm \
        ${PHP_VERSION}-gd \
        ${PHP_VERSION}-iconv \
        ${PHP_VERSION}-intl \
        ${PHP_VERSION}-mbstring \
        ${PHP_VERSION}-openssl \
        ${PHP_VERSION}-pcntl \
        ${PHP_VERSION}-pdo \
        ${PHP_VERSION}-pdo_mysql \
        ${PHP_VERSION}-pdo_pgsql \
        ${PHP_VERSION}-pdo_sqlite \
        ${PHP_VERSION}-pecl-igbinary \
        ${PHP_VERSION}-pecl-imagick \
        ${PHP_VERSION}-pecl-msgpack \
        ${PHP_VERSION}-pecl-redis \
        ${PHP_VERSION}-pecl-xdebug \
        ${PHP_VERSION}-phar \
        ${PHP_VERSION}-posix \
        ${PHP_VERSION}-session \
        ${PHP_VERSION}-simplexml \
        ${PHP_VERSION}-sockets \
        ${PHP_VERSION}-sodium \
        ${PHP_VERSION}-tokenizer \
        ${PHP_VERSION}-xml \
        ${PHP_VERSION}-xmlreader \
        ${PHP_VERSION}-xmlwriter \
        ${PHP_VERSION}-zip \
        "${PHP_VERSION}>=8.5.13-r0"; \
    ln -sf /usr/bin/${PHP_VERSION} /usr/bin/php; \
    ln -sf /usr/sbin/${PHP_FPM_VERSION} /usr/sbin/php-fpm; \
    ln -sf /var/log/${PHP_VERSION}/error.log /dev/stderr; \
    php -r 'if (PHP_VERSION_ID < 80513 || PHP_VERSION_ID >= 80600) { exit(1); }'; \
    php-fpm -v

# install a verified Composer release
ADD --checksum=sha256:564e8ef1c09f08d3e3244b652e61379ee5153a8ea014debce0490ac9f81ec8de \
    https://getcomposer.org/download/2.11.4/composer.phar /usr/local/bin/composer
RUN chmod +x /usr/local/bin/composer

# add custom config (feel free to override these files yourself)
COPY config/nginx/health.conf /etc/nginx/conf.d/00-health.conf
COPY config/nginx/security.conf /etc/nginx/conf.d/00-security.conf
COPY config/nginx/nginx.conf /etc/nginx/conf.d/default.conf
COPY config/vim/vimrc /etc/vim/vimrc
COPY config/php/xdebug/xdebug.ini ${PHP_INI_DIR}/templates/xdebug.ini

RUN sed -i \
    -e "s|user = nobody|user = nginx|" \
    -e "s|;php_admin_value\[error_log\]\\s=.*|php_admin_value[error_log] = /var/log/${PHP_VERSION}/error.log|" \
    -e "s|;php_admin_flag\[log_errors\]\\s=.*|php_admin_flag[log_errors] = on|" \
    -e "s/;clear_env = no/clear_env = no/g" \
    "${PHP_INI_DIR}/php-fpm.d/www.conf" \
    && sed -i \
    -e "s|;daemonize\\s*=.*|daemonize = no|" \
    -e "s|listen\\s*=.*|listen = 9000|" \
    -e "s|;error_log = log/${PHP_VERSION}/error.log|error_log = log/nginx/error.log|" \
    "${PHP_INI_DIR}/php-fpm.conf" \
    && sed -i \
    -e "s|upload_max_filesize\\s*=.*|upload_max_filesize = 128M|" \
    -e "s|max_file_uploads\\s*=.*|max_file_uploads = 50|" \
    -e "s|post_max_size\\s*=.*|post_max_size = 128M|" \
    -e "s|expose_php\\s*=.*|expose_php = Off|" \
    -e "s|;cgi.fix_pathinfo\\s*=.*|cgi.fix_pathinfo = 0|" \
    "${PHP_INI_DIR}/php.ini" \
    && php-fpm -t -y "${PHP_INI_DIR}/php-fpm.conf" -c "${PHP_INI_DIR}"

# add runsvdir services
COPY service/crontab.service /etc/service/crontab/run
COPY service/nginx.service /etc/service/nginx/run
COPY service/php-fpm.service /etc/service/php-fpm/run
COPY service/queue-worker.service /etc/service/queue-worker/run
COPY service/vite.service /etc/service/vite/run
COPY service/inertia-ssr.service /etc/service/inertia-ssr/run
RUN chmod +x /etc/service/*/run

# add entrypoint (startup script)
COPY entrypoint.sh /main-entrypoint.sh
RUN chmod +x /main-entrypoint.sh

# inject laravel cronjobs
RUN echo "* * * * * /usr/bin/php /data/www/artisan schedule:run" >> /etc/crontabs/nginx

WORKDIR /data/www

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
    CMD curl --fail --silent --show-error http://127.0.0.1:8081/healthz > /dev/null || exit 1

ENTRYPOINT [ "/main-entrypoint.sh" ]
