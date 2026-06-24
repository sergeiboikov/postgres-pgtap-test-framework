FROM ruby:3.4-alpine

RUN addgroup -S appuser && adduser -S -G appuser appuser

RUN apk update \
    && apk add --no-cache \
       postgresql-client \
       build-base \
       postgresql-dev \
       ca-certificates \
       perl \
       perl-dev \
       perl-app-cpanminus \
       perl-app-cpanminus-https \
       bash \
    && apk upgrade --no-cache

RUN cpanm --notest TAP::Parser::SourceHandler::pgTAP

RUN rm -f /usr/local/lib/ruby/gems/3.4.0/specifications/default/rexml-*.gemspec \
    && rm -f /usr/local/lib/ruby/gems/3.4.0/specifications/rexml-*.gemspec \
    && rm -f /usr/local/lib/ruby/gems/3.4.0/specifications/default/net-imap-*.gemspec \
    && rm -f /usr/local/lib/ruby/gems/3.4.0/specifications/net-imap-*.gemspec \
    && rm -f /usr/local/lib/ruby/gems/3.4.0/specifications/default/erb-*.gemspec \
    && rm -f /usr/local/lib/ruby/gems/3.4.0/specifications/erb-*.gemspec \
    && gem install rexml -v '>= 3.4.2' \
    && gem install net-imap -v '>= 0.5.14' \
    && gem install erb -v '>= 4.0.4.1' \
    && chown -R appuser:appuser /usr/local/bundle

RUN gem install piggly-nsd \
    && chown -R appuser:appuser /usr/local/bundle

RUN apk upgrade --no-cache

USER appuser
WORKDIR /

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD ruby --version || exit 1
