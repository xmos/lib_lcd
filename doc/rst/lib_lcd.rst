####################
lib_lcd: LCD drivers
####################

************
Introduction
************

``lib_lcd`` drives LCD panels from an XCORE device. It has two display drivers:

* An **SPI driver** for panels with their own controller and frame memory, such as the ILI9341
  and ST7789. The xcore only sends pixels when the image changes. The driver uses ``lib_spi``,
  so other devices, such as a touch controller, can share the SPI bus.
* A **parallel RGB driver** for panels without a frame memory, which must be refreshed
  continuously over a 16-bit parallel bus with a pixel clock and sync signals.

Both drivers only move pixels to the panel. Drawing, fonts and frame buffers belong to the
application or to a higher-level library.

**************
SPI LCD driver
**************

Supported controllers
=====================

.. list-table:: Supported SPI LCD controllers
   :header-rows: 1

   * - Controller
     - Panels
     - Configuration macro
   * - ILI9341
     - 240 x 320, for example 2.4" and 2.8" modules
     - ``LCD_SPI_CONFIG_ILI9341_240X320``
   * - ST7789 (ST7789V, ST7789VW)
     - 240 x 240 and 240 x 320 IPS panels, for example 1.3" modules
     - ``LCD_SPI_CONFIG_ST7789_240X240``

Other panel sizes, colour orders and positions in the controller's memory are set in
``lcd_spi_config_t``.

Hardware
========

.. list-table:: SPI LCD signals
   :header-rows: 1

   * - Signal
     - xcore resource
   * - SCK
     - 1-bit port, clocked by ``spi_master()``
   * - MOSI (SDI)
     - 1-bit port
   * - CS
     - A bit of the ``spi_master()`` chip select port
   * - D/C (data/command)
     - A bit of the control port, an output port owned by the application
   * - RESET
     - A bit of the control port, or not connected
   * - MISO (SDO)
     - Not used

``spi_master()`` drives all bits of its chip select port, so the D/C and reset lines must be on
a different port. The ``app_lcd_spi_demo`` example shows the wiring for the XK-EVK-XU316.

Usage
=====

Run ``spi_master()`` from ``lib_spi`` with a clock block, and pass one of its client interfaces
and the control port to the driver functions::

  #include "lcd_spi.h"

  on tile[1]: out buffered port:32 p_sclk = XS1_PORT_1M;
  on tile[1]: out buffered port:32 p_mosi = XS1_PORT_1O;
  on tile[1]: out port p_ss = XS1_PORT_4A;          // Bit 0: LCD chip select
  on tile[1]: out port p_lcd_ctrl = XS1_PORT_4B;    // Bit 0: D/C, bit 1: reset
  on tile[1]: clock spi_clk = XS1_CLKBLK_1;

  static const lcd_spi_config_t config =
      LCD_SPI_CONFIG_ILI9341_240X320(0, 50000, 0x1, 0x2);

  void display(client spi_master_if spi, out port p_ctrl)
  {
      lcd_spi_t lcd;
      lcd_spi_init(spi, p_ctrl, lcd, config, LCD_ROTATION_90);
      lcd_spi_fill_rect(spi, p_ctrl, lcd, 0, 0, 100, 50, LCD_RGB565(255, 0, 0));
  }

  int main(void)
  {
      interface spi_master_if i_spi[1];
      par {
          on tile[1]: spi_master(i_spi, 1, p_sclk, p_mosi, null, p_ss, 1, spi_clk);
          on tile[1]: display(i_spi[0], p_lcd_ctrl);
      }
      return 0;
  }

``lcd_spi_write_rect()`` writes a rectangle of pixels from memory: RGB565 values, row by row,
each most significant byte first.

On the ST7789, ``lcd_spi_write_rect_rgb444()`` writes two pixels in three bytes
(``R0:G0``, ``B0:R1``, ``G1:B1``). The rectangle must contain an even number of
pixels. RGB565 writes and fills still accept RGB565; the driver switches the
controller format between calls as needed.

