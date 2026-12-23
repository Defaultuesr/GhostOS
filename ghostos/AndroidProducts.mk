# GhostOS product definitions
# Base: AOSP android-17.0.0_r2 (Android 17)

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/ghostos_arm.mk \
    $(LOCAL_DIR)/ghostos_arm64.mk \
    $(LOCAL_DIR)/ghostos_x86.mk \
    $(LOCAL_DIR)/ghostos_x86_64.mk

COMMON_LUNCH_CHOICES := \
    ghostos_arm-trunk_staging-eng \
    ghostos_arm64-trunk_staging-eng \
    ghostos_x86-trunk_staging-eng \
    ghostos_x86_64-trunk_staging-eng
