# XMOS Library Agent Guidance

Before making changes, read the repository-specific guidance below and the
[XMOS agent instructions](https://github.com/xmos/xskills/blob/main/AGENTS.md).
Follow the central instructions to identify and consult relevant xskills guidance.

If central guidance is inaccessible, use this repository's README and relevant
documentation, preserve existing APIs and compatibility requirements, and report
the access limitation and any material verification gaps.

## Repository-Specific Guidance

- The library has two drivers: the SPI driver (`api/lcd_spi.h`,
  `src/spi/`) and the parallel RGB driver (`api/lcd.h`, `src/lcd.xc`).
  Keep the parallel driver's API and its legacy Makefile build
  (`module_build_info`) working.
- The SPI driver uses `lib_spi` for all SPI transfers; do not add SPI
  output code to this library. It only moves pixels: drawing, fonts and
  frame buffers belong in applications or a higher-level library.
- Read the [SPI Performance section](doc/rst/lib_lcd.rst#performance) before
  changing the SPI transfer path or choosing a frame rate or pixel format.
- Bring up new panels with `examples/app_lcd_spi_demo`. For performance
  figures, state the board, panel, pixel format and actual SPI clock, and
  distinguish measured write times from calculated payload times.
