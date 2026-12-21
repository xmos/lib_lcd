LCD library change log
======================

UNRELEASED
----------

  * ADDED: XCommon CMake build support (lib_build_info.cmake)
  * ADDED: SPI LCD driver (lcd_spi.h) for ILI9341 and ST7789 controllers, over
    lib_spi: rectangle fill and write, four rotations, panels smaller than
    the controller's memory
  * ADDED: Packed RGB444 rectangle writes for ST7789 SPI panels
  * ADDED: Example app_lcd_spi_demo for XK-EVK-XU316 with an ILI9341 or ST7789
  * ADDED: Raw XPT2046 touch readings over lib_spi and a shared SPI example
    for XK-EVK-XU316
  * ADDED: Optional lcd_conf.h in XCommon CMake and legacy Make builds
  * CHANGED: User guide moved to doc/rst/lib_lcd.rst and extended for the SPI
    driver

  * Changes to dependencies:

    - lib_spi: Added dependency 4.0.0

3.0.1
-----

  * Update to source code license and copyright

3.0.0
-----

  * Consolidated version, major rework from previous LCD components
