cmake_minimum_required(VERSION 3.21)
include($ENV{XMOS_CMAKE_PATH}/xcommon.cmake)
project(app_lcd_touch_demo)

set(APP_HW_TARGET           XK-EVK-XU316)
set(APP_INCLUDES            src)
set(APP_COMPILER_FLAGS      -O2 -g -report)
set(APP_XSCOPE_SRCS         src/config.xscope)
set(XMOS_SANDBOX_DIR        ${CMAKE_CURRENT_LIST_DIR}/../../..)
include(${CMAKE_CURRENT_LIST_DIR}/../deps.cmake)

XMOS_REGISTER_APP()
