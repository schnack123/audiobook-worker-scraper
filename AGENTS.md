# Agent notes

One of the audiobook pipeline worker services. Keep changes surgical: this
repo owns ONLY its stage handler; everything shared (DB models, queues, S3
layout, job runtime, staleness logic) lives in `audiobook-core`
(../audiobook-core locally) and must be changed there.

- Platform overview, service catalog, and deploy workflow: `audiobook-platform`
  repo (locally at /Users/mats/Cursor/Audiobook creator).
- Consumes the `scraper` Redis queue (job types `web_scrape`,
  `check_chapters`). Scrapes fanmtl.com and webnovel.com with a real Chrome
  (nodriver + Xvfb) to pass Cloudflare; parsers are ported from WebToEpub.
  (wtr-lab.com support was removed - its free "web" translation throttles
  to ~5 chapters per session, making bulk scraping impractical.)
- Parsers (parsers/) are pure HTML-in/data-out and unit-tested against saved
  fixtures in tests/fixtures - update the fixtures if a site changes layout.
- Chapters are URL-addressed: rows match by `chapters.source_url`, numbers
  are TOC positions and stay stable across updates. Locked (paid) webnovel
  chapters are skipped entirely.
- Chapter rows from another source (no `source_url`, or a different host
  after a source switch) are adopted by TOC position on first sync, so old
  novels can be linked/relinked to a source URL and updated without
  duplicating chapters.
- Handlers receive `(job, execution)` and return a list of failed chapter
  numbers. Respect `execution.interrupted` between chapters and report
  progress via `execution.report_progress`.
- Never rename S3 folders/keys or DB tables - they are v1-compatible contracts.
- Deploy: the Dockerfile builds from this repo alone, so Sevalla can build it
  straight from GitHub. It fetches audiobook-core at the tag in `CORE_REF`
  (Dockerfile) and needs the `CORE_GITHUB_TOKEN` build-time variable. See
  docs/deploying.md in `audiobook-platform`. ./deploy.sh (Docker Hub image ->
  Sevalla) still works from a local sibling checkout.
- CI (`.github/workflows/ci.yml`) runs on pull requests and pushes to `main`: a
  ruff error check, then a Docker build of this image, an import of the service
  inside it and the tests in `tests/` if the repo has any. The build needs the
  `CORE_GITHUB_TOKEN` Actions secret. CI does not block the Sevalla deploy, so
  wait for it on the pull request before merging. Run the tests locally with `python -m pytest tests` (plain `pytest` cannot import the top-level modules).
