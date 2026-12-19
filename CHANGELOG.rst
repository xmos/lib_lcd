LCD library change log
======================

UNRELEASED
----------

  * ADDED: Packed RGB444 rectangle writes for ST7789 SPI panels

4.0.0
-----

  * ADDED: SPI LCD driver (lcd_spi.h) for ILI9341 and ST7789 controllers, over
    lib_spi: rectangle fill and write, four rotations, panels smaller than
    the controller's memory
  * ADDED: Example app_lcd_spi_demo for XK-EVK-XU316 with an ILI9341 or ST7789
  * ADDED: XCommon CMake build support (lib_build_info.cmake)
  * CHANGED: User guide moved to doc/rst/lib_lcd.rst and extended for the SPI
    driver
  * CHANGED: Requires XTC Tools 15.3.1; the parallel driver's API is unchanged

  * Changes to dependencies:

    - lib_spi: Added dependency 4.0.0

3.0.1
-----

  * Update to source code license and copyright

3.0.0
-----

  * Consolidated version, major rework from previous LCD components
