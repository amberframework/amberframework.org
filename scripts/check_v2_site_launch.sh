#!/usr/bin/env bash
set -euo pipefail

test -s app/assets/brand/amber-crystal.svg
test -s app/assets/characters/amber-hero-desk-transparent-higgsfield.webp
test -s app/assets/characters/amber-frontier-higgsfield.webp
test -s app/assets/characters/amber-id-original-studio.webp
test -s app/assets/characters/amber-chibi-hero-mark-v2.webp
test -s app/assets/css/amber-brand.css
test -s app/assets/js/amber-site.js
test -s public/assets/manifest.json
test -s docs/v2/guides/web-template/index.md
test -s docs/v2/guides/pet-tracker/index.md
test -s docs/v2/guides/ai-assistants/index.md
test -s blog/2026/08/13/amber-v2-router-on-a-four-dollar-droplet.md
test -s blog/2026/08/13/amber-v2-executable-schema-contracts.md
test -s public/benchmarks/amber-v2-router-digitalocean-2026-08-13-summary.json
test -s public/benchmarks/amber-v2-router-digitalocean-2026-08-13-raw.jsonl
test -s public/benchmarks/amber-v2-router-digitalocean-2026-08-13-machine.txt
test -s public/benchmarks/amber-v2-schema-contract-round27-summary.json
test -s src/views/home/showcase.ecr
test -s src/views/home/sponsors.ecr

