// Copyright (c) 2026, XMOS Ltd, All rights reserved
// This software is available under the terms provided in LICENSE.txt.

/*
 * SPI LCD demo for the XK-EVK-XU316, with the panel wired to J10 (tile 1):
 *
 *   J10 pin 1   3V3      VCC          J10 pin 2   X1D36  SCK
 *   J10 pin 3   X1D02    CS           J10 pin 4   GND    GND
 *   J10 pin 6   X1D04    D/C          J10 pin 7   X1D05  RESET
 *   J10 pin 14  3V3      LED          J10 pin 15  X1D38  MOSI (SDI)
 *
 * It draws a test pattern in each rotation, measures the fill rate, then
 * bounces a box around the screen.
 */

#include <platform.h>
#include <stdio.h>
#include <timer.h>
#include <xs1.h>
#include <spi.h>
#include "lcd_spi.h"

#define SPI_KHZ         50000

on tile[1]: out buffered port:32 p_sclk = XS1_PORT_1M;   // X1D36
on tile[1]: out buffered port:32 p_mosi = XS1_PORT_1O;   // X1D38
on tile[1]: out port p_ss = XS1_PORT_4A;                 // Bit 0 (X1D02): LCD chip select
on tile[1]: out port p_lcd_ctrl = XS1_PORT_4B;           // Bit 0 (X1D04): D/C, bit 1 (X1D05): reset
on tile[1]: clock spi_clk = XS1_CLKBLK_1;

#define LCD_DC          0x1
#define LCD_RESET       0x2

#if defined(LCD_DEMO_ST7789)
static const lcd_spi_config_t config = LCD_SPI_CONFIG_ST7789_240X240(0, SPI_KHZ, LCD_DC, LCD_RESET);
#define CONTROLLER_NAME "ST7789"
#else
static const lcd_spi_config_t config = LCD_SPI_CONFIG_ILI9341_240X320(0, SPI_KHZ, LCD_DC, LCD_RESET);
#define CONTROLLER_NAME "ILI9341"
#endif

#define BLACK   LCD_RGB565(0, 0, 0)
#define WHITE   LCD_RGB565(255, 255, 255)
#define RED     LCD_RGB565(255, 0, 0)
#define GREEN   LCD_RGB565(0, 255, 0)
#define BLUE    LCD_RGB565(0, 0, 255)
#define YELLOW  LCD_RGB565(255, 255, 0)
#define CYAN    LCD_RGB565(0, 255, 255)
#define MAGENTA LCD_RGB565(255, 0, 255)

#define BOX     32

/* Test pattern: eight colour bars, a white square at the top left (to show
 * the orientation) and a grey ramp along the bottom drawn with
 * lcd_spi_write_rect(). */
static void pattern(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd)
{
    const uint16_t bars[8] = {WHITE, YELLOW, CYAN, GREEN, MAGENTA, RED, BLUE, BLACK};
    const unsigned w = lcd_spi_width(lcd), h = lcd_spi_height(lcd);
    const unsigned ramp_h = 24;
    uint8_t line[320 * 2];

    for (unsigned i = 0; i < 8; i++) {
        const unsigned x0 = i * w / 8, x1 = (i + 1) * w / 8;
        lcd_spi_fill_rect(spi, p_ctrl, lcd, x0, 0, x1 - x0, h - ramp_h, bars[i]);
    }
    lcd_spi_fill_rect(spi, p_ctrl, lcd, 8, 8, 24, 24, BLACK);
    lcd_spi_fill_rect(spi, p_ctrl, lcd, 12, 12, 16, 16, WHITE);

    for (unsigned x = 0; x < w; x++) {
        const unsigned v = x * 255 / (w - 1);
        const uint16_t c = LCD_RGB565(v, v, v);
        line[2 * x] = c >> 8;
        line[2 * x + 1] = c;
    }
    for (unsigned y = h - ramp_h; y < h; y++) {
        lcd_spi_write_rect(spi, p_ctrl, lcd, 0, y, w, 1, line);
    }
}

static void measure_fill(client spi_master_if spi, out port p_ctrl, lcd_spi_t &lcd)
{
    const uint16_t colours[4] = {RED, GREEN, BLUE, BLACK};
    timer tmr;
    unsigned t0, t1;

    tmr :> t0;
    for (unsigned i = 0; i < 4; i++) {
        lcd_spi_fill_rect(spi, p_ctrl, lcd, 0, 0, lcd_spi_width(lcd), lcd_spi_height(lcd), colours[i]);
    }
    tmr :> t1;
    const unsigned us = (t1 - t0) / (4 * XS1_TIMER_MHZ);
    const unsigned bytes = lcd_spi_width(lcd) * lcd_spi_height(lcd) * 2;
    printf("Full-screen fill: %u us (%u frames/s, %u kbit/s)\n",
           us, 1000000 / us, (unsigned)((unsigned long long)bytes * 8 * 1000 / us));
}

static void demo(client spi_master_if spi, out port p_ctrl)
{
    lcd_spi_t lcd;

    printf("LCD demo: %s, SPI %u kHz\n", CONTROLLER_NAME, SPI_KHZ);
    lcd_spi_init(spi, p_ctrl, lcd, config, LCD_ROTATION_0);

    for (unsigned r = 0; r < 4; r++) {
        lcd_spi_set_rotation(spi, p_ctrl, lcd, (lcd_rotation_t)r);
        printf("Rotation %u: %u x %u. The white square should be at the top left.\n",
               r * 90, lcd_spi_width(lcd), lcd_spi_height(lcd));
        pattern(spi, p_ctrl, lcd);
        delay_seconds(3);
    }

    lcd_spi_set_rotation(spi, p_ctrl, lcd, LCD_ROTATION_90);
    measure_fill(spi, p_ctrl, lcd);

    // Bounce a box, redrawing only the strips it leaves and enters
    printf("Bouncing box\n");
    const unsigned w = lcd_spi_width(lcd), h = lcd_spi_height(lcd);
    int x = 0, y = 0, dx = 3, dy = 2;
    lcd_spi_fill_rect(spi, p_ctrl, lcd, 0, 0, w, h, BLACK);
    lcd_spi_fill_rect(spi, p_ctrl, lcd, x, y, BOX, BOX, YELLOW);
    while (1) {
        int nx = x + dx, ny = y + dy;
        if (nx < 0 || nx > (int)(w - BOX)) { dx = -dx; nx = x + dx; }
        if (ny < 0 || ny > (int)(h - BOX)) { dy = -dy; ny = y + dy; }
        lcd_spi_fill_rect(spi, p_ctrl, lcd, nx, ny, BOX, BOX, YELLOW);
        // Clear the parts of the old box outside the new one
        if (nx > x) lcd_spi_fill_rect(spi, p_ctrl, lcd, x, y, nx - x, BOX, BLACK);
        if (nx < x) lcd_spi_fill_rect(spi, p_ctrl, lcd, nx + BOX, y, x - nx, BOX, BLACK);
        if (ny > y) lcd_spi_fill_rect(spi, p_ctrl, lcd, x, y, BOX, ny - y, BLACK);
        if (ny < y) lcd_spi_fill_rect(spi, p_ctrl, lcd, x, ny + BOX, BOX, y - ny, BLACK);
        x = nx;
        y = ny;
        delay_milliseconds(16);
    }
}

int main(void)
{
    interface spi_master_if i_spi[1];

    par {
        on tile[1]: spi_master(i_spi, 1, p_sclk, p_mosi, null, p_ss, 1, spi_clk);
        on tile[1]: demo(i_spi[0], p_lcd_ctrl);
    }
    return 0;
}
