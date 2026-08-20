// leopard/ and snowleopard/ ship byte-identical validate_font_file() logic
// (verified: `diff` after normalizing leopard's CRLF line endings shows the
// only difference between the two files is one string literal in a debug
// log line). Testing the leopard copy exercises both.
#include "../leopard/kernel_patches/CVE-2011-0182-Font/font_parsing_guard.c"

#include <stdlib.h>

static int failures;

static void check(int condition)
{
    if (!condition) {
        failures++;
    }
}

static void write_be32_buf(unsigned char *p, unsigned int v)
{
    p[0] = (unsigned char)(v >> 24);
    p[1] = (unsigned char)(v >> 16);
    p[2] = (unsigned char)(v >> 8);
    p[3] = (unsigned char)v;
}

static void write_be16_buf(unsigned char *p, unsigned short v)
{
    p[0] = (unsigned char)(v >> 8);
    p[1] = (unsigned char)v;
}

// Writes a sfnt (TTF/OTF) file with `numTables` directory entries, all of
// them harmless [tag 'harm', offset 0, length 0] except optionally one
// poisoned entry (bad_index >= 0) with an out-of-file offset/length. Returns
// an open read-only fd to the file, or -1. Caller must close+unlink.
static int make_font_fd(const char *path, unsigned short numTables,
                         int bad_index, unsigned int bad_offset,
                         unsigned int bad_length, size_t truncate_to)
{
    size_t full_size = 12 + (size_t)numTables * 16;
    unsigned char *buf = calloc(1, full_size);
    write_be32_buf(buf, 0x00010000); // TTF magic
    write_be16_buf(buf + 4, numTables);

    for (unsigned short i = 0; i < numTables; i++) {
        unsigned char *entry = buf + 12 + (size_t)i * 16;
        memcpy(entry, "harm", 4);
        write_be32_buf(entry + 4, 0); // checksum
        if ((int)i == bad_index) {
            write_be32_buf(entry + 8, bad_offset);
            write_be32_buf(entry + 12, bad_length);
        } else {
            write_be32_buf(entry + 8, 0);
            write_be32_buf(entry + 12, 0);
        }
    }

    size_t write_size = truncate_to ? truncate_to : full_size;
    FILE *f = fopen(path, "wb");
    fwrite(buf, 1, write_size, f);
    fclose(f);
    free(buf);

    return open(path, O_RDONLY);
}

static void test_accepts_well_formed_small_font(void)
{
    const char *path = "/tmp/mspf_valid_small.ttf";
    int fd = make_font_fd(path, 3, -1, 0, 0, 0);
    check(fd >= 0);
    check(validate_font_file(fd) == 1);
    close(fd);
    unlink(path);
}

// This is the core bug: with the old 256-byte header buffer, any font
// claiming more than ~15 tables blew past `sizeof(header)`, the broken
// `if ((size_t)n >= needed || needed <= sizeof(header))` gate went false,
// and the ENTIRE directory -- every single entry, not just the ones past
// byte 256 -- was skipped without a single bounds check, yet the function
// still returned 1 (valid). A 20-table font is unremarkable (real TTF/OTF
// files routinely ship 15-20+ tables), so this was not an edge case.
static void test_rejects_poisoned_entry_beyond_old_256_byte_window(void)
{
    const char *path = "/tmp/mspf_poison_late.ttf";
    // Table #18 (past the ~15 that fit in the old 256-byte buffer) claims
    // an offset/length pair that is nowhere near inside the file.
    int fd = make_font_fd(path, 20, 18, 0x10000000u, 0x10000000u, 0);
    check(fd >= 0);
    check(validate_font_file(fd) == 0);
    close(fd);
    unlink(path);
}

// Same bug, but the poisoned entry is early (index 0) in a large-table-count
// font -- proves the fix isn't merely "read more bytes" but that every
// entry up to numTables is actually walked once the directory fits.
static void test_rejects_poisoned_first_entry_in_large_font(void)
{
    const char *path = "/tmp/mspf_poison_first.ttf";
    int fd = make_font_fd(path, 30, 0, 0xFFFFFFFFu, 1, 0);
    check(fd >= 0);
    check(validate_font_file(fd) == 0);
    close(fd);
    unlink(path);
}

// A file that lies about having N tables but was truncated after fewer of
// them were actually written must be rejected outright, not have its
// unread tail silently treated as "nothing to check here, must be fine."
static void test_rejects_truncated_directory(void)
{
    const char *path = "/tmp/mspf_truncated.ttf";
    // Claims 10 tables (needs 12+160=172 bytes) but the file is cut off
    // after only 2 entries' worth of data (12+32=44 bytes).
    int fd = make_font_fd(path, 10, -1, 0, 0, 44);
    check(fd >= 0);
    check(validate_font_file(fd) == 0);
    close(fd);
    unlink(path);
}

static void test_accepts_large_but_entirely_valid_font(void)
{
    const char *path = "/tmp/mspf_valid_large.ttf";
    int fd = make_font_fd(path, 40, -1, 0, 0, 0);
    check(fd >= 0);
    check(validate_font_file(fd) == 1);
    close(fd);
    unlink(path);
}

static void test_rejects_too_many_tables(void)
{
    const char *path = "/tmp/mspf_too_many.ttf";
    unsigned char header[12];
    write_be32_buf(header, 0x00010000);
    write_be16_buf(header + 4, 300); // > MAX_NUM_TABLES (256)
    FILE *f = fopen(path, "wb");
    fwrite(header, 1, sizeof(header), f);
    fclose(f);

    int fd = open(path, O_RDONLY);
    check(fd >= 0);
    check(validate_font_file(fd) == 0);
    close(fd);
    unlink(path);
}

int main(void)
{
    test_accepts_well_formed_small_font();
    test_rejects_poisoned_entry_beyond_old_256_byte_window();
    test_rejects_poisoned_first_entry_in_large_font();
    test_rejects_truncated_directory();
    test_accepts_large_but_entirely_valid_font();
    test_rejects_too_many_tables();

    return failures == 0 ? 0 : 1;
}
