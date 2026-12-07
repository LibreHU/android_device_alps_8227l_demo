# TWRP for the Jancar JCAC10003 (Autochips AC8227L, MT8127 family), stock name 8227L_demo
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, vendor/omni/config/common.mk)
$(call inherit-product, device/alps/8227l_demo/device.mk)

PRODUCT_DEVICE := 8227l_demo
PRODUCT_NAME := omni_8227l_demo
PRODUCT_BRAND := alps
PRODUCT_MODEL := 8227L_demo
PRODUCT_MANUFACTURER := alps
PRODUCT_RELEASE_NAME := 8227L_demo
