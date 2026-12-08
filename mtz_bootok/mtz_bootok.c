/*
 * Resets the boot counter of the stock Jancar LK (metazone item 0x101A2) once Android has booted.
 * The LK adds 1 at each boot and starts the recovery after more than 4; the stock firmware resets it
 * when the boot completes (ivi-settings, "BootCompleted"). Same ioctls as the stock /dev/mtz driver.
 */
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>
#include <log/log.h>

#define MTZ_CTL_CODE(t, f, m, a) (((t) << 16) | ((a) << 14) | ((f) << 2) | (m))
#define IOCTL_MZ_READ_VALUE  MTZ_CTL_CODE(0x22, 0x201, 0, 0)
#define IOCTL_MZ_WRITE_VALUE MTZ_CTL_CODE(0x22, 0x202, 0, 0)
#define IOCTL_MZ_FLUSH       MTZ_CTL_CODE(0x22, 0x209, 0, 0)
#define MTZ_BOOT_COUNT       0x101A2

struct mtz_ioctl {
    uint32_t in_size;
    uint32_t out_size;
    void *in;
    void *out;
    uint32_t *returned;
};

int main(void) {
    uint32_t idx = MTZ_BOOT_COUNT, value = 0, returned = 0, pair[2] = { MTZ_BOOT_COUNT, 0 };
    int block = 1, fd = open("/dev/mtz", O_RDWR | O_CLOEXEC);
    struct mtz_ioctl d;

    if (fd < 0) {
        ALOGE("open /dev/mtz: %s", strerror(errno));
        return 1;
    }
    d = (struct mtz_ioctl){ sizeof(idx), sizeof(value), &idx, &value, &returned };
    if (ioctl(fd, IOCTL_MZ_READ_VALUE, &d) == 0 && value == 0) {
        ALOGI("boot counter already 0");
        close(fd);
        return 0;
    }
    ALOGI("boot counter %u -> 0", value);
    d = (struct mtz_ioctl){ sizeof(pair), 0, pair, NULL, &returned };
    if (ioctl(fd, IOCTL_MZ_WRITE_VALUE, &d) < 0)
        ALOGE("write: %s", strerror(errno));
    d = (struct mtz_ioctl){ sizeof(block), 0, &block, NULL, &returned };
    if (ioctl(fd, IOCTL_MZ_FLUSH, &d) < 0)
        ALOGE("flush: %s", strerror(errno));
    close(fd);
    return 0;
}
