#include <platform.h>
#include <stdio.h>
#include <timer.h>
#include <xs1.h>
#include "lcd_spi.h"
#include "lcd_touch.h"

on tile[1]: out buffered port:32 p_sclk = XS1_PORT_1M; // J10 pin 2: LCD SCK and T_CLK
on tile[1]: out buffered port:32 p_mosi = XS1_PORT_1O; // J10 pin 15: LCD SDI and T_DIN
on tile[1]: in buffered port:32 p_miso = XS1_PORT_1P; // J16 pin 2: T_DO
on tile[1]: out port p_ss = XS1_PORT_4A;              // J10 pins 3 and 5: LCD CS and T_CS
on tile[1]: out port p_lcd_ctrl = XS1_PORT_4B;        // J10 pins 6 and 7: D/C and RESET
on tile[1]: in port p_touch_irq = XS1_PORT_4C;        // J11 pin 3: T_IRQ (bit 0)
on tile[1]: clock spi_clk = XS1_CLKBLK_1;

#define LCD_DEVICE   0
#define TOUCH_DEVICE 1
#define TOUCH_IRQ    0x1

static const lcd_spi_config_t lcd_config =
    LCD_SPI_CONFIG_ILI9341_240X320(LCD_DEVICE, LCD_TOUCH_DEMO_LCD_KHZ, 0x1, 0x2);

static void demo(client spi_master_if spi, out port p_ctrl, in port p_irq)
{
    lcd_spi_t lcd;
    lcd_touch_raw_t sample;
    int previous_irq = -1;
    unsigned updates = 0;
    const uint16_t colours[2] = {LCD_RGB565(255, 0, 0), LCD_RGB565(0, 0, 255)};

    printf("ILI9341: %u kHz; XPT2046: %u kHz\n",
           (unsigned)LCD_TOUCH_DEMO_LCD_KHZ, (unsigned)LCD_TOUCH_SPI_KHZ);
    lcd_touch_read_raw(spi, TOUCH_DEVICE, sample); // Put the controller in pen-detect mode.
    lcd_spi_init(spi, p_ctrl, lcd, lcd_config, LCD_ROTATION_90);

    while (1) {
        // Check the IRQ between conversions. Other bits of this port can float.
        unsigned pins;
        p_irq :> pins;
        int irq = (pins & TOUCH_IRQ) != 0;
        if (irq != previous_irq) {
            printf("IRQ=%d (%s)\n", irq, irq ? "released" : "pressed");
            previous_irq = irq;
        }

        if (!irq) {
            lcd_touch_read_raw(spi, TOUCH_DEVICE, sample);
            unsigned pressure = 4095u + sample.z1 - sample.z2;
            printf("X=%u Y=%u Z1=%u Z2=%u pressure=%u\n",
                   (unsigned)sample.x, (unsigned)sample.y,
                   (unsigned)sample.z1, (unsigned)sample.z2, pressure);
        }

        // Repeat full fills so that the shared bus carries both types of traffic.
        if (updates % 10 == 0) {
            lcd_spi_fill_rect(spi, p_ctrl, lcd, 0, 0, lcd_spi_width(lcd), lcd_spi_height(lcd),
                              colours[(updates / 10) % 2]);
        }
        updates++;
        delay_milliseconds(50);
    }
}

int main(void)
{
    interface spi_master_if i_spi[1];

    par {
        on tile[1]: spi_master(i_spi, 1, p_sclk, p_mosi, p_miso, p_ss, 2, spi_clk);
        on tile[1]: demo(i_spi[0], p_lcd_ctrl, p_touch_irq);
    }
    return 0;
}
