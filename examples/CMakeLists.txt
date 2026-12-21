cmake_minimum_required(VERSION 3.21)
include($ENV{XMOS_CMAKE_PATH}/xcommon.cmake)
project(lib_lcd_examples)

add_subdirectory(app_lcd_spi_demo)
add_subdirectory(app_lcd_touch_demo)
