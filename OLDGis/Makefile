TARGET := iphone:clang:latest:11.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = OLDGis

OLDGis_FILES = main.m OGAppDelegate.m OGRootViewController.m
OLDGis_FRAMEWORKS = UIKit Foundation MapKit CoreLocation
OLDGis_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/application.mk
