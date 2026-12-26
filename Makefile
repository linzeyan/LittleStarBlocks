# LittleStarBlocks ("小星星積木") — iPad building blocks for children aged 4 to 7.
#
#   make run      build, install and launch on the simulator
#   make device   install on the connected iPad
#   make check    everything a release needs green

SHELL       := /bin/bash
PROJECT     := LittleStarBlocks.xcodeproj
SCHEME      := LittleStarBlocks
OUT         := build
BUNDLE_ID   := com.zeyanlin.littlestarblocks
SIMULATOR   ?= Blocks iPad mini
SIM_OS      ?= 27.0
-include docs/local.mk
DESTINATION := platform=iOS Simulator,name=$(SIMULATOR),OS=$(SIM_OS)
SOURCES     := LittleStarBlocks LittleStarBlocksTests LittleStarBlocksUITests
ICON        := LittleStarBlocks/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png
ARCHIVE     := $(OUT)/$(SCHEME).xcarchive
XCODEBUILD  := xcodebuild -quiet -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(OUT)

.DEFAULT_GOAL := help
.PHONY: help setup generate icon build run device sounds test test-ui lint fmt check release archive ipa open clean

help: ## Show this help
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z0-9_-]+:.*?## / {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

setup: ## Install tools and the pre-push hook
	brew install xcodegen ideviceinstaller imagemagick librsvg uv ffmpeg
	git config core.hooksPath .githooks

generate: ## Regenerate the Xcode project from project.yml
	xcodegen generate --quiet

icon: ## Redraw the app icon and the site's copy from site/img/icon.svg
	rsvg-convert -w 1024 site/img/icon.svg | magick - -alpha off '$(ICON)'
	rsvg-convert -w 256 site/img/icon.svg | magick - -alpha off site/img/icon.png

sounds: ## Rebuild the sounds from their public-domain sources
	uv run --quiet tools/build_sounds.py

build: generate ## Build for the simulator
	$(XCODEBUILD) -destination 'generic/platform=iOS Simulator' build

run: build ## Install and launch on the simulator
	xcrun simctl boot '$(SIMULATOR)' 2>/dev/null || true
	open -a Simulator
	xcrun simctl install '$(SIMULATOR)' $(OUT)/Build/Products/Debug-iphonesimulator/$(SCHEME).app
	xcrun simctl launch '$(SIMULATOR)' $(BUNDLE_ID)

device: generate ## Build Release and install on the connected iPad (PROBE=1 adds measurements)
	$(XCODEBUILD) -configuration Release -destination 'generic/platform=iOS' -allowProvisioningUpdates \
		$(if $(PROBE),SWIFT_ACTIVE_COMPILATION_CONDITIONS=PROBE) build
	ideviceinstaller $(if $(IPAD_UDID),-u $(IPAD_UDID)) install $(OUT)/Build/Products/Release-iphoneos/$(SCHEME).app

test: generate ## Unit tests
	$(XCODEBUILD) -destination '$(DESTINATION)' -only-testing:LittleStarBlocksTests test

test-ui: generate ## Play through both modes; screenshots go to build/ui-shots
	rm -rf $(OUT)/ui.xcresult $(OUT)/ui-shots
	$(XCODEBUILD) -destination '$(DESTINATION)' -only-testing:LittleStarBlocksUITests \
		-parallel-testing-enabled YES -parallel-testing-worker-count 2 -resultBundlePath $(OUT)/ui.xcresult test
	xcrun xcresulttool export attachments --path $(OUT)/ui.xcresult --output-path $(OUT)/ui-shots >/dev/null
	python3 -I tools/name_shots.py $(OUT)/ui-shots

# The last line lets .githooks/pre-push skip a tree that already passed.
lint: ## Format check (here and in pre-push, not in CI)
	xcrun swift-format lint --strict --recursive $(SOURCES)
	@git diff --quiet HEAD && git rev-parse 'HEAD^{tree}' >"$$(git rev-parse --git-path lint-ok)" || true

fmt: ## Format in place
	xcrun swift-format format --in-place --recursive $(SOURCES)

check: lint test test-ui ## Everything a release needs green

release: check archive ipa ## Check, archive and export an uploadable .ipa

archive: generate ## Archive a signed Release build
	$(XCODEBUILD) -configuration Release -destination 'generic/platform=iOS' -archivePath $(ARCHIVE) \
		-allowProvisioningUpdates archive

ipa: ## Export the .ipa from the archive
	PATH="/usr/bin:/bin:/usr/sbin:/sbin:$$PATH" xcodebuild -quiet -exportArchive -archivePath $(ARCHIVE) \
		-exportOptionsPlist exportOptions.plist -exportPath $(OUT)/export -allowProvisioningUpdates
	@echo "$(OUT)/export/$(SCHEME).ipa"

open: generate ## Open in Xcode
	open $(PROJECT)

clean: ## Remove build output
	rm -rf $(OUT)
