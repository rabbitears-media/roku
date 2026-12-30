# Node comes from the PATH; with nvm, select an LTS first.
.DEFAULT_GOAL := help
.PHONY: help deps icons generate open-source build/manifest build run screenshots screenshots-tv release deploy spec test test-unit style lint format clean

BRS := source/*.brs components/*.brs components/*/*.brs tests/*.brs

help: ## Print this target list
	@grep -hE '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "  %-16s %s\n", $$1, $$2}'

deps: ## Install npm packages from the lockfile
	npm ci

icons: ## Draw the Lucide icons scripts/lucide-icons.json lists into build/images
	node scripts/lucide.mjs build/images

generate: icons ## Draw the icons, splash screens and focus images into build/images
	node scripts/images.mjs build/images

open-source: ## Write the third-party list Credits shows, from third-party.json, to build/open-source.json
	node scripts/open-source.mjs build

build/manifest:
	@[ "$$(git rev-parse --is-shallow-repository)" = false ] || \
		{ echo "error: a shallow clone cannot count commits; fetch the full history" >&2; exit 1; }
	mkdir -p build
	{ grep -v '^build_version=' manifest; echo "build_version=$$(git rev-list --count HEAD)"; } > build/manifest

# bsc only validates: its own package rewrites the XML and adds its
# runtime, so the zip holds the sources as written.
build: generate open-source build/manifest ## Validate with bsc and zip the app into build/rabbit-ears.zip
	npx bsc --project bsconfig.json --create-package=false --copy-to-staging=false
	rm -f build/rabbit-ears.zip
	zip -qr build/rabbit-ears.zip source components changelog-roku.json -x '*.DS_Store'
	cd build && zip -qr rabbit-ears.zip manifest images open-source.json

run: ## Sideload the package to ROKU_HOST with ROKU_PASSWORD
	@[ -n "$$ROKU_HOST" ] && [ -n "$$ROKU_PASSWORD" ] || \
		{ echo "usage: ROKU_HOST=<device address> ROKU_PASSWORD=<developer password> make run" >&2; exit 64; }
	$(MAKE) --no-print-directory build
	curl -sS --fail --digest -u "rokudev:$$ROKU_PASSWORD" -F mysubmit=Install \
		-F "archive=@build/rabbit-ears.zip" "http://$$ROKU_HOST/plugin_install" >/dev/null

screenshots: screenshots-tv ## Refresh the store screenshots on every device available

screenshots-tv: ## Refresh screenshots/tv on the Roku at .env.roku.local's IP, signed in to SCREENSHOTS_SERVER
	scripts/screenshots.sh

# A server release older than the possessive cases keeps the copy there is.
spec: ## Replace openapi.yaml and tests/possessive.json with server release VERSION's, and queueApiVersion() with it (make spec VERSION=0.20.0)
	@[ -n "$(VERSION)" ] || { echo "usage: make spec VERSION=<server version>" >&2; exit 64; }
	curl --fail --silent --show-error --location --output openapi.yaml.new \
		"https://raw.githubusercontent.com/rabbitears-media/server/v$(VERSION)/server/api/openapi.yaml" || \
		{ rm -f openapi.yaml.new; exit 1; }
	status="$$(curl --silent --show-error --location --output tests/possessive.json.new --write-out '%{http_code}' \
		"https://raw.githubusercontent.com/rabbitears-media/server/v$(VERSION)/fixtures/possessive.json")"; \
	case "$$status" in \
		200) ;; \
		404) rm tests/possessive.json.new; echo "kept tests/possessive.json: server v$(VERSION) has no fixtures/possessive.json" >&2 ;; \
		*) rm -f openapi.yaml.new tests/possessive.json.new; echo "error: fixtures/possessive.json answered $$status" >&2; exit 1 ;; \
	esac
	mv openapi.yaml.new openapi.yaml
	[ ! -f tests/possessive.json.new ] || mv tests/possessive.json.new tests/possessive.json
	v="$$(sed -nE '/^info:/,/^[a-z]/s/^  version: *"?([^"[:space:]]+)"?[[:space:]]*$$/\1/p' openapi.yaml)" && [ -n "$$v" ] && \
		sed -E "/^function queueApiVersion/,/^end function/s/return \"[^\"]*\"/return \"$$v\"/" components/lib/api.brs > components/lib/api.brs.new
	mv components/lib/api.brs.new components/lib/api.brs

deploy: ## Tag origin/main v<version> once CI is green there, and push the tag
	scripts/cut-release.sh --yes

release: ## CI only (release.yaml): sign the package on the Roku at ROKU_HOST and attach it to TAG's GitHub release; cut one with make deploy
	scripts/release.sh $(TAG)

test: style lint build test-unit ## Every gate CI enforces

test-unit: ## BrightScript unit tests under brs, the API client against the spec, versioning, the release script against a fake Roku
	node --test tests/*.test.mjs

style: ## bsfmt in checking mode
	npx bsfmt --check $(BRS)

format: ## bsfmt in place
	npx bsfmt --write $(BRS)

lint: ## bslint over the project, shellcheck over the scripts, Lucide icon names against their list
	npx bslint --project bsconfig.json
	node scripts/lucide-check.mjs --unused
	shellcheck scripts/*.sh

clean: ## Remove build products and node_modules
	rm -rf build node_modules
