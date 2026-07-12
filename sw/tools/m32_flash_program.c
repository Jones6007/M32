#include <stdint.h>

#define SPI_CTRL       0x10002000u
#define SPI_STATUS     0x10002004u
#define SPI_TXRX       0x10002008u
#define SPI_CS         0x1000200cu

#define CTRL_ADDR      0x8004ff00u
#define CTRL_MAGIC     0x4d333246u

#define STATUS_IDLE    0x00000000u
#define STATUS_BUSY    0x42555359u
#define STATUS_DONE    0x444f4e45u
#define STATUS_BADMAG  0x45524d47u
#define STATUS_RANGE   0x45525247u
#define STATUS_ID      0x45524944u
#define STATUS_VERIFY  0x45525646u

#define FLASH_SIZE     0x01000000u
#define SECTOR_SIZE    4096u
#define PAGE_SIZE      256u

struct flash_ctrl {
    volatile uint32_t magic;
    volatile uint32_t flash_offset;
    volatile uint32_t length;
    volatile uint32_t payload_addr;
    volatile uint32_t status;
    volatile uint32_t error_offset;
    volatile uint32_t expected;
    volatile uint32_t actual;
};

static volatile struct flash_ctrl *const ctrl = (volatile struct flash_ctrl *)CTRL_ADDR;

static inline void mmio_write32(uint32_t addr, uint32_t value)
{
    *(volatile uint32_t *)addr = value;
}

static inline uint32_t mmio_read32(uint32_t addr)
{
    return *(volatile uint32_t *)addr;
}

static uint8_t spi_xfer(uint8_t value)
{
    mmio_write32(SPI_TXRX, value);
    while ((mmio_read32(SPI_STATUS) & (1u << 2)) == 0u) {
    }
    return (uint8_t)mmio_read32(SPI_TXRX);
}

static void spi_cs_low(void)
{
    mmio_write32(SPI_CS, 1u);
}

static void spi_cs_high(void)
{
    mmio_write32(SPI_CS, 0u);
}

static void flash_cmd(uint8_t cmd)
{
    spi_cs_low();
    (void)spi_xfer(cmd);
    spi_cs_high();
}

static void flash_wren(void)
{
    flash_cmd(0x06u);
}

static uint8_t flash_status(void)
{
    uint8_t status;

    spi_cs_low();
    (void)spi_xfer(0x05u);
    status = spi_xfer(0x00u);
    spi_cs_high();
    return status;
}

static void flash_wait_ready(void)
{
    while ((flash_status() & 0x01u) != 0u) {
    }
}

static void flash_addr(uint32_t addr)
{
    (void)spi_xfer((uint8_t)(addr >> 16));
    (void)spi_xfer((uint8_t)(addr >> 8));
    (void)spi_xfer((uint8_t)addr);
}

static void flash_read_id(uint8_t *id0, uint8_t *id1, uint8_t *id2)
{
    spi_cs_low();
    (void)spi_xfer(0x9fu);
    *id0 = spi_xfer(0x00u);
    *id1 = spi_xfer(0x00u);
    *id2 = spi_xfer(0x00u);
    spi_cs_high();
}

static void flash_sector_erase(uint32_t addr)
{
    flash_wren();
    spi_cs_low();
    (void)spi_xfer(0x20u);
    flash_addr(addr);
    spi_cs_high();
    flash_wait_ready();
}

static void flash_page_program(uint32_t addr, const uint8_t *data, uint32_t len)
{
    uint32_t i;

    flash_wren();
    spi_cs_low();
    (void)spi_xfer(0x02u);
    flash_addr(addr);
    for (i = 0; i < len; i++) {
        (void)spi_xfer(data[i]);
    }
    spi_cs_high();
    flash_wait_ready();
}

static uint8_t flash_read_byte(uint32_t addr)
{
    uint8_t value;

    spi_cs_low();
    (void)spi_xfer(0x03u);
    flash_addr(addr);
    value = spi_xfer(0x00u);
    spi_cs_high();
    return value;
}

static void finish(uint32_t status)
{
    ctrl->status = status;
    for (;;) {
    }
}

void m32_flash_program_main(void)
{
    uint32_t flash_offset = ctrl->flash_offset;
    uint32_t length = ctrl->length;
    const uint8_t *payload = (const uint8_t *)ctrl->payload_addr;
    uint32_t end = flash_offset + length;
    uint32_t sector;
    uint32_t pos;
    uint8_t id0;
    uint8_t id1;
    uint8_t id2;

    ctrl->status = STATUS_BUSY;
    ctrl->error_offset = 0u;
    ctrl->expected = 0u;
    ctrl->actual = 0u;

    if (ctrl->magic != CTRL_MAGIC) {
        finish(STATUS_BADMAG);
    }
    if ((length == 0u) || (flash_offset >= FLASH_SIZE) || (end > FLASH_SIZE) || (end < flash_offset)) {
        finish(STATUS_RANGE);
    }

    mmio_write32(SPI_CTRL, 4u);
    spi_cs_high();
    flash_wait_ready();
    flash_read_id(&id0, &id1, &id2);
    ctrl->actual = ((uint32_t)id0 << 16) | ((uint32_t)id1 << 8) | (uint32_t)id2;
    if ((id0 == 0x00u && id1 == 0x00u && id2 == 0x00u) ||
        (id0 == 0xffu && id1 == 0xffu && id2 == 0xffu)) {
        finish(STATUS_ID);
    }

    for (sector = flash_offset & ~(SECTOR_SIZE - 1u); sector < end; sector += SECTOR_SIZE) {
        ctrl->error_offset = sector;
        flash_sector_erase(sector);
    }

    for (pos = 0u; pos < length;) {
        uint32_t addr = flash_offset + pos;
        uint32_t page_left = PAGE_SIZE - (addr & (PAGE_SIZE - 1u));
        uint32_t todo = length - pos;
        if (todo > page_left) {
            todo = page_left;
        }
        ctrl->error_offset = addr;
        flash_page_program(addr, payload + pos, todo);
        pos += todo;
    }

    for (pos = 0u; pos < length; pos++) {
        uint8_t expected = payload[pos];
        uint8_t actual = flash_read_byte(flash_offset + pos);
        if (actual != expected) {
            ctrl->error_offset = flash_offset + pos;
            ctrl->expected = expected;
            ctrl->actual = actual;
            finish(STATUS_VERIFY);
        }
    }

    ctrl->error_offset = length;
    ctrl->expected = 0u;
    finish(STATUS_DONE);
}