Rotation
--------

``LCD_ROTATION_0`` is the panel's native orientation. ``lcd_spi_set_rotation()`` changes the
orientation of later drawing; ``lcd_spi_width()`` and ``lcd_spi_height()`` return the size in the
current rotation.

Performance
-----------

Estimate how much of the frame period the pixel transfer alone will take::

  payload time = width x height x bits per pixel / actual SPI clock in Hz

This is a lower bound. It excludes window commands, gaps between SPI transfers, and any
time the application spends preparing pixels.

.. list-table:: Full-screen writes at a 50 MHz SPI clock
   :header-rows: 1

   * - Panel and format
     - Calculated payload time
     - Measured write time
   * - 320 x 240 ILI9341, RGB565
     - 24.6 ms
     - 27 ms
   * - 240 x 240 ST7789, RGB565
     - 18.4 ms
     - 19.5 ms
   * - 240 x 240 ST7789, RGB444
     - 13.8 ms
     - 14.6 ms

The ILI9341 measurement is a fill on the XK-EVK-XU316. The ST7789 measurements are writes
from a frame buffer on the XK-EVK-XU316-AIV, with the caller and ``spi_master()`` on different
tiles. Time the full write in the application with a timer, as ``app_lcd_spi_demo`` does for
fills. Time successive updates separately to measure the application's frame rate.

At 60 updates per second, a 240 x 240 RGB565 display needs 55.3 Mbit/s of pixel data, more
than 50 MHz SPI can carry. On the ST7789, ``lcd_spi_write_rect_rgb444()`` cuts the payload by
25% at the cost of colour precision. That reduces the same update to 41.5 Mbit/s. Other options
are to write only the rectangles that changed or to update the panel less often. Each rectangle
adds 11 command and address bytes; include that overhead when deciding whether to merge
nearby rectangles. Switching pixel formats also sends a command, and ``lcd_spi_fill_rect()``
always uses RGB565.

SPI clock
^^^^^^^^^

Use the actual clock for the calculation. With ``lib_spi`` 4.0.0 and a 600 MHz system clock,
a 60 MHz request gives 50 MHz; the next faster setting is 75 MHz. Verify the clock at SCK and
check the controller's timing limits and the module's electrical limits before raising it.

Frame buffers
^^^^^^^^^^^^^

A write returns after sending the pixels. Keep its buffer unchanged until then. To overlap
drawing and writing, use two buffers and transfer ownership between the drawing and writing
tasks when each buffer is ready or has been sent. A 240 x 240 frame uses 115,200 bytes in
RGB565 or 86,400 bytes in RGB444. Budget both buffers against the tile that holds them.
Writes are not synchronised to the panel's refresh; the driver does not use the tearing effect
(TE) output.

Bringing up a panel
^^^^^^^^^^^^^^^^^^^

Start with a conservative SPI clock within the module's specification and show the colour
bars and orientation marker from ``app_lcd_spi_demo``. If the screen stays blank, check the
backlight, D/C and reset wiring. ``lcd_spi_init()`` pulses reset when ``reset_mask`` is set.
If reset is wired to a separate port, use a zero mask and perform the module's hardware reset
sequence before calling ``lcd_spi_init()``. Check ``bgr`` for swapped red and blue,
``invert`` for inverted colours, and ``x_offset`` and ``y_offset`` for a shifted image.
Repeat the pattern at the intended clock before measuring full-screen writes.

SPI driver API
--------------

.. doxygenenum:: lcd_spi_controller_t
.. doxygenenum:: lcd_rotation_t
.. doxygenstruct:: lcd_spi_config_t
.. doxygenfunction:: lcd_spi_init
.. doxygenfunction:: lcd_spi_set_rotation
.. doxygenfunction:: lcd_spi_fill_rect
.. doxygenfunction:: lcd_spi_write_rect
.. doxygenfunction:: lcd_spi_write_rect_rgb444
.. doxygenfunction:: lcd_spi_display_on
.. doxygenfunction:: lcd_spi_width
.. doxygenfunction:: lcd_spi_height

