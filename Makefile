# Globe Time developer tasks. Everything here uses only Xcode, Swift and Python's standard library.

PROJECT   := GlobeTime.xcodeproj
SCHEME    := GlobeTime
DEST      ?= platform=iOS Simulator,name=iPhone 17 Pro
IPAD_DEST ?= platform=iOS Simulator,name=iPad Pro 11-inch (M5)
DERIVED   := build/DerivedData
XCB       := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED)

.PHONY: help build test ui-test test-all test-ipad lint data validate-facts voice-models icon clean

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

clean:
	rm -rf build
