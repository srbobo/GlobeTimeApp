# Globe Time developer tasks. Everything here uses only Xcode, Swift and Python's standard library.

PROJECT   := GlobeTime.xcodeproj
SCHEME    := GlobeTime
DEST      ?= platform=iOS Simulator,name=iPhone 17 Pro
IPAD_DEST ?= platform=iOS Simulator,name=iPad Pro 11-inch (M5)
DERIVED   := build/DerivedData
XCB       := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED)

.PHONY: help build test ui-test test-all test-ipad lint data validate-facts voice-models icon screenshots screenshots-duo store-art site clean

help:
	@echo "make build          build the app for the iPhone simulator"
	@echo "make test           run unit tests"
	@echo "make ui-test        run end-to-end UI tests"
	@echo "make test-all       run unit + UI tests"
	@echo "make test-ipad      run unit + UI tests on an iPad simulator"
	@echo "make lint           run the zero-dependency Swift linter (fails on findings)"
	@echo "make data           rebuild map resources from Natural Earth"
	@echo "make validate-facts validate every fact file and report catalog coverage"
	@echo "make voice-models   download and compile the Chatterbox voice models (~720 MB)"
	@echo "make icon           repaint the app icon"
	@echo "make screenshots    capture App Store screenshots into AppStoreKit/screenshots"
	@echo "make screenshots-duo SCREEN=outer|inner  capture iPhone Duo screenshots (close or open the Duo first)"
	@echo "make store-art      paint the App Store header and search results art into AppStoreKit/creative-assets"
	@echo "make site           publish site/ (privacy, support) to GitHub Pages via the gh-pages branch"

build:
	$(XCB) -destination '$(DEST)' build | grep -E "error:|warning:|BUILD" || true

test:
	$(XCB) -destination '$(DEST)' -only-testing:GlobeTimeTests test 2>&1 | grep -E "error:|failed|passed|Executed|TEST" || true

ui-test:
	$(XCB) -destination '$(DEST)' -only-testing:GlobeTimeUITests test 2>&1 | grep -E "error:|failed|passed|Executed|TEST" || true

test-all:
	$(XCB) -destination '$(DEST)' test 2>&1 | grep -E "error:|failed|passed|Executed|TEST" || true

test-ipad:
	$(XCB) -destination '$(IPAD_DEST)' test 2>&1 | grep -E "error:|failed|passed|Executed|TEST" || true

lint:
	Scripts/lint.sh

data:
	python3 Scripts/build_geo_data.py

validate-facts:
	python3 Scripts/validate_facts.py

voice-models:
	python3 Scripts/fetch_voice_models.py

icon:
	swift Scripts/make_app_icon.swift GlobeTime/Assets.xcassets/AppIcon.appiconset/AppIcon.png

# iPhone Duo screenshots. The fold can't be set from the command line: close the Duo simulator for
# SCREEN=outer (1398 x 2034) and open it for SCREEN=inner (2853 x 2007, landscape). XCUIScreen.main is always the
# outer screen, so inner shots ask the test for the largest screen, then fix the simulator's one-pixel-short size.
DUO_DEVICE ?= iPhone Duo
screenshots-duo:
	@[ "$(SCREEN)" = outer ] || [ "$(SCREEN)" = inner ] || { echo "set SCREEN=outer or SCREEN=inner"; exit 1; }
	@udid=$$(xcrun simctl list devices available | grep -F "    $(DUO_DEVICE) (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'); \
	[ -n "$$udid" ] || { echo "no simulator named $(DUO_DEVICE)"; exit 1; }; \
	xcrun simctl boot $$udid 2>/dev/null; xcrun simctl bootstatus $$udid -b >/dev/null; \
	xcrun simctl status_bar $$udid override --time 9:41 --batteryState charged --batteryLevel 100 \
		--cellularMode active --cellularBars 4 --wifiBars 3 --dataNetwork wifi; \
	TEST_RUNNER_GT_SCREENSHOT_DIR="$(SHOT_DIR)/iphone-duo-$(SCREEN)" TEST_RUNNER_GT_SCREENSHOT_PREFIX="iphone-duo-$(SCREEN)" \
	TEST_RUNNER_GT_SCREENSHOT_SCREEN=$(if $(filter inner,$(SCREEN)),largest,main) \
	$(XCB) -destination "id=$$udid" -only-testing:GlobeTimeUITests/AppStoreScreenshots test 2>&1 \
		| grep -E "error:|failed|passed|Executed|TEST"; \
	xcrun simctl status_bar $$udid clear
	@if [ "$(SCREEN)" = inner ]; then for f in "$(SHOT_DIR)"/iphone-duo-inner/*.png; do sips -z 2007 2853 "$$f" >/dev/null; done; fi
	swift Scripts/flatten_png.swift "$(SHOT_DIR)"/iphone-duo-$(SCREEN)/*.png

# App Store creative assets (product page header, search results); add GUIDES=1 to also outline Apple's safe areas.
store-art:
	unset SDKROOT; xcrun --sdk macosx swift Scripts/make_store_art.swift $(CURDIR)/AppStoreKit/creative-assets $(if $(GUIDES),--guides)

# App Store screenshots: 6.9" and 6.3" iPhones and the 13" iPad, with a clean 9:41 status bar.
SHOT_DIR      ?= $(CURDIR)/AppStoreKit/screenshots
SHOT_DEVICES  ?= iphone-6.9=iPhone 17 Pro Max|iphone-6.3=iPhone 17|ipad-13=iPad Pro 13-inch (M5)

screenshots:
	@echo "$(SHOT_DEVICES)" | tr '|' '\n' | while IFS='=' read -r prefix device; do \
		udid=$$(xcrun simctl list devices available | grep -F "    $$device (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/'); \
		[ -n "$$udid" ] || { echo "no simulator named $$device"; exit 1; }; \
		xcrun simctl boot $$udid 2>/dev/null; xcrun simctl bootstatus $$udid -b >/dev/null; \
		xcrun simctl status_bar $$udid override --time 9:41 --batteryState charged --batteryLevel 100 \
			--cellularMode active --cellularBars 4 --wifiBars 3 --dataNetwork wifi; \
		echo "== $$prefix ($$device)"; \
		TEST_RUNNER_GT_SCREENSHOT_DIR="$(SHOT_DIR)/$$prefix" TEST_RUNNER_GT_SCREENSHOT_PREFIX="$$prefix" \
		$(XCB) -destination "id=$$udid" -only-testing:GlobeTimeUITests/AppStoreScreenshots test 2>&1 \
			| grep -E "error:|failed|passed|Executed|TEST" ; \
		xcrun simctl status_bar $$udid clear; \
	done
	find "$(SHOT_DIR)" -name '*.png' -exec swift Scripts/flatten_png.swift {} +

# The website lives in site/; GitHub Pages serves the gh-pages branch, which holds only that folder.
# gh-pages is generated from site/'s history, so it is always safe to overwrite.
site:
	git push --force origin $$(git subtree split --prefix=site):refs/heads/gh-pages

clean:
	rm -rf build
