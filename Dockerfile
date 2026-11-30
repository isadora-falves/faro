# syntax = docker/dockerfile:1

# Make sure RUBY_VERSION matches the Ruby version in .ruby-version and Gemfile
ARG RUBY_VERSION=3.2.2
FROM registry.docker.com/library/ruby:$RUBY_VERSION-slim as base

# Rails app lives here
WORKDIR /rails

# Set production environment
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development"


# Throw-away build stage to reduce size of final image
FROM base as build

# Install packages needed to build gems, incluyendo las librerías que el
# binario de wkhtmltopdf necesita para poder ejecutarse (ver más abajo).
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      build-essential git libpq-dev libvips pkg-config \
      fontconfig libfreetype6 libjpeg62-turbo libpng16-16 libx11-6 libxcb1 \
      libxext6 libxrender1 xfonts-75dpi xfonts-base

# Install application gems
COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

# wkhtmltopdf-binary se autoextrae (descomprime su .gz) la primera vez que se
# ejecuta. Se dispara aquí, como root durante el build, para que el binario ya
# quede extraído con permisos 0755 dentro de la imagen — si se dejara para la
# primera petición en producción, fallaría con "Permission denied", porque la
# app corre como el usuario sin privilegios `rails` y no puede escribir dentro
# de /usr/local/bundle (propiedad de root).
RUN bundle exec wkhtmltopdf --version

# Copy application code
COPY . .

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile app/ lib/

# Precompiling assets for production without requiring secret RAILS_MASTER_KEY
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile


# Final stage for app image
FROM base

# Install packages needed for deployment, incluyendo las librerías que el
# binario de wkhtmltopdf (wicked_pdf) necesita para generar el PDF del riesgo.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      curl libvips postgresql-client \
      fontconfig libfreetype6 libjpeg62-turbo libpng16-16 libx11-6 libxcb1 \
      libxext6 libxrender1 xfonts-75dpi xfonts-base && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Copy built artifacts: gems, application
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build /rails /rails

# Run and own only the runtime files as a non-root user for security
RUN useradd rails --create-home --shell /bin/bash && \
    chown -R rails:rails db log storage tmp
USER rails:rails

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start the server by default, this can be overwritten at runtime
EXPOSE 3000
CMD ["./bin/rails", "server"]
