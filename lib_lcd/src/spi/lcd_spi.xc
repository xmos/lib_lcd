// Copyright (c) 2026, XMOS Ltd, All rights reserved
// This software is available under the terms provided in LICENSE.txt.

#include <stdint.h>
#include <xs1.h>
#include <timer.h>
#include "lcd_spi.h"

/* Commands common to the ILI9341 and ST7789 */
#define CMD_SWRESET     0x01
#define CMD_SLPOUT      0x11
#define CMD_NORON       0x13
#define CMD_INVOFF      0x20
#define CMD_INVON       0x21
#define CMD_DISPOFF     0x28
#define CMD_DISPON      0x29
#define CMD_CASET       0x2A
#define CMD_RASET       0x2B
#define CMD_RAMWR       0x2C
#define CMD_MADCTL      0x36
#define CMD_COLMOD      0x3A

/* ILI9341 power and timing */
#define ILI9341_FRMCTR1 0xB1
#define ILI9341_DFUNCTR 0xB6
#define ILI9341_PWCTR1  0xC0
#define ILI9341_PWCTR2  0xC1
#define ILI9341_VMCTR1  0xC5
#define ILI9341_VMCTR2  0xC7

/* MADCTL bits */
#define MADCTL_MY       0x80    // Row address order
#define MADCTL_MX       0x40    // Column address order
#define MADCTL_MV       0x20    // Row/column exchange
#define MADCTL_BGR      0x08

#define COLMOD_RGB565   0x55
#define COLMOD_RGB444   0x53    // Keep the RGB interface setting; select 12 bits for SPI.

/* Both controllers have 240 x 320 pixels of memory */
#define RAM_WIDTH       240
#define RAM_HEIGHT      320

#define FILL_PIXELS     64      // Pixels sent per transfer when filling

/* Memory access order for each rotation. The ILI9341 values match the
 * common 240 x 320 modules; the ST7789 values match its datasheet. */
static const uint8_t madctl_ili9341[4] = {
    MADCTL_MX, MADCTL_MV, MADCTL_MY, MADCTL_MY | MADCTL_MX | MADCTL_MV
};
static const uint8_t madctl_st7789[4] = {
    0, MADCTL_MX | MADCTL_MV, MADCTL_MX | MADCTL_MY, MADCTL_MY | MADCTL_MV
};

/*
 * Bus helpers. lib_spi waits for each transfer to finish before returning,
 * so the D/C line can change between transfers.
 */
static void set_dc(out port p_ctrl, lcd_spi_t &lcd, int data)
{
    lcd.ctrl = data ? (lcd.ctrl | lcd.config.dc_mask) : (lcd.ctrl & ~lcd.config.dc_mask);
    p_ctrl <: lcd.ctrl;
}

static void begin(client spi_master_if spi, lcd_spi_t &lcd)
{
    spi.begin_transaction(lcd.config.spi_device, lcd.config.spi_khz, SPI_MODE_0);
}

static void end(client spi_master_if spi)
{
    spi.end_transaction(0);
}

static void command(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd, uint8_t cmd)
{
    set_dc(p_ctrl, lcd, 0);
    (void)spi.transfer8(cmd);
    set_dc(p_ctrl, lcd, 1);
}

/* A command and its parameters in one transaction */
static void write_command(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                          uint8_t cmd, const uint8_t params[], unsigned count)
{
    begin(spi, lcd);
    command(spi, p_ctrl, lcd, cmd);
    for (unsigned i = 0; i < count; i++) {
        (void)spi.transfer8(params[i]);
    }
    end(spi);
}

static void write_command0(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd, uint8_t cmd)
{
    begin(spi, lcd);
    command(spi, p_ctrl, lcd, cmd);
    end(spi);
}

static void write_command1(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                           uint8_t cmd, uint8_t param)
{
    const uint8_t params[1] = {param};
    write_command(spi, p_ctrl, lcd, cmd, params, 1);
}

static void set_pixel_format(client spi_master_if spi, out port p_ctrl,
                             lcd_spi_t &lcd, uint8_t colmod)
{
    if (lcd.colmod != colmod) {
        write_command1(spi, p_ctrl, lcd, CMD_COLMOD, colmod);
        lcd.colmod = colmod;
    }
}

