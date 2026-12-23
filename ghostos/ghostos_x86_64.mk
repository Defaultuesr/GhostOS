# GhostOS for 64-bit x86 (x86_64 / amd64)
$(call inherit-product, build/target/product/aosp_x86_64.mk)
$(call inherit-product, vendor/ghostos/ghostos_common.mk)

PRODUCT_NAME := ghostos_x86_64
PRODUCT_DEVICE := generic_x86_64
PRODUCT_BRAND := GhostOS
PRODUCT_MODEL := GhostOS for x86_64