grep -F 'version: 2.0.0-beta.5' shard.yml
grep -F '2.0.0-beta.5' docs/v2/getting-started/installation.md
grep -F 'brew install amberframework/amber_cli/amber_cli' src/views/home/index.ecr
# The replay types its commands in document order, so the Homebrew 7 tap and
# trust lines must come first, in this order, before the install line.
# This reads the template the way app/assets/js/amber-site.js does: it takes
# only elements marked data-terminal-line, in document order, and each must
# be typed and have a data-terminal-output span for the text to appear.
replay_commands="$(grep -F 'data-terminal-line' src/views/home/index.ecr \
  | grep -F 'data-terminal-mode="typed"' | grep -F 'data-terminal-output' \
  | sed -n 's/.*data-terminal-text="\([^"]*\)".*/\1/p' | head -n 4)"
first_replay_lines="$(grep -F 'data-terminal-line' src/views/home/index.ecr | head -n 4 \
  | sed -n 's/.*data-terminal-text="\([^"]*\)".*/\1/p')"
if [ "$replay_commands" != "$first_replay_lines" ]; then
  echo "The first four replay lines must each be typed and carry data-terminal-output" >&2
  exit 1
fi
expected_commands="brew tap crimson-knight/agent-crystal
brew tap amberframework/amber_cli
brew trust --formula crimson-knight/agent-crystal/agent-crystal amberframework/amber_cli/minecart amberframework/amber_cli/amber_cli
brew install amberframework/amber_cli/amber_cli"
if [ "$replay_commands" != "$expected_commands" ]; then
  echo "The home page replay must type the two taps, the trust line and the install line first, in that order. It types:" >&2
  echo "$replay_commands" >&2
  exit 1
fi
grep -F 'Installed amber and amber-lsp' src/views/home/index.ecr
grep -F 'amber new my_app' src/views/home/index.ecr
grep -F 'the web app starts with Grant, SQLite, ECR' src/views/home/index.ecr
grep -F 'Request-aware work stealing is available since beta.3 and remains disabled by default.' src/controllers/home_controller.cr
grep -F 'Test V2 beta' src/views/layouts/_nav.ecr
grep -F "menuButton.setAttribute('aria-label', open ? 'Close navigation' : 'Open navigation');" app/assets/js/amber-site.js
grep -F 'data-version-select' src/views/docs/_version_selector.ecr
grep -F 'inherits_from: v1.4.1' docs/versions.yml
grep -F 'V2 keeps framework concepts that still apply' docs/v2/guides/index.md
grep -F 'Run `amber routes` from the project root' docs/v2/guides/routing/routes.md
grep -F 'The V1 guide' docs/v2/guides/controllers/sessions.md
grep -F 'HTTP::Server::Response' docs/v2/guides/controllers/request-and-response-objects.md
grep -F 'guides/controllers/params.md: guides/schema-api' docs/v2/_replacements.yml
grep -F 'Web, ECR, and SQLite are the defaults' docs/v2/guides/web-template/index.md
grep -F 'respond_with' docs/v2/guides/views/index.md
grep -F 'javascript_importmap_tag(' docs/v2/guides/assets/import-maps.md
grep -F '21,795 requests/second' docs/v2/guides/performance.md
grep -F '19,488 req/s' docs/v2/guides/performance.md
grep -F 'All **7,974,608** measured requests returned HTTP 200.' docs/v2/guides/performance.md
grep -F 'no earlier than a later minor release such as 2.5' docs/v2/guides/schema-api/index.md
grep -F 'The old `params.validation` API is deprecated, not removed.' docs/v2/migration-guide/index.md
grep -F 'Amber V2 Schemas Are Contracts the Framework Actually Enforces' blog/posts.yml
grep -F 'overall_geometric_mean_speedup": 1.8857282238240094' public/benchmarks/amber-v2-router-digitalocean-2026-08-13-summary.json
grep -F 'Amber V2 was faster in all 84 individual pairs.' blog/2026/08/13/amber-v2-router-on-a-four-dollar-droplet.md
grep -F 'We have retired that number as' blog/2026/02/13/amber-2-alpha-the-road-to-a-unified-framework.md
grep -F '"median": 21795.0' public/benchmarks/amber-v2-round22-summary.json
grep -F 'OFFLINE DELIVERY IMPLEMENTED; REMOTE CHANNEL PROPOSED' design/v2-preview/TEMPLATE_DELIVERY_STRATEGY.md
grep -F '.code-window' app/assets/css/amber-brand.css
grep -F '.table-scroll' app/assets/css/amber-brand.css
grep -F 'padding: 1.15rem 1.25rem;' app/assets/css/amber-brand.css
grep -F 'data-open-docs-ai="gemini"' src/views/docs/show.ecr
grep -F 'get "/docs/v2/knowledge.md"' config/routes.cr
grep -F 'documentation_markdown' src/controllers/docs_controller.cr
grep -F 'documentation_json' src/controllers/docs_controller.cr
grep -F 'View JSON' src/views/docs/show.ecr
grep -F 'get "/showcase"' config/routes.cr
grep -F 'get "/sponsors"' config/routes.cr
grep -F 'white-space: nowrap;' app/assets/css/amber-brand.css
grep -F 'get "/blog/feed.xml"' config/routes.cr
grep -F 'post "/mcp"' config/routes.cr
grep -F 'href="/performance"' src/views/home/index.ecr
grep -F 'amber-v2-site-websocket-2026-08-11.json' src/views/home/performance.ecr
grep -F 'amber-v2-schema-contract-round27-summary.json' src/views/home/performance.ecr
grep -F '"median_requests_per_second": 19487.98071148698' public/benchmarks/amber-v2-schema-contract-round27-summary.json

for sprite in productivity performance happiness humility respect trust; do
  test -s "app/assets/characters/way-sprites/${sprite}-a.webp"
  test -s "app/assets/characters/way-sprites/${sprite}-b.webp"
done

if rg -n 'Carried forward' src/views docs/v2; then
  echo "Unchanged documentation should be represented by the absence of a change badge" >&2
  exit 1
fi

if find src/views -type f -name '*.slang' | grep -q .; then
  echo "Amber V2 site must use ECR views only" >&2
  exit 1
fi

if rg -n '/dist/main\.bundle|application\.slang|render\("[^\"]+\.slang"\)|amberframework/amber:1\.3\.2' \
  Dockerfile config src README.md; then
  echo "Amber V2 site still references a legacy Slang, Webpack, or Amber 1 runtime" >&2
  exit 1
fi

if rg -n 'owner proofing|Owner approval|PROPOSED — NOT APPROVED|generic centered welcome|Amber advertisement' \
  src/views docs/v2; then
  echo "Amber V2 public copy still contains internal proofing or placeholder language" >&2
  exit 1
fi

if rg -n 'RESULT_TABLE|TBD|TODO' blog/2026/08/13/amber-v2-router-on-a-four-dollar-droplet.md \
  docs/v2/guides/performance.md; then
  echo "Published performance content still contains a placeholder" >&2
  exit 1
fi

if rg -n 'without choosing an ORM|remains disabled on beta\.2 until its corrected counter is tagged' \
  src/views src/controllers docs/v2; then
  echo "Amber V2 public copy still contradicts the beta.3 persistence or job contract" >&2
  exit 1
fi

if rg -n '/opt/homebrew/bin/amber' src/views docs/v2; then
  echo "Cross-platform public copy must not claim a macOS-only install path" >&2
  exit 1
fi

if rg -n 'code\s*\{[^}]*padding:.*!important|pre code\s*\{[^}]*padding:\s*0' app/assets/css/amber-brand.css; then
  echo "Code-block padding has multiple competing owners" >&2
  exit 1
fi

if rg -n '^```ruby$' docs; then
  echo "Documentation code fences must identify Crystal examples as Crystal" >&2
  exit 1
fi

if rg -n 'validates_to|Schema[A-Za-z0-9_:]*\.validate\(request\)|generate_from_schemas|OpenAPI\.configure|application/msgpack|x-protobuf|text/csv|schema:[[:space:]]*.*Schema|response_schema:' \
  docs/v2/guides/schema-api \
  | rg -v 'not part of Amber V2|Do not add fictional|no extra route keyword'; then
  echo "Schema guides still contain an unsupported or fictional Amber V2 API" >&2
  exit 1
fi

./scripts/check_v2_preview.sh

echo "Amber V2 site preview checks passed"
