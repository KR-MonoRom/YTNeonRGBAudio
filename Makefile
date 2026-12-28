TARGET := iphone:clang:latest:14.0
INSTALL_TARGET_PROCESSES = YouTube

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = YTNeonRGBAudio
YTNeonRGBAudio_FILES = Tweak.x
YTNeonRGBAudio_CFLAGS = -fobjc-arc
YTNeonRGBAudio_FRAMEWORKS = UIKit QuartzCore AVFoundation MediaToolbox CoreMedia Accelerate

SUBPROJECTS += Preferences

include $(THEOS)/makefiles/tweak.mk
include $(THEOS)/makefiles/aggregate.mk

before-stage::
	mkdir -p $(THEOS_STAGING_DIR)/Library/Application\ Support/YTNeonRGBAudio
	cp icon.png $(THEOS_STAGING_DIR)/Library/Application\ Support/YTNeonRGBAudio/icon.png
	mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceBundles/YTNeonRGBPrefs.bundle
	cp icon.png $(THEOS_STAGING_DIR)/Library/PreferenceBundles/YTNeonRGBPrefs.bundle/icon.png
