# The name in System Settings, and an id no other screensaver has.
NAME = My Screensaver
ID   = com.example.my-screensaver

# "-" signs for this Mac only. See docs/going-further.md to share a built copy.
SIGN ?= -

.PHONY: help build preview frames soak thumbnail check install uninstall clean
help:
	@echo "make preview     watch it in a window"
	@echo "make frames      draw stills to build/frames and time them"
	@echo "                 (T=\"1 10 30\" picks the seconds, SEED=2 another arrangement)"
	@echo "make check       load the built screensaver as macOS would"
	@echo "make soak        an hour of frames: does it slow down or leak?"
	@echo "make thumbnail   redraw the System Settings thumbnail (T=10)"
	@echo "make install     build it and put it in System Settings"
	@echo "make uninstall   take it out again"

SAVER     = build/$(NAME).saver
INSTALLED = $(HOME)/Library/Screen Savers/$(NAME).saver
SOURCES   = $(wildcard Saver/*.swift)
# Two screensavers can be loaded into one process, and their classes must not
# share names there, so the Swift module is named after the id.
MODULE    = $(subst -,_,$(subst .,_,$(ID)))
SWIFTC    = xcrun swiftc -O -swift-version 6 -target $(shell uname -m)-apple-macos14.0

build:
	@rm -rf "$(SAVER)"
	@mkdir -p "$(SAVER)/Contents/MacOS" "$(SAVER)/Contents/Resources"
	@cp -R Resources/ "$(SAVER)/Contents/Resources/"
	@cp Saver/Info.plist "$(SAVER)/Contents/Info.plist"
	@plutil -insert CFBundleName -string "$(NAME)" "$(SAVER)/Contents/Info.plist"
	@plutil -insert CFBundleIdentifier -string "$(ID)" "$(SAVER)/Contents/Info.plist"
	@plutil -insert NSPrincipalClass -string "$(MODULE).SaverView" "$(SAVER)/Contents/Info.plist"
	@$(SWIFTC) -module-name $(MODULE) -emit-library -Xlinker -bundle $(SOURCES) -o "$(SAVER)/Contents/MacOS/Saver"
	@codesign --force --sign "$(SIGN)" "$(SAVER)" 2>build/codesign.log || { cat build/codesign.log; exit 1; }
	@echo "ok    built $(SAVER)"

# The tools look for the resources beside themselves. They are compiled every
# time: make compares times by the second, and could miss a quick edit.
.PHONY: fresh
fresh:
	@rm -rf build/tools
	@mkdir -p build/tools
	@cp -R Resources/ build/tools/

build/tools/%: tools/%.swift fresh
	@$(SWIFTC) -parse-as-library -module-name Tool $(SOURCES) $< -o "$@"

preview: build/tools/preview
	@build/tools/preview

frames: build/tools/render
	@rm -rf build/frames
	@SEED=$(SEED) build/tools/render frames build/frames $(T)

soak: build/tools/render
	@SEED=$(SEED) build/tools/render soak build/frames

thumbnail: build/tools/render
	@SEED=$(SEED) build/tools/render thumbnail Resources $(T)

check: build
	@mkdir -p build/frames
	@swift tools/host.swift "$(SAVER)" build/frames/installed.png

install: build
	@mkdir -p "$(HOME)/Library/Screen Savers"
	@rm -rf "$(INSTALLED)"
	@cp -R "$(SAVER)" "$(INSTALLED)"
	@# the host keeps the old copy loaded until it is restarted
	@killall legacyScreenSaver 2>/dev/null || true
	@echo "Installed. Pick '$(NAME)' in System Settings > Screen Saver."

uninstall:
	@rm -rf "$(INSTALLED)"
	@killall legacyScreenSaver 2>/dev/null || true

clean:
	@rm -rf build
