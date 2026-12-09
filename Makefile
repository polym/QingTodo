# Build the app for a real iPhone and install it.
#   make build    generate the Xcode project and build for iOS devices
#   make install  build, then install on every device in DEVICE_IDS from .env
#   make install DEVICE_IDS=<udid>  install on just this device this time
# Copy .env.example to .env and set DEVICE_IDS to the phones' UDIDs.

-include .env

# Non-interactive SSH shells skip .zshrc, so Homebrew's bin is not on PATH. Look it up here.
XCODEGEN ?= $(shell PATH="/opt/homebrew/bin:/usr/local/bin:$$PATH" command -v xcodegen)

DERIVED := .build/device
APP := $(DERIVED)/Build/Products/Debug-iphoneos/QingTodo.app

.PHONY: build install

build:
	@test -n "$(XCODEGEN)" || { echo "xcodegen not found. Install it with: brew install xcodegen" >&2; exit 1; }
	$(XCODEGEN) generate --quiet
	xcodebuild build -scheme QingTodo -configuration Debug \
		-destination 'generic/platform=iOS' -derivedDataPath $(DERIVED) \
		-allowProvisioningUpdates -quiet

install: build
	@test -n "$(strip $(DEVICE_IDS))" || { echo "DEVICE_IDS is not set. Copy .env.example to .env and fill it in." >&2; exit 1; }
	@# Keep going when one device fails, so the others still get the build.
	@failed=""; \
	for id in $(DEVICE_IDS); do \
		echo "==> Installing on $$id"; \
		xcrun devicectl device install app --device "$$id" $(APP) || failed="$$failed $$id"; \
	done; \
	if [ -n "$$failed" ]; then echo "==> Install failed on:$$failed" >&2; exit 1; fi; \
	echo "==> Installed on all devices"
