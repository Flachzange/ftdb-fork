FROM ruby:3.3-alpine AS base
WORKDIR /srv/app
ENV RAILS_ENV=production BUNDLE_DEPLOYMENT=1 BUNDLE_PATH=/opt/bundle \
    BUNDLE_WITHOUT=development:test
RUN apk add --no-cache tzdata libpq vips imagemagick gcompat libstdc++ yaml \
 && gem install bundler -v 2.6.7 --no-document

FROM base AS build
RUN apk add --no-cache build-base linux-headers libpq-dev yaml-dev nodejs npm git \
 && npm install -g @yarnpkg/cli-dist@4.1.0
COPY Gemfile Gemfile.lock ./
RUN bundle install --jobs 2
COPY package.json yarn.lock .yarnrc.yml ./
RUN yarn install --immutable
COPY . .
# Direct HTTP in the LAN, without the upstream TLS proxy.
RUN printf '\nRails.application.config.assume_ssl = false\n' >> config/environments/production.rb \
 && mkdir -p app/assets/builds tmp log \
 && SECRET_KEY_BASE_DUMMY=1 bundle exec rails assets:precompile \
 && test -s app/assets/builds/application.js \
 && test -s app/assets/builds/application.css \
 && test -s app/assets/builds/parts_vue.js \
 && rm -rf node_modules tmp/cache tmp/local_secret.txt

FROM base AS runtime
RUN addgroup -g 10001 ftdb && adduser -D -u 10001 -G ftdb ftdb
COPY --from=build /opt/bundle /opt/bundle
COPY --from=build /srv/app /srv/app
RUN mkdir -p tmp/pids log storage \
 && chown -R ftdb:ftdb tmp log storage
USER ftdb
EXPOSE 3000
ENTRYPOINT ["sh", "docker/standalone.entrypoint.sh"]
CMD ["serve"]
