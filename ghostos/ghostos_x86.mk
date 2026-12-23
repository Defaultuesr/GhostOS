# GhostOS for 32-bit x86 (i686)
$(call inherit-product, build/target/product/aosp_x86.mk)
$(call inherit-product, vendor/ghostos/ghostos_common.mk)

PRODUCT_NAME := ghostos_x86
PRODUCT_DEVICE := generic_x86
PRODUCT_BRAND := GhostOS
PRODUCT_MODEL := GhostOS for x86
