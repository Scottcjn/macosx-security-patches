#include "../kernel_patches/CVE-2011-0182-Font/font_validation.c"

static int failures;

static void check(int condition)
{
    if (!condition) {
        failures++;
    }
}

static void write_u32(uint8_t *p, uint32_t v)
{
    memcpy(p, &v, 4); // host order matches the reads in font_validation.c
}

static void write_u16(uint8_t *p, uint16_t v)
{
    memcpy(p, &v, 2);
}

// Build a minimal TTF: sfnt header + numTables entries of FontTableEntry.
static size_t build_font(uint8_t *buf, uint16_t numTables,
                          const FontTableEntry *entries)
{
    write_u32(buf, 0x00010000); // TrueType signature
    write_u16(buf + 4, numTables);
    write_u16(buf + 6, 0); // searchRange
    write_u16(buf + 8, 0); // entrySelector
    write_u16(buf + 10, 0); // rangeShift

    for (uint16_t i = 0; i < numTables; i++) {
        uint8_t *e = buf + 12 + i * 16;
        write_u32(e, entries[i].tag);
        write_u32(e + 4, entries[i].checksum);
        write_u32(e + 8, entries[i].offset);
        write_u32(e + 12, entries[i].length);
    }
    return 12 + (size_t)numTables * 16;
}

static void test_accepts_well_formed_font(void)
{
    uint8_t buf[128];
    FontTableEntry entries[1] = {
        { .tag = 0x676c7966, .checksum = 0, .offset = 40, .length = 20 },
    };
    size_t dataSize = 100; // pretend the file is 100 bytes total
    build_font(buf, 1, entries);

    check(validate_font_table(buf, dataSize) == 1);
}

static void test_rejects_table_extending_past_file(void)
{
    uint8_t buf[128];
    FontTableEntry entries[1] = {
        { .tag = 0x676c7966, .checksum = 0, .offset = 90, .length = 20 },
    };
    size_t dataSize = 100; // 90 + 20 = 110 > 100
    build_font(buf, 1, entries);

    check(validate_font_table(buf, dataSize) == 0);
}

// The bug: offset + length wraps around 32-bit arithmetic (offset is
// attacker-controlled and close to UINT32_MAX), so the naive
// "offset + length > dataSize" check silently passes a table that is
// nowhere near inside the file. THIS is the check CVE-2011-0182 protection
// exists to enforce.
static void test_rejects_integer_overflow_offset(void)
{
    uint8_t buf[128];
    FontTableEntry entries[1] = {
        { .tag = 0x676c7966, .checksum = 0,
          .offset = 0xFFFFFFFFu, .length = 1 }, // wraps to 0 if summed
    };
    size_t dataSize = 100;
    build_font(buf, 1, entries);

    check(validate_font_table(buf, dataSize) == 0);
}

static void test_rejects_overflow_with_large_length(void)
{
    uint8_t buf[128];
    FontTableEntry entries[1] = {
        { .tag = 0x676c7966, .checksum = 0,
          .offset = 0xFFFFFF00u, .length = 0x200u }, // wraps to 0x100
    };
    size_t dataSize = 100;
    build_font(buf, 1, entries);

    check(validate_font_table(buf, dataSize) == 0);
}

static void test_rejects_too_many_tables(void)
{
    uint8_t buf[16];
    write_u32(buf, 0x00010000);
    write_u16(buf + 4, 200); // > 128 max

    check(validate_font_table(buf, sizeof(buf)) == 0);
}

static void test_rejects_short_buffer(void)
{
    uint8_t buf[8] = {0};
    check(validate_font_table(buf, sizeof(buf)) == 0);
}

int main(void)
{
    test_accepts_well_formed_font();
    test_rejects_table_extending_past_file();
    test_rejects_integer_overflow_offset();
    test_rejects_overflow_with_large_length();
    test_rejects_too_many_tables();
    test_rejects_short_buffer();

    return failures == 0 ? 0 : 1;
}
