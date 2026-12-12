export THEOS_DEVICE_IP ?= $(shell if [ -f .env ]; then sed -n 's/^BUILD_HOST=//p' .env | head -n1; fi)
export THEOS_DEVICE_PORT ?= 22
export DEBUG ?= 0

ARCHS ?= armv7 arm64
TARGET ?= iphone:clang:10.3:10.0

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = KidsIOS
KidsIOS_FILES = App/main.m App/AppDelegate.m App/HomeViewController.m App/CameraViewController.m App/GalleryViewController.m App/MediaItemViewController.m App/MediaStore.m App/FrameView.m App/KidsIconView.m App/KidsStatusView.m App/CalculatorViewController.m
KidsIOS_FRAMEWORKS = UIKit AVFoundation CoreGraphics QuartzCore ImageIO CoreMedia Photos
KidsIOS_LIBRARIES = c++abi
KidsIOS_LDFLAGS += -Wl,-undefined,dynamic_lookup
KidsIOS_RESOURCE_DIRS = Resources design/assets
KidsIOS_CFLAGS = -fobjc-arc -Wall -Werror=unguarded-availability -Wno-deprecated-declarations
KidsIOS_CODESIGN_FLAGS = -S$(CURDIR)/entitlements.plist
KidsIOS_INSTALL_PATH = /Applications

include $(THEOS_MAKE_PATH)/application.mk

.PHONY: ipa clean-ipa

ipa: package
	@bash scripts/build_ipa.sh

clean-ipa:
	rm -rf packages dist .theos
