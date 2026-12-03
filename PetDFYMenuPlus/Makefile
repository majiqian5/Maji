THEOS ?= $(HOME)/theos
TARGET := iphone:clang:16.5:15.0
# rootless 打包方案（/var/jb 前缀）
export THEOS_PACKAGE_SCHEME := rootless
export THEOS_PACKAGE_INSTALL_PREFIX := /var/jb
# 本机上游 LLVM 出不了 PAC00 的 arm64e 新 ABI；14PM/16.5 走 arm64 slice 即可
ARCHS := arm64

TWEAK_NAME := PetDFYMenuPlus

PetDFYMenuPlus_FILES := Tweak.xm
PetDFYMenuPlus_CFLAGS := -fobjc-arc -Wno-unused-variable -Wno-deprecated-declarations
PetDFYMenuPlus_LDFLAGS := -install_name /var/jb/Library/MobileSubstrate/DynamicLibraries/PetDFYMenuPlus.dylib
PetDFYMenuPlus_LIBS := -lsubstrate -lobjc

include $(THEOS)/makefiles/common.mk
include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 SpringBoard"