*******************
XPT2046 touch input
*******************

``lcd_touch_read_raw()`` reads the X, Y, Z1 and Z2 channels of an
`XPT2046 resistive touch controller <https://www.waveshare.com/w/upload/9/98/XPT2046-EN.pdf>`_.
It uses SPI mode 0 and returns raw 12-bit values.
The application can use Z1 and Z2 to estimate contact pressure. The application
also calibrates and maps X and Y to the current display rotation.

Pass a ``spi_master()`` client and the device index of the touch controller.
For a shared bus, use one SPI master with separate chip selects for the LCD and
touch controller. Connect touch ``T_DO`` to the master's MISO port and leave
the LCD's ``SDO`` disconnected. If the touch controller has its own SPI lines,
pass a client of a second ``spi_master()`` with its own ports and chip select.

``T_IRQ`` goes low on contact when the controller is idle. Read it between
SPI transactions. The library leaves the controller in pen-detect mode after
each read. The application can also read without a connection to ``T_IRQ``
and use the pressure channels to detect contact.

Optional configuration
======================

To change the default 1000 kHz touch SPI clock, define ``LCD_TOUCH_SPI_KHZ``
in an application ``lcd_conf.h`` file. The supported setting is 100 to 2000 kHz.
Add the file to an application include directory (``APP_INCLUDES`` in XCommon
CMake). Legacy Make detects it in the application source tree. Applications
that omit the file use the default.

Shared SPI example
==================

``examples/app_lcd_touch_demo`` uses the ILI9341 LCD wiring from
``app_lcd_spi_demo``. Make these additional connections on the XK-EVK-XU316:

.. list-table::
   :header-rows: 1

   * - Touch signal
     - Header pin
     - Tile 1 signal and port
   * - ``T_CLK``
     - J10 pin 2 (split from LCD SCK)
     - X1D36, 1M
   * - ``T_DIN``
     - J10 pin 15 (split from LCD SDI)
     - X1D38, 1O
   * - ``T_CS``
     - J10 pin 5
     - X1D03, 4A bit 1
   * - ``T_DO``
     - J16 pin 2
     - X1D39, 1P
   * - ``T_IRQ``
     - J11 pin 3
     - X1D14, 4C bit 0

Keep the splitter branches short. If the LCD shows incorrect colours or pixels,
try 25000 kHz for ``LCD_TOUCH_DEMO_LCD_KHZ`` in the example's ``lcd_conf.h``.
With the XMOS tools environment active, build and run from the repository root::

   cmake -G "Unix Makefiles" -S examples -B build
   xmake -C build app_lcd_touch_demo
   xrun --xscope examples/app_lcd_touch_demo/bin/app_lcd_touch_demo.xe

The display alternates between red and blue. The example reports IRQ changes
and prints position and pressure readings while the screen is pressed. Check
that the positions change as you drag across the screen and that the display
continues to draw correctly.

.. doxygenstruct:: lcd_touch_raw_t
.. doxygenfunction:: lcd_touch_read_raw

***********************
Parallel RGB LCD driver
***********************

Hardware characteristics
========================

The signals from the xCORE required to drive the LCD are:

.. _lcd_wire_table:

.. list-table:: LCD data and signal wires
     :class: vertical-borders horizontal-borders

     * - Pixel Clock
       - Clock line, all other signals with be clocked off of this.
     * - Data
       - The pixel data supplied to the LCD over a parallel bus.
     * - Data Enabled (DE)
       - Strobe to indicate that the data on the parallel bus is valid
     * - Horizontal Sync (h_sync)
       - A signal which sends a pulse to indicate the start of the 
         horizontal scan.
     * - Vertical Sync (v_sync)
       - A signal which sends a pulse to indicate the start of the 
         vertical scan.

Connecting to the xCORE LCD server
----------------------------------

