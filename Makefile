THEOS ?= $(HOME)/theos
TARGET := iphone:clang:16.5:15.0
# rootless 打包方案（/var/jb 前缀）
export THEOS_PACKAGE_SCHEME := rootless
export THEOS_PACKAGE_INSTALL_PREFIX := /var/jb
# 对齐本体：fat arm64 + arm64e 双切片（arm64e 设备缺切片会被链接器/注入器跳过）
ARCHS := arm64 arm64e

TWEAK_NAME := PetDFYMenuPlus

PetDFYMenuPlus_FILES := Tweak.xm
PetDFYMenuPlus_CFLAGS := -fobjc-arc -Wno-unused-variable -Wno-deprecated-declarations
PetDFYMenuPlus_LDFLAGS := -install_name /var/jb/Library/MobileSubstrate/DynamicLibraries/PetDFYMenuPlus.dylib
PetDFYMenuPlus_LIBS := -lsubstrate -lobjc

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
