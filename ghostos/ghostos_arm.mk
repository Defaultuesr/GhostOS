# GhostOS for 32-bit ARM (armv7-a-neon)
$(call inherit-product, build/target/product/aosp_arm.mk)
$(call inherit-product, vendor/ghostos/ghostos_common.mk)

PRODUCT_NAME := ghostos_arm
PRODUCT_DEVICE := generic
PRODUCT_BRAND := GhostOS
PRODUCT_MODEL := GhostOS for ARMv7