The LCD wires must be connected to the xCORE device as shown in
:ref:`lcd_xcore_connect`. The control signals can be connected to any of the
one bit ports on the device provided they do not overlap with any other used
ports and are all on the same tile. The parallel data bus must not overlap 
with any of the control signals.

.. _lcd_xcore_connect:

.. figure:: images/lcd_connect.*
   :width: 40%

   LCD connection to the xCORE device


The data bus may be wired to the LCD in any electrically sound 
configuration. For example, a 24 bit colour LCD with 8 bits for 
each of red, green and blue, could be driven by a 16 bit bus. 
For the standard RGB565,format this can be achieved 
by the wiring configuration of:

  - ``data[ 4: 0]`` from the xCORE drives ``red[7:3]`` on the LCD
  - ``data[10: 5]`` from the xCORE drives ``green[7:2]`` on the LCD
  - ``data[15:11]`` from the xCORE drives ``blue[7:3]`` on the LCD
  - ``red[2:0]`` should be grounded on the LCD
  - ``green[1:0]`` should be grounded on the LCD
  - ``blue[2:0]`` should be grounded on the LCD

where ``data`` is a 16 bit port. This has the advantage that 
port buffering can be used, improving the maximum pixel clock frequency. 
Likewise, rgb888 would be achieved by:

  - ``data[ 7: 0]`` from the xCORE drives ``red[7:0]`` on the LCD
  - ``data[15: 8]`` from the xCORE drives ``green[7:0]`` on the LCD
  - ``data[23:16]`` from the xCORE drives ``blue[7:0]`` on the LCD

where ``data`` is a 32 bit port in this case.

The ``DE``, ``h_sync`` and ``v_sync`` signals are all optional, 
however, every LCD will require some of them. See the datasheet of the 
LCD to find out which signals are required.


Timing configuration
--------------------

The LCD's datasheet will give all the timing characteristics necessary 
to setup the LCD. Refer to :ref:`lcd_vertical_timing` and :ref:`lcd_horizontal_timing` 
for clarification of the LCD timing definitions.

.. _lcd_vertical_timing:

.. figure:: images/vertical_timing.*

   LCD vertical timing

.. _lcd_horizontal_timing:

.. figure:: images/horizontal_timing.*

   LCD horizontal timing

.. list-table:: LCD Timing 
     :class: vertical-borders horizontal-borders

     * - *Tvpw*
       - Vertical pulse width
     * - *Tvbp*
       - Vertical back porch
     * - *Tvd*
       - Vertical data period
     * - *Tvfp*
       - Vertical front porch
     * - *Tv*
       - Vertical total time
     * - *Thpw*
       - Horizontal pulse width
     * - *Thbp*
       - Horizontal back porch
     * - *Thd*
       - Horizontal data valid
     * - *Thfp*
       - Horizontal front porch
     * - *Th*
       - Horizontal total time


Output Mode
-----------

The correct output mode must be selected for the application and physical
setup. The data may be up to 32 bits per pixel and the data bus can be 
from one to 32 bits wide.

LCD operational overview
========================

When in operation the LCD presents a constant real-time requirement on the 
xCORE. An LCD works by sequentially refreshing its pixels, typically working 
from a corner, refreshing each horizontal line and progressing vertically 
until the whole screen has been refreshed. This constant refreshing produces 
the real-time requirement that the xCORE must satisfy. To make matters easier 
there are porch intervals between the refresh of each line. At the end of a 
line refresh, the LCD will pause for a moment before refreshing the next line. 
This gives the xCORE opportunity to prepare the line buffers to be output.

LCD API
=======

All LCD functions can be accessed via the ``lcd.h`` header::

  #include <lcd.h>

Add ``lib_lcd`` to the application's ``APP_DEPENDENT_MODULES`` (XCommon CMake) or
``USED_MODULES`` (legacy Makefile build).

LCD server and client are instantiated as parallel tasks that run in a
``par`` statement. The client (application on most cases) can connect via 
a streaming channel.

