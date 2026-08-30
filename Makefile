APP_NAME    = ShareX
BUNDLE_ID   = com.sharex.mac
BUILD_DIR   = .build
APP_BUNDLE  = $(BUILD_DIR)/$(APP_NAME).app
RESOURCES   = Sources/ShareXMac/Resources

.PHONY: build release bundle clean install open run

build:
	swift build -c debug 2>&1

release:
	swift build -c release 2>&1
	$(MAKE) bundle

bundle:
	@echo "→ Creating $(APP_BUNDLE)"
	@rm -rf "$(APP_BUNDLE)"
	@mkdir -p "$(APP_BUNDLE)/Contents/MacOS"
	@mkdir -p "$(APP_BUNDLE)/Contents/Resources"

	# Binary
	@cp "$(BUILD_DIR)/release/ShareXMac" "$(APP_BUNDLE)/Contents/MacOS/ShareXMac"
	@chmod +x "$(APP_BUNDLE)/Contents/MacOS/ShareXMac"

	# Info.plist
	@cp "$(RESOURCES)/Info.plist" "$(APP_BUNDLE)/Contents/Info.plist"

	# App icon (.icns)
	@cp "$(RESOURCES)/AppIcon.icns" "$(APP_BUNDLE)/Contents/Resources/AppIcon.icns"

	# SPM resource bundle (MenuBarIcon.png, etc.) — required for Bundle.module to resolve
	@cp -R "$(BUILD_DIR)/release/ShareXMac_ShareXMac.bundle" "$(APP_BUNDLE)/Contents/Resources/" 2>/dev/null || true

	# Ad-hoc sign with entitlements
	@codesign --force --deep --sign - \
		--entitlements ShareXMac.entitlements \
		"$(APP_BUNDLE)"

	@echo "✓ $(APP_BUNDLE) ready"

open: release
	open "$(APP_BUNDLE)"

run: build
	.build/debug/ShareXMac

install: release
	@echo "→ Installing to /Applications/$(APP_NAME).app"
	@rm -rf "/Applications/$(APP_NAME).app"
	@cp -r "$(APP_BUNDLE)" "/Applications/$(APP_NAME).app"
	@echo "✓ Installed. Open from Launchpad or Spotlight."

clean:
	swift package clean
	@rm -rf "$(APP_BUNDLE)"
