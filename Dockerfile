# Builds from this repo alone (Sevalla Git builds): the shared core is fetched
# from its git tag. audiobook-core is private, so pass a GitHub token that can
# read it as the CORE_GITHUB_TOKEN build arg (Sevalla: a build-time env var).
#
# Local builds can use a checkout instead, no token needed:
#   docker buildx build --platform linux/amd64 --build-context core=../audiobook-core -t <image> .

# audiobook-core version this service is built against. Bump it here.
ARG CORE_REF=v0.5.2

# Downloads the core source. The token stays in this stage and never reaches
# the final image.
FROM --platform=linux/amd64 python:3.12-slim AS core-fetch
ARG CORE_REF
ARG CORE_GITHUB_TOKEN
RUN test -n "$CORE_GITHUB_TOKEN" \
      || { echo "CORE_GITHUB_TOKEN build arg is not set (GitHub token with read access to schnack123/audiobook-core)" >&2; exit 1; } \
    && mkdir /download \
    && python -c "import os, tarfile, urllib.request as u; \
req = u.Request('https://api.github.com/repos/schnack123/audiobook-core/tarball/' + os.environ['CORE_REF'], \
headers={'Authorization': 'Bearer ' + os.environ['CORE_GITHUB_TOKEN']}); \
tarfile.open(fileobj=u.urlopen(req), mode='r|gz').extractall('/download')" \
    && mv /download/* /core

# The core source at /. `--build-context core=<path>` replaces this stage.
FROM scratch AS core
COPY --from=core-fetch /core /

FROM --platform=linux/amd64 python:3.12-slim

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    CHROME_BIN=/usr/bin/chromium \
    DISPLAY=:99 \
    SCRAPER_NO_SANDBOX=1

# Chromium (headed, under Xvfb - headless Chrome is much easier to detect)
RUN apt-get update && apt-get install -y --no-install-recommends \
    chromium \
    xvfb \
    fonts-liberation \
    fonts-noto-color-emoji \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=core / /tmp/audiobook-core
RUN pip install /tmp/audiobook-core && rm -rf /tmp/audiobook-core

COPY requirements.txt .
RUN pip install -r requirements.txt

COPY . .

RUN useradd -m scraper && chown -R scraper /app \
    && mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
USER scraper

CMD ["./entrypoint.sh"]
