:orphan:

####################
lib_lcd: LCD drivers
####################

:vendor: XMOS
:version: 4.0.0
:scope: General Use
:description: Drivers for SPI LCD controllers (ILI9341, ST7789) and parallel RGB LCD panels
:category: General Purpose
:keywords: LCD, display, SPI, ILI9341, ST7789, RGB565
:devices: xcore.ai, xcore-200

*******
Summary
*******

``lib_lcd`` drives LCD panels from an XCORE device. The SPI driver writes to panels with their
own controller and frame memory, such as the ILI9341 and ST7789, over ``lib_spi``. The parallel
driver refreshes panels without a frame memory over a 16-bit RGB bus with a pixel clock and sync
signals. Both drivers only move pixels; drawing, fonts and frame buffers belong to the
application or a higher-level library.

********
Features
********

SPI driver:

* ILI9341 and ST7789 controllers, selected at run time
* Rectangle fill and rectangle write of RGB565 pixels
* Packed RGB444 rectangle writes on ST7789 panels
* Four rotations, including panels smaller than the controller's memory (240 x 240 ST7789)
* Shares the SPI bus with other devices through ``lib_spi``, for example a touch controller
* 37 full-screen 320 x 240 frames per second at a 50 MHz SPI clock

Parallel RGB driver:

* RGB565 panels up to 800 x 480 pixels, with a pixel clock of up to 62.5 MHz
* HSYNC/VSYNC and/or data enable (DE) interfaces, with configurable porch timings
* Frame timing adjustment, to synchronise to an external source

************
Known issues
************

* The SPI driver does not read from the panel (MISO is not used).
* The parallel driver's examples, ``AN00168_lcd_demo`` and ``lcd_demo``, are for the retired
  sliceKIT and keep their legacy Makefile builds. Its simulator tests in ``tests`` and
  ``manual_tests`` use the retired ``xmostest`` framework and are not run.

****************
Development repo
****************

* `lib_lcd <https://www.github.com/xmos/lib_lcd>`_

**************
Required tools
**************

* XMOS XTC Tools: 15.3.1

*********************************
Required libraries (dependencies)
*********************************

* `lib_spi <https://www.github.com/xmos/lib_spi>`_

*************************
Related application notes
*************************

* AN00168: Using the XMOS LCD library (parallel RGB driver; legacy sliceKIT hardware)

*******
Support
*******

This package is supported by XMOS Ltd. Issues can be raised against the software at
www.xmos.com/support
