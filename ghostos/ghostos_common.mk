# Common GhostOS product configuration
# Included by all four architecture products.

PRODUCT_BRAND := GhostOS
PRODUCT_MANUFACTURER := GhostOS Project

# GhostOS branding & system extras
PRODUCT_PACKAGES += \
    init.ghostos.rc

PRODUCT_COPY_FILES += \
    vendor/ghostos/branding/bootanimation.zip:system/media/bootanimation.zip

# GhostOS resources / overlays
DEVICE_PACKAGE_OVERLAYS += vendor/ghostos/overlay

# SELinux policy additions
BOARD_SEPOLICY_DIRS += vendor/ghostos/sepolicy

# System properties identifying GhostOS
PRODUCT_PROPERTY_OVERRIDES += \
    ro.product.brand=GhostOS \
    ro.product.manufacturer=GhostOS \
    ro.ghostos.version=1.0.0 \
    ro.ghostos.codename=Phantom \
    ro.ghostos.aosp_base=android-17.0.0_r2

# Keep AOSP's open-source defaults: no proprietary blobs required
PRODUCT_USE_DYNAMIC_PARTITIONS := true