/* lib_spi's transfer_array() takes a constant length, so send fixed chunks. */
#pragma unsafe arrays
static void send_bytes(client spi_master_if spi, const uint8_t data[], unsigned len)
{
    unsigned i = 0;
    for (; i + 512 <= len; i += 512) {
        spi.transfer_array(&data[i], null, 512);
    }
    for (; i + 32 <= len; i += 32) {
        spi.transfer_array(&data[i], null, 32);
    }
    for (; i + 2 <= len; i += 2) {
        spi.transfer_array(&data[i], null, 2);
    }
    if (i < len) {
        (void)spi.transfer8(data[i]);
    }
}

/* Start a memory write to a window, leaving the transaction open */
static void begin_window(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                         unsigned x, unsigned y, unsigned w, unsigned h)
{
    const unsigned x0 = lcd.x_start + x, x1 = x0 + w - 1;
    const unsigned y0 = lcd.y_start + y, y1 = y0 + h - 1;

    begin(spi, lcd);
    command(spi, p_ctrl, lcd, CMD_CASET);
    (void)spi.transfer8(x0 >> 8);
    (void)spi.transfer8(x0);
    (void)spi.transfer8(x1 >> 8);
    (void)spi.transfer8(x1);
    command(spi, p_ctrl, lcd, CMD_RASET);
    (void)spi.transfer8(y0 >> 8);
    (void)spi.transfer8(y0);
    (void)spi.transfer8(y1 >> 8);
    (void)spi.transfer8(y1);
    command(spi, p_ctrl, lcd, CMD_RAMWR);
}

/*
 * Initialisation
 */
static void init_ili9341(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd)
{
    const uint8_t vcom[2] = {0x3E, 0x28};
    const uint8_t frame_rate[2] = {0x00, 0x18};             // 79 Hz
    const uint8_t display_function[3] = {0x08, 0x82, 0x27};

    // Power, VCOM and scan timing while the display is asleep
    write_command1(spi, p_ctrl, lcd, ILI9341_PWCTR1, 0x23);
    write_command1(spi, p_ctrl, lcd, ILI9341_PWCTR2, 0x10);
    write_command(spi, p_ctrl, lcd, ILI9341_VMCTR1, vcom, 2);
    write_command1(spi, p_ctrl, lcd, ILI9341_VMCTR2, 0x86);
    write_command(spi, p_ctrl, lcd, ILI9341_FRMCTR1, frame_rate, 2);
    write_command(spi, p_ctrl, lcd, ILI9341_DFUNCTR, display_function, 3);
    write_command1(spi, p_ctrl, lcd, CMD_COLMOD, COLMOD_RGB565);
    write_command0(spi, p_ctrl, lcd, CMD_SLPOUT);
    delay_milliseconds(120);
}

static void init_st7789(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd)
{
    write_command0(spi, p_ctrl, lcd, CMD_SLPOUT);
    delay_milliseconds(120);
    write_command1(spi, p_ctrl, lcd, CMD_COLMOD, COLMOD_RGB565);
    delay_milliseconds(10);
    write_command0(spi, p_ctrl, lcd, CMD_NORON);
    delay_milliseconds(10);
}

void lcd_spi_set_rotation(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                          lcd_rotation_t rotation)
{
    const unsigned r = (unsigned)rotation & 3;
    uint8_t madctl = (lcd.config.controller == LCD_SPI_ST7789) ? madctl_st7789[r] : madctl_ili9341[r];
    if (lcd.config.bgr) {
        madctl |= MADCTL_BGR;
    }

    // A panel smaller than the controller's memory appears at the other end
    // of an axis when that axis is reversed
    const unsigned col = (madctl & MADCTL_MX) ? RAM_WIDTH - lcd.config.width - lcd.config.x_offset
                                              : lcd.config.x_offset;
    const unsigned row = (madctl & MADCTL_MY) ? RAM_HEIGHT - lcd.config.height - lcd.config.y_offset
                                              : lcd.config.y_offset;
    if (madctl & MADCTL_MV) {
        lcd.width = lcd.config.height;
        lcd.height = lcd.config.width;
        lcd.x_start = row;
        lcd.y_start = col;
    } else {
        lcd.width = lcd.config.width;
        lcd.height = lcd.config.height;
        lcd.x_start = col;
        lcd.y_start = row;
    }
    lcd.rotation = (lcd_rotation_t)r;
    write_command1(spi, p_ctrl, lcd, CMD_MADCTL, madctl);
}

