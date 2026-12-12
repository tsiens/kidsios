ARCHS = armv7
TARGET = iphone:clang:10.3:10.0
include $(THEOS)/makefiles/common.mk
TWEAK_NAME = KidsHome
KidsHome_FILES = KidsHome.xm
KidsHome_FRAMEWORKS = Foundation UIKit CoreFoundation
KidsHome_LIBRARIES = c++abi
KidsHome_LDFLAGS = -Wl,-undefined,dynamic_lookup
KidsHome_CFLAGS = -fobjc-arc
include $(THEOS_MAKE_PATH)/tweak.mk