For example, the following code instantiates an LCD server
and connects and application to it::

  out buffered port:32   lcd_rgb                     = XS1_PORT_16B;
  out port               lcd_clk                     = XS1_PORT_1I;
  out port               lcd_data_enabled            = XS1_PORT_1L;
  out buffered port:32   lcd_h_sync                  = XS1_PORT_1J;
  out port               lcd_v_sync                  = XS1_PORT_1K;
  clock                  lcd_cb                      = XS1_CLKBLK_1;
   
  int main(void) {
    streaming chan c_lcd;
    par {
      lcd_server(
          c_lcd,
          lcd_rgb,
          lcd_clk,
          lcd_data_enabled,
          lcd_h_sync,
          lcd_v_sync,
          lcd_cb,
          480,
          272,
          5, 40, 1,
          8, 8, 1,
          data16_port16,
          3);
      my_application(c_lcd);
    }
    return 0;
  }

**Note**: The client and LCD server must be on the same tile as the 
line buffers are transfered by moving pointers from one task to another.

``lcd_init`` is used to start the LCD running, before which the pixel clock is 
not running and no other signals are outputting. This gives the application
time to prepare any necessary line buffers before beginning. As soon as the 
``lcd_init`` has been executed there is a constant real-time requirement
on the client to update the LCD server with more line buffers. 
The LCD server requests new line buffers by inserting a token into the 
channel to the client. The client must call ``lcd_req`` either by selecting on it
or by explicitly called normally to acknowledge this request. 

Between the client and the LCD server is a command buffer capable of holding of up to 
two line buffers from the client to the server. This means that the client can 
call ``lcd_update`` more than once per ``lcd_req`` to increase the time between 
subsequenct updates if need be. However, for every ``lcd_req`` there must be one 
``lcd_update`` on average.



Optimizing the decoupling between client and server
---------------------------------------------------

To maximize performance the client must make best use of the command 
buffer between the ``lcd_server`` and the client application. To do this the 
client must consider that at any given time there can be up to 4 line buffers 
in the LCD pipeline; these buffers are:

  - one being worked on by the client application
  - two in the command buffer between the client and ``lcd_server``
  - one being outputted to the LCD by the ``lcd_server``


This means that if the client application has to service another request it can 
have up to the time of outputting 3 lines to the LCD before sending the next 
``lcd_update`` to the ``lcd_server``. This is provided that the command buffers 
are full and the ``lcd_server`` has just started outputting a line.


Synchronization of LCD with an external source
----------------------------------------------

``lcd_server_sync`` can synchronize with an external source by 
stretching or shrinking its vertical back porch. The absolute value of the 
adjustment must be within half a horizontal time. To synchronize to 
an external clock the use of a PID control loop is recommended.

To make an adjustment, the client application must call 
``lcd_update_sync`` with the required update amount. Then on the next frame the 
update will take effect for only that frame. Subsequent frames will revert to 
the default timings.

A typical use case for this functionality is synchronizing the LCD to an 
external video stream. For example: streaming video from a image sensor might 
be produced at the rate of 15.000 frames per second. The LCD server should 
then be setup to run the LCD at 15.000 frames per second also by adjusting
first the clock divider, then the porch timings.

The frame rate can be calculated by solving the following formula:

Frames per second = Pixel clock rate / ((Thpw + Thfp + Thbp + Thd) * (Tvpw + Tvfp + Tvbp + Tvd))

The easiest way to do this is to substitute the knowns: Tvd(screen height), 
Thd(screen width) and frames per second (external source). Next choose a clock 
divider that will allow the porch timings to be within specification as 
given by the LCD's datasheet. Finally pick the porch timings to match the frame 
rate as exactly as possible to the external source.

Parallel driver API
-------------------

.. doxygenfunction:: lcd_server
.. doxygenfunction:: lcd_server_sync
.. doxygenfunction:: lcd_init
.. doxygenfunction:: lcd_update
.. doxygenfunction:: lcd_req
.. doxygenfunction:: lcd_sync_update
