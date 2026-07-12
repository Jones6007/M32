## PYNQ-Z2 board constraints for M32 PL-only bring-up.
## RISC-V/SoC fabric clock is generated at 50 MHz from the 125 MHz sysclk.

set_property PACKAGE_PIN H16 [get_ports sysclk]
set_property IOSTANDARD LVCMOS33 [get_ports sysclk]
create_clock -period 8.000 -name sysclk [get_ports sysclk]

## Push buttons. btn[0] is used as active-high reset in the FPGA wrapper.
set_property PACKAGE_PIN D19 [get_ports {btn[0]}]
set_property PACKAGE_PIN D20 [get_ports {btn[1]}]
set_property PACKAGE_PIN L20 [get_ports {btn[2]}]
set_property PACKAGE_PIN L19 [get_ports {btn[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {btn[*]}]

## Slide switches.
set_property PACKAGE_PIN M20 [get_ports {sw[0]}]
set_property PACKAGE_PIN M19 [get_ports {sw[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[*]}]

## User LEDs driven by GPIO output bits [3:0] when GPIO OE bits [3:0] are set.
set_property PACKAGE_PIN R14 [get_ports {led[0]}]
set_property PACKAGE_PIN P14 [get_ports {led[1]}]
set_property PACKAGE_PIN N16 [get_ports {led[2]}]
set_property PACKAGE_PIN M14 [get_ports {led[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[*]}]

## UART (PMOD pin 1-2, top row).
## Connect UART TX/RX to a 3.3V USB-serial adapter, 115200 8N1.
set_property PACKAGE_PIN Y18 [get_ports uart_tx]
set_property PACKAGE_PIN Y19 [get_ports uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_tx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx]

## PMODB SPI flash header pins.
## Flash pin 1  ~CS      -> PMODB pin 1
## Flash pin 2  MOSI/DQ0 -> PMODB pin 2
## Flash pin 3  MISO/DQ1 -> PMODB pin 3
## Flash pin 4  SCK      -> PMODB pin 4
## Flash pin 5  GND      -> PMODB pin 5  (board ground)
## Flash pin 6  VCC      -> PMODB pin 6  (board 3.3V)
## Flash pin 7  NC       -> PMODB pin 7  (unused)
## Flash pin 8  RST      -> PMODB pin 8  (driven high)
## Flash pin 9  W/DQ2    -> PMODB pin 9  (driven high)
## Flash pin 10 HLD/DQ3  -> PMODB pin 10 (driven high)
## Flash pin 11 GND      -> PMODB pin 11 (board ground)
## Flash pin 12 VCC      -> PMODB pin 12 (board 3.3V)
set_property -dict { PACKAGE_PIN W14 IOSTANDARD LVCMOS33 } [get_ports {spi_cs_no}]
set_property -dict { PACKAGE_PIN Y14 IOSTANDARD LVCMOS33 } [get_ports {spi_mosi_o}]
set_property -dict { PACKAGE_PIN T11 IOSTANDARD LVCMOS33 } [get_ports {spi_miso_i}]
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports {spi_sck_o}]
set_property -dict { PACKAGE_PIN W16 IOSTANDARD LVCMOS33 } [get_ports {flash_rst_no}]
set_property -dict { PACKAGE_PIN V12 IOSTANDARD LVCMOS33 } [get_ports {flash_wp_no}]
set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports {flash_hold_no}]

## JTAG (PMOD pin 7-10, bottom row).
## Digilent HS2 wiring: TMS->PIN7, TDI->PIN8, TDO->PIN9, TCK->PIN10.
## No TRST_N connection is required; HS2 does not provide TRST_N.
set_property PACKAGE_PIN U18 [get_ports jtag_tms]
set_property PACKAGE_PIN U19 [get_ports jtag_tdi]
set_property PACKAGE_PIN W18 [get_ports jtag_tdo]
set_property PACKAGE_PIN W19 [get_ports jtag_tck]
set_property IOSTANDARD LVCMOS33 [get_ports jtag_tms]
set_property IOSTANDARD LVCMOS33 [get_ports jtag_tdi]
set_property IOSTANDARD LVCMOS33 [get_ports jtag_tdo]
set_property IOSTANDARD LVCMOS33 [get_ports jtag_tck]

## Reserved JTAG pins. Keep these false paths so a future debug TAP can be
## reintroduced without making PMOD TCK part of the system clock timing domain.
set_false_path -from [get_ports jtag_tck]
set_false_path -to [get_ports jtag_tdo]

## W19 (PMOD PIN10) is not clock-capable. If a future debug TAP uses TCK,
## HS2 is expected to run at low MHz rates, so fabric routing is acceptable.
## The CLOCK_DEDICATED_ROUTE override is applied by build.tcl after synthesis,
## when the jtag_tck IBUF net exists.
