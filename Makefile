TARGET := iphone:clang:latest:15.4
ARCHS := arm64 arm64e
INSTALL_TARGET_PROCESSES := Game

include $(THEOS)/makefiles/common.mk

TWEAK_NAME := TTYQExtend
TTYQExtend_FILES := Tweak.xm
TTYQExtend_CFLAGS := -fobjc-arc -O2
TTYQExtend_LIBRARIES := substrate
include $(THEOS)/makefiles/tweak.mk
