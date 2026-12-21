FROM php:8.6-cli-alpine

ARG REDIS_VERSION=6.4.0RC3 \
    SWOOLE_VERSION=6.3.2

ENV ENABLE_SERVER=1 \
    ENABLE_WORKER=0 \
    # for development only
    ENABLE_AUTORELOAD=0 \
    TZ=Asia/Jakarta

RUN set -ex; \
    \
    apk update && \
    apk add --no-cache \
    icu-libs \
    inotify-tools \
    tzdata \
    libpq \
    libstdc++ \
    tini \
    su-exec

# Install dependencies
RUN --mount=type=bind,from=ghcr.io/php/pie:bin,source=/pie,target=/usr/local/bin/pie \
    curl -sfL https://getcomposer.org/installer | php -- --install-dir=/usr/bin --filename=composer && \
    chmod +x /usr/bin/composer                                                                     && \
    set -eux; \
    \
    composer self-update --clean-backups && \
    apk add --no-cache --virtual .build-deps \
        $PHPIZE_DEPS \
        icu-dev \
        libtool \
        linux-headers \
        pcre2-dev \
        postgresql-dev \
        zlib-dev \
        unzip \
    ; \
    \
    docker-php-ext-install -j$(nproc) intl pcntl pdo_pgsql sockets; \
    pie install --no-cache phpredis/phpredis:${REDIS_VERSION}; \
    docker-php-source extract && \
    mkdir /usr/src/php/ext/swoole && \
    curl -sfL https://github.com/swoole/swoole-src/archive/v${SWOOLE_VERSION}.tar.gz -o swoole.tar.gz && \
    tar xfz swoole.tar.gz --strip-components=1 -C /usr/src/php/ext/swoole && \
    docker-php-ext-install -j$(nproc) swoole && \
    rm -f swoole.tar.gz $HOME/.composer/*-old.phar && \
    docker-php-source delete && \
    apk del .build-deps

RUN addgroup -g 1000 -S ladang && \
    adduser -s /bin/sh -D -u 1000 -S ladang -G ladang && \
    mkdir /home/ladang/app && \
    chown ladang:ladang /home/ladang/app

COPY ./rootfilesystem/ /

WORKDIR /home/ladang/app

EXPOSE 8000

ENTRYPOINT ["/sbin/tini", "-g", "--", "/entrypoint.sh"]
CMD ["app"]
