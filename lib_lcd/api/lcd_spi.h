// Copyright (c) 2026, XMOS Ltd, All rights reserved
// This software is available under the terms provided in LICENSE.txt.
#ifndef _lcd_spi_h_
#define _lcd_spi_h_

/*
 * SPI LCD driver: ILI9341 and ST7789 controllers.
 *
 * The panel is written over a lib_spi spi_master() task, so other devices,
 * such as a touch controller, can share the bus on other chip select bits.
 * A separate output port drives the panel's data/command (D/C) line and,
 * optionally, its reset line.
 *
 * The driver accepts RGB565 and, on ST7789, packed RGB444. Drawing, fonts
 * and frame buffers belong to the application or a higher-level library.
 */

#include <stdint.h>
#include <xs1.h>
#include <spi.h>

/** LCD controller. */
typedef enum {
    LCD_SPI_ILI9341 = 0,    /**< Ilitek ILI9341, 240 x 320 */
    LCD_SPI_ST7789  = 1,    /**< Sitronix ST7789 (ST7789V/VW), up to 240 x 320 */
} lcd_spi_controller_t;

/** Rotation of the image, clockwise from the panel's native orientation. */
typedef enum {
    LCD_ROTATION_0   = 0,
    LCD_ROTATION_90  = 1,
    LCD_ROTATION_180 = 2,
    LCD_ROTATION_270 = 3,
} lcd_rotation_t;

/** Panel and wiring configuration. */
typedef struct {
    lcd_spi_controller_t controller;
    unsigned width;         /**< Panel width in pixels at LCD_ROTATION_0 */
    unsigned height;        /**< Panel height in pixels at LCD_ROTATION_0 */
    unsigned x_offset;      /**< Column of the panel in the controller's memory, usually 0 */
    unsigned y_offset;      /**< Row of the panel in the controller's memory, usually 0 */
    unsigned bgr;           /**< 1 if the panel's colour order is blue-green-red */
    unsigned invert;        /**< 1 to turn on colour inversion (most IPS panels) */
    unsigned spi_device;    /**< Device index of the panel on spi_master() */
    unsigned spi_khz;       /**< SPI clock in kHz */
    unsigned dc_mask;       /**< Bit of the control port driving D/C */
    unsigned reset_mask;    /**< Bit of the control port driving reset, or 0 if not connected */
} lcd_spi_config_t;

/** Typical 2.4" and 2.8" 240 x 320 ILI9341 modules. */
#define LCD_SPI_CONFIG_ILI9341_240X320(device, khz, dc, reset) \
    { LCD_SPI_ILI9341, 240, 320, 0, 0, 1, 0, (device), (khz), (dc), (reset) }

/** 1.3" 240 x 240 ST7789 IPS modules. */
#define LCD_SPI_CONFIG_ST7789_240X240(device, khz, dc, reset) \
    { LCD_SPI_ST7789, 240, 240, 0, 0, 0, 1, (device), (khz), (dc), (reset) }

/** Driver state. Members are read with lcd_spi_width() and lcd_spi_height(). */
typedef struct {
    lcd_spi_config_t config;
    lcd_rotation_t rotation;
    unsigned width;         // In the current rotation
    unsigned height;
    unsigned x_start;       // Controller address of pixel (0, 0)
    unsigned y_start;
    unsigned ctrl;          // Value driven on the control port
    uint8_t colmod;          // Current controller pixel format
} lcd_spi_t;

/** Convert 8-bit red, green and blue to RGB565. */
#define LCD_RGB565(r, g, b) \
    ((uint16_t)((((r) & 0xF8) << 8) | (((g) & 0xFC) << 3) | ((b) >> 3)))

#ifdef __XC__

/** Reset and initialise the panel, clear it to black and turn it on.
 *
 *  \param spi       Client of the spi_master() task the panel is on
 *  \param p_ctrl    Port driving the panel's D/C and reset lines
 *  \param lcd       Driver state, initialised by this function
 *  \param config    Panel and wiring configuration
 *  \param rotation  Initial rotation
 */
void lcd_spi_init(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                  const lcd_spi_config_t &config, lcd_rotation_t rotation);

/** Change the rotation. The image already on the panel is not redrawn. */
void lcd_spi_set_rotation(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                          lcd_rotation_t rotation);

/** Fill a rectangle with one RGB565 colour. The rectangle is clipped to
 *  the panel. */
void lcd_spi_fill_rect(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                       unsigned x, unsigned y, unsigned w, unsigned h, uint16_t colour);

/** Write a rectangle of pixels: w * h RGB565 values, row by row, each most
 *  significant byte first (2 * w * h bytes). The rectangle must lie within
 *  the panel. */
void lcd_spi_write_rect(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                        unsigned x, unsigned y, unsigned w, unsigned h,
                        const uint8_t pixels[]);

/** Write a packed RGB444 rectangle to an ST7789.
 *
 *  Each pair of pixels occupies three bytes: R0:G0, B0:R1, G1:B1,
 *  with the first component in each byte's high nibble. Pixels are in
 *  row order. The rectangle must fit the panel and contain an even number
 *  of pixels. Other controllers and invalid dimensions are ignored.
 *  The driver selects the pixel format automatically for each drawing call.
 */
void lcd_spi_write_rect_rgb444(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                               unsigned x, unsigned y, unsigned w, unsigned h,
                               const uint8_t pixels[]);

/** Turn the display output on or off. Its memory is kept. */
void lcd_spi_display_on(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd, int enable);

/** Width of the panel in the current rotation. */
unsigned lcd_spi_width(const lcd_spi_t &lcd);

/** Height of the panel in the current rotation. */
unsigned lcd_spi_height(const lcd_spi_t &lcd);

#endif // __XC__

#endif // _lcd_spi_h_
