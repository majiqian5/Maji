THEOS ?= $(HOME/theos)
TARGET := iphone:clang:16.5:15.0

# rootless 打包（/var/jb 前缀）
export THEOS_PACKAGE_SCHEME := rootless
export THEOS_PACKAGE_INSTALL_PREFIX := /var/jb

# arm64 + arm64e 双切片（arm64e 设备缺切片会被注入器/链接器跳过）
ARCHS := arm64 arm64e

LIBRARY_NAME := libpetdfyrootless

libpetdfyrootless_FILES := shim.mm
libpetdfyrootless_CFLAGS := -fobjc-arc -Wno-deprecated-declarations
libpetdfyrootless_LDFLAGS := -install_name /var/jb/usr/lib/libpetdfyrootless.dylib
libpetdfyrootless_INSTALL_PATH := /usr/lib

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/library.mk
