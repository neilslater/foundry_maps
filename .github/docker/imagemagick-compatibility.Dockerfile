ARG RUBY_VERSION=4.0
FROM ruby:${RUBY_VERSION}

ARG IMAGEMAGICK_VERSION

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
      build-essential \
      ca-certificates \
      curl \
      libjpeg62-turbo-dev \
      libpng-dev \
      libwebp-dev \
      pkg-config \
      zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL \
      "https://github.com/ImageMagick/ImageMagick/archive/refs/tags/${IMAGEMAGICK_VERSION}.tar.gz" \
      -o /tmp/imagemagick.tar.gz \
    && mkdir /tmp/imagemagick \
    && tar -xzf /tmp/imagemagick.tar.gz --strip-components=1 -C /tmp/imagemagick \
    && cd /tmp/imagemagick \
    && ./configure \
      --prefix=/usr/local \
      --with-quantum-depth=16 \
      --enable-hdri \
      --disable-static \
      --without-perl \
      --without-x \
    && make -j2 \
    && make install \
    && ldconfig \
    && rm -rf /tmp/imagemagick /tmp/imagemagick.tar.gz

ENV PKG_CONFIG_PATH=/usr/local/lib/pkgconfig

WORKDIR /workspace

COPY Gemfile Gemfile.lock foundry_map.gemspec ./
COPY lib/foundry_map/version.rb lib/foundry_map/version.rb
RUN bundle install --jobs 4 --retry 3

ARG NATIVE_QUALITY=false
RUN if [ "$NATIVE_QUALITY" = true ]; then \
      apt-get update && apt-get install -y --no-install-recommends gcovr \
      && rm -rf /var/lib/apt/lists/*; \
    fi

COPY . .

CMD ["bundle", "exec", "rake", "spec"]
