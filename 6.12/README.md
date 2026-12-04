# chopin GKI 6.12 prebuilts

Status: **load lists only. No binaries yet.** Image.gz, the dtb, dtbo.img, the
`*.ko` files and kernel-uapi-headers.tar.gz are pending a 6.12 kernel build
(none has run; frye's no-build rule, 2026-12-02). Until they land here, a ROM
build that points at this directory cannot work.

The 4.19 prebuilts in the repo root (kernel, dtb.img, dtbo.img,
kernel-headers/, vendor-modules/) are untouched and stay until frye switches.

## Expected content (lyriq-kernels/6.6 layout)

| File | Goes to |
| --- | --- |
| Image.gz | boot.img (GKI kernel, gzip only: chopin LK) |
| *.dtb (SoC dtb, kernel_device_modules-6.12) | vendor_boot (BOARD_PREBUILT_DTBIMAGE_DIR) |
| dtbo.img (chopin board overlay) | dtbo |
| *.ko | per the lists below |
| kernel-uapi-headers.tar.gz | TARGET_PREBUILT_KERNEL_HEADERS |
| vendor_ramdisk.modules.load | vendor_boot ramdisk, loaded by first-stage init (boot-critical) |
| vendor_ramdisk.modules.load.recovery | vendor_boot ramdisk, recovery |
| vendor_dlkm.modules.load | vendor_dlkm, loaded by init.insmod.sh |
| system_dlkm.modules.load | system_dlkm (GKI modules), loaded by init.insmod.sh |

Module layout decided by frye 2026-12-03 07:43 (ACK/GKI, as lyriq). Nothing
goes to /vendor/lib/modules.

## How the lists were made

- Base: lyriq 6.6 lists with Moto board modules removed
  (`~/chopin/research-6.12/gki-draft/*.lyriq-filtered`), and Moto amp
  snd-soc-aw882xx removed.
- Lyriq board chips replaced or dropped: wl2864c-regulator -> wl2866d (same
  slot); fsa4480-i2c dropped (TODO comment, chopin uses et7480); lyriq's
  fusb304 and ptn36241g type-C muxes dropped (2026-12-03, item 4 below).
- Chopin modules already ported on kernel_device_modules-6.12 `gki-porting`
  (uncompiled), with .ko names from the BUILD.bazel targets that
  `kernel/kleaf/mgk_64.bzl` lists for mt6893:
  - vendor_ramdisk (+ recovery): wl2866d, mt6360-core-cfg (right after
    mt6360-core), leds-lm36273, panel-k10a-dsc-vdo. Recovery only:
    nt36672c_spi right after mediatek-drm (touch recovery UI, Hark decision
    2026-12-03). mt6360-core,
    mt6360-regulator, mt6360-adc, mt6360_pmu_chg, tcpc_mt6360 were already in
    the lyriq base at the right place (docs/2026-12-02-mt6360-kleaf-modules-6.12.md).
  - vendor_dlkm: leds-mt6360 (lyriq base), extdev_io_class + mt6360-dbg,
    nt36672c_spi, cs_dsp + snd-soc-wm-adsp + snd-soc-cs35l41-lib +
    snd-soc-cs35l41 + snd-soc-cs35l41-i2c.
- Not-yet-ported drivers are `# TODO(port):` comment lines only.

Comment lines (`#`) are allowed; BoardConfig.mk keeps only words ending in
`.ko`. So a comment must never contain a word ending in `.ko`.

## Open items (TODO / UNVERIFIED)

1. **Names not matched to 6.12.** Every name was checked against the 6.12
   trees (`~/chopin/research-6.12/gki-draft/audit_names.py`, results in
   `name-audit-6.12.json` / `.txt` there). "Found" only means the name exists
   somewhere in mgk_64.bzl / a BUILD.bazel / modules.bzl, not that mt6893
   packages it. Not found anywhere in 6.12 (lyriq 6.6 names, kept as they are
   until a build shows the real ones):
   - vendor_ramdisk: device-apc-mt6893, cmdq-platform-mt6893,
     ledtrig-backlight-drm. (pinctrl-mt6885 and mtk-scpsys-mt6893 are
     resolved: kdm 597f6a8d2090 packages them for mt6893, Hark decision
     2026-12-04; the old "6.12 mt6893 uses pinctrl-mt6893" note was based on
     a dangling label.)
   - vendor_dlkm: mali_kbase/mali_mgm/mali_prot_alloc _mt6893_r49 (Mali r49p1
     glue not in 6.12), fmradio_drv_connac2x, bt_drv_6893, gz_* (6 GenieZone
     modules), snd-soc-mt6885-afe,
     mt6885-mt6359p, mtk-vcodec-dec-v2, mtk-vcodec-enc-v2
   - system_dlkm: diag
   - fixed 2026-12-03: lyriq mtk_fpsgo is mtk_fpsgo_v8 on 6.12 (fpsgo_v8,
     linked against DRM v2 mediatek-drm per frye); its ko_deps cpuqos_v3 and
     mtk_perf_ioctl_magt were added before it (audit 2026-12-03). Its ko_dep
     irq_monitor is packaged only on eng/userdebug kernels (mgk_64.bzl
     eng/userdebug device lists): open item for frye.
   - build target exists in 6.12 but mgk_64.bzl does not package it for
     mt6893 (audit 2026-12-03): mmqos-mt6893, slbc_mt6893 (vendor_ramdisk),
     mdp_drv_mt6893 (vendor_dlkm; only a commented-out legacy line).
   - GKI-tree objects with no entry in kernel-6.12 modules.bzl, built only if
     the mt6893 config makes them modules (UNVERIFIED until a build):
     kfifo_buf, industrialio-triggered-buffer, drm_dma_helper,
     drm_display_helper, reboot-mode, syscon-reboot-mode, cfg80211,
     mac80211, snd-soc-mt6359, v4l2-flash-led-class.
   - only in a commented-out mgk_64.bzl line: mtk_cm_mgr_mt6893
   - resolved 2026-12-04 (Hark decision, kdm 597f6a8d2090): the clk-mt6893
     DDK entries (clk-mt6893, -pg, 27 subsys, clk-chk/dbg/fmeter, pd-chk)
     and mtk-scpsys-mt6893 are packaged again in the mt6893 block of
     mgk_64.bzl; mtk-scpsys-bringup was dropped from both vendor_ramdisk
     lists (MTK does not build it for mt6893 and no mt6893 DT node matches
     it). See docs/2026-12-03-clk-mt6893-audit-6.12.md.
2. **cs35l41:** CONFIG_SND_SOC_CS35L41_I2C is not set in any 6.12 config and
   no kleaf list packages it; the stock DT node still uses downstream
   properties. Machine-driver link and DSP firmware load UNVERIFIED.
3. **et7480** audio switch: module name and list UNVERIFIED.
4. **fusb304 / ptn36241g (decided 2026-12-03, Hark):** removed from every
   list. Stock enables neither (no node in the stock DTB or dtbo, no config
   symbol in stock 4.14 or 4.19 chopin_defconfig) and the chopin 6.12 DT has
   no node, so they would load without binding anything.
5. **Recovery touch (decided 2026-12-03, Hark):** nt36672c_spi is in the
   recovery list (after its ko_deps mtk_disp_notify, mtk_panel_ext,
   mediatek-drm) and stays in vendor_dlkm for normal boot. The IC has no
   flash: the driver downloads novatek_nt36672c_k10a_fw01.bin or _fw02.bin
   (DT novatek,fw-name per panel) on every probe and resume, so both files
   are copied to vendor_ramdisk /lib/firmware (device/xiaomi/chopin
   device.mk). mp01/mp02 (self-test only) and the debug FW names are not.
   Recovery touch still needs the xiaomi_touch dependency once ported (TODO).
6. **Not ported (TODO(port)):** bq2597x x2, bq27z561, xmusb350
   (vendor_ramdisk); xiaomi_touch, fpc1022_tee, gf_spi, aw8697, st21nfc, st54,
   sensors (vendor_dlkm). Camera sensors ov64b40 / ov16a1q go inside
   imgsensor_isp6s, not as their own module.
7. vendor_boot 64 MiB and super-group fit: measure after the first build.
