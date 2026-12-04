THEOS ?= $(HOME)/theos
export THEOS

# 只支持 iOS 26/27 的真系统玻璃（UIGlassEffect 只在 iOS 26+ 存在），
# 但本工程用 theos 自带的 iPhoneOS16.5.sdk 编译——源码里对
# UIGlassEffect / UIGlassContainerEffect / UIHingeInteraction
# 全部是 NSClassFromString 运行时查找，编译期零引用，所以 SDK 16.5
# 能编过，在 iOS 17 上也不会因缺符号启动就崩（查不到就回滚）。
# 拿到 iOS 26 SDK 后可把 TARGET 升到 iphone:clang:26.0:15.0 再编，
# 代码不用改（运行时查找的路照样走）。
TARGET := iphone:clang:16.5:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = WeChatLiquidGlass

WeChatLiquidGlass_FILES = WeChatLiquidGlass.m
WeChatLiquidGlass_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
WeChatLiquidGlass_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore

include $(THEOS)/makefiles/tweak.mk
