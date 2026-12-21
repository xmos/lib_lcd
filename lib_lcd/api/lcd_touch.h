#ifndef LCD_TOUCH_H_
#define LCD_TOUCH_H_

#include <stdint.h>

#ifdef __lcd_conf_h_exists__
#include "lcd_conf.h"
#endif

/** XPT2046 SPI clock in kHz. Override in lcd_conf.h. */
#ifndef LCD_TOUCH_SPI_KHZ
#define LCD_TOUCH_SPI_KHZ 1000
#endif

#if LCD_TOUCH_SPI_KHZ < 100 || LCD_TOUCH_SPI_KHZ > 2000
#error "LCD_TOUCH_SPI_KHZ must be between 100 and 2000"
#endif

/** Raw 12-bit XPT2046 conversions. X and Y are in the sensor's orientation. */
typedef struct {
    uint16_t x;   /**< X position */
    uint16_t y;   /**< Y position */
    uint16_t z1;  /**< First pressure channel */
    uint16_t z2;  /**< Second pressure channel */
} lcd_touch_raw_t;

#ifdef __XC__
#include <spi.h>

/** Read one XPT2046 sample, then leave the controller in pen-detect mode.
 *
 *  The application can check PENIRQ before it calls this function. PENIRQ
 *  goes low on contact when the controller is idle. Its level can change
 *  during a read.
 *  If there is no contact, the position values are undefined.
 *
 *  \param spi        Client of the shared or independent spi_master() task.
 *                    Its MISO port must be connected to the touch controller.
 *  \param spi_device Device index of the touch controller on that task.
 *  \param sample     Raw position and pressure readings.
 */
void lcd_touch_read_raw(client spi_master_if spi, unsigned spi_device, lcd_touch_raw_t &sample);

#endif // __XC__

#endif // LCD_TOUCH_H_
