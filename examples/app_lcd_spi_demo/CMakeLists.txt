cmake_minimum_required(VERSION 3.21)
include($ENV{XMOS_CMAKE_PATH}/xcommon.cmake)
project(app_lcd_spi_demo)

set(APP_HW_TARGET           XK-EVK-XU316)

include(${CMAKE_CURRENT_LIST_DIR}/../deps.cmake)

# LCD_DEMO_CONTROLLER selects the panel: ILI9341 (240 x 320) or ST7789 (240 x 240)
if(NOT DEFINED LCD_DEMO_CONTROLLER)
    set(LCD_DEMO_CONTROLLER ILI9341)
endif()

set(APP_COMPILER_FLAGS      -O2
                            -g
                            -report
                            -DLCD_DEMO_${LCD_DEMO_CONTROLLER}=1)

set(APP_XSCOPE_SRCS         src/config.xscope)

set(XMOS_SANDBOX_DIR        ${CMAKE_CURRENT_LIST_DIR}/../../..)

XMOS_REGISTER_APP()
