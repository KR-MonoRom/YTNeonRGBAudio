TARGET := iphone:clang:latest:14.0

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = YTNeonRGBPrefs
YTNeonRGBPrefs_FILES = YTRGBRootListController.m
YTNeonRGBPrefs_FRAMEWORKS = UIKit
YTNeonRGBPrefs_PRIVATE_FRAMEWORKS = Preferences
YTNeonRGBPrefs_INSTALL_PATH = /Library/PreferenceBundles
YTNeonRGBPrefs_CFLAGS = -fobjc-arc

include $(THEOS)/makefiles/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp Resources/Info.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/YTNeonRGBPrefs.plist$(ECHO_END)
