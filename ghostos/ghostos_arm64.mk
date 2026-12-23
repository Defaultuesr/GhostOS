# GhostOS for 64-bit ARM (arm64-v8a)
$(call inherit-product, build/target/product/aosp_arm64.mk)
$(call inherit-product, vendor/ghostos/ghostos_common.mk)

PRODUCT_NAME := ghostos_arm64
PRODUCT_DEVICE := generic_arm64
PRODUCT_BRAND := GhostOS
PRODUCT_MODEL := GhostOS for ARM64
