#include "lcd_touch.h"

// XPT2046 control bytes: 12-bit differential, power down after conversion.
#define XPT2046_READ_X  0xD0
#define XPT2046_READ_Y  0x90
#define XPT2046_READ_Z1 0xB0
#define XPT2046_READ_Z2 0xC0

static uint16_t conversion(uint8_t high, uint8_t low)
{
    // One leading bit and three trailing bits are outside the 12-bit result.
    unsigned word = ((unsigned)high << 8) | low;
    return (word >> 3) & 0x0FFF;
}

void lcd_touch_read_raw(client spi_master_if spi, unsigned spi_device, lcd_touch_raw_t &sample)
{
    // Each conversion takes 24 clocks: a command byte and two response bytes.
    const uint8_t commands[12] = {
        XPT2046_READ_X,  0, 0,
        XPT2046_READ_Y,  0, 0,
        XPT2046_READ_Z1, 0, 0,
        XPT2046_READ_Z2, 0, 0,
    };
    uint8_t response[sizeof(commands)];

    spi.begin_transaction(spi_device, LCD_TOUCH_SPI_KHZ, SPI_MODE_0);
    spi.transfer_array(commands, response, sizeof(commands));
    spi.end_transaction(0);

    sample.x  = conversion(response[1], response[2]);
    sample.y  = conversion(response[4], response[5]);
    sample.z1 = conversion(response[7], response[8]);
    sample.z2 = conversion(response[10], response[11]);
}