void lcd_spi_init(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                  const lcd_spi_config_t &config, lcd_rotation_t rotation)
{
    lcd.config = config;
    lcd.ctrl = config.dc_mask | config.reset_mask;

    // Hardware reset if wired, then software reset
    if (config.reset_mask) {
        p_ctrl <: lcd.ctrl & ~config.reset_mask;
        delay_milliseconds(20);
    }
    p_ctrl <: lcd.ctrl;
    delay_milliseconds(150);
    write_command0(spi, p_ctrl, lcd, CMD_SWRESET);
    delay_milliseconds(150);

    if (config.controller == LCD_SPI_ST7789) {
        init_st7789(spi, p_ctrl, lcd);
    } else {
        init_ili9341(spi, p_ctrl, lcd);
    }
    lcd.colmod = COLMOD_RGB565;
    write_command0(spi, p_ctrl, lcd, config.invert ? CMD_INVON : CMD_INVOFF);
    lcd_spi_set_rotation(spi, p_ctrl, lcd, rotation);

    // Clear the memory before showing it
    lcd_spi_fill_rect(spi, p_ctrl, lcd, 0, 0, lcd.width, lcd.height, 0);
    lcd_spi_display_on(spi, p_ctrl, lcd, 1);
    delay_milliseconds(20);
}

/*
 * Drawing
 */
void lcd_spi_fill_rect(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                       unsigned x, unsigned y, unsigned w, unsigned h, uint16_t colour)
{
    uint8_t pixels[FILL_PIXELS * 2];

    if (x >= lcd.width || y >= lcd.height || w == 0 || h == 0) {
        return;
    }
    if (w > lcd.width - x) {
        w = lcd.width - x;
    }
    if (h > lcd.height - y) {
        h = lcd.height - y;
    }
    for (unsigned i = 0; i < FILL_PIXELS; i++) {
        pixels[2 * i] = colour >> 8;
        pixels[2 * i + 1] = colour;
    }

    set_pixel_format(spi, p_ctrl, lcd, COLMOD_RGB565);
    begin_window(spi, p_ctrl, lcd, x, y, w, h);
    unsigned left = w * h;
    while (left >= FILL_PIXELS) {
        spi.transfer_array(pixels, null, FILL_PIXELS * 2);
        left -= FILL_PIXELS;
    }
    send_bytes(spi, pixels, left * 2);
    end(spi);
}

static int valid_rectangle(const lcd_spi_t &lcd, unsigned x, unsigned y, unsigned w, unsigned h)
{
    return w && h && x < lcd.width && y < lcd.height &&
           w <= lcd.width - x && h <= lcd.height - y;
}

void lcd_spi_write_rect(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                        unsigned x, unsigned y, unsigned w, unsigned h, const uint8_t pixels[])
{
    if (!valid_rectangle(lcd, x, y, w, h)) {
        return;
    }
    set_pixel_format(spi, p_ctrl, lcd, COLMOD_RGB565);
    begin_window(spi, p_ctrl, lcd, x, y, w, h);
    send_bytes(spi, pixels, w * h * 2);
    end(spi);
}

void lcd_spi_write_rect_rgb444(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd,
                               unsigned x, unsigned y, unsigned w, unsigned h,
                               const uint8_t pixels[])
{
    if (lcd.config.controller != LCD_SPI_ST7789 || !valid_rectangle(lcd, x, y, w, h) ||
        ((w * h) & 1)) {
        return;
    }
    set_pixel_format(spi, p_ctrl, lcd, COLMOD_RGB444);
    begin_window(spi, p_ctrl, lcd, x, y, w, h);
    send_bytes(spi, pixels, (w * h / 2) * 3);
    end(spi);
}

void lcd_spi_display_on(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd, int enable)
{
    write_command0(spi, p_ctrl, lcd, enable ? CMD_DISPON : CMD_DISPOFF);
}

unsigned lcd_spi_width(const lcd_spi_t &lcd)
{
    return lcd.width;
}

unsigned lcd_spi_height(const lcd_spi_t &lcd)
{
    return lcd.height;
}
