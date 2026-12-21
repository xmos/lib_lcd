set(LIB_NAME                lib_lcd)
set(LIB_VERSION             4.0.0)
set(LIB_INCLUDES            api)
set(LIB_DEPENDENT_MODULES   "lib_spi(4.0.0)")
set(LIB_OPTIONAL_HEADERS    lcd_conf.h)

XMOS_REGISTER_MODULE()
