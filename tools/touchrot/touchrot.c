/* touchrot - TWRP touch on AC8227L units with a portrait panel mounted sideways (JAC_8229C2: 720 x 1280 MIPI, same
 * panel as the UJC201; 800 x 1280 works the same way).
 *
 * TWRP 9.0 turns the picture with persist.twrp.rotation (set by librehu_rotation) but not the touch: mtk-tpd keeps
 * the panel coordinates (portrait, range = framebuffer size). touchrot grabs mtk-tpd (EVIOCGRAB) and sends the
 * points again on a uinput device "jac-touch-rot" in screen coordinates (landscape), as touchfix on the UJC201.
 *  - Factory calibration written by librehu_touchcal (gt9xx_props != identity): mtk-tpd gives framebuffer coordinates
 *    (x', y'); rotation 90: X = y', Y = H - 1 - x' (H = short side); rotation 270: X = W - 1 - y', Y = x'.
 *    Points out of the screen (touch keys printed above the picture) are dropped.
 *  - No calibration (identity): raw Goodix coordinates, landscape 1024 x 600 with X inverted (UJC201 panel):
 *    X = (1024 - x) * W / 1024, Y = y * H / 600 (rotation 90; 270 mirrors both).
 * Rotation 0 / 180 (1024 x 600 landscape panels): exits at once, TWRP reads mtk-tpd itself.
 * Log: /tmp/touchrot.log. Static, no libc, 32-bit ARM EABI: build.sh.
 */
#define LR_NOLIBC
#include "../rotation/librehu_rotation.h"

typedef unsigned short u16;
typedef int s32;
typedef unsigned int u32;

#define SYS_exit 1
#define SYS_read 3
#define SYS_write 4
#define SYS_close 6
#define SYS_ioctl 54
#define SYS_nanosleep 162
#define SYS_openat 322
#define AT_FDCWD -100
#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2

static long sys(long n, long a, long b, long c) { return lr_sys(n, a, b, c, 0); }
static int op(const char *p, int f) { return (int)sys(SYS_openat, AT_FDCWD, (long)p, f); }
static void msleep(int ms) { long ts[2] = { ms / 1000, (ms % 1000) * 1000000L }; sys(SYS_nanosleep, (long)ts, 0, 0); }
static int streq(const char *a, const char *b) { while (*a && *a == *b) { a++; b++; } return *a == *b; }
static char *pnum(char *o, int v)
{
	char t[12];
	int n = 0;
	unsigned u = v < 0 ? (unsigned)-v : (unsigned)v;

	if (v < 0)
		*o++ = '-';
	do { t[n++] = (char)('0' + u % 10); u /= 10; } while (u);
	while (n)
		*o++ = t[--n];
	return o;
}
static void logs(const char *s, int v, int w)
{
	char b[128], *o = b;
	int fd = op("/tmp/touchrot.log", O_WRONLY | 0100 | 02000);

	if (fd < 0)
		return;
	while (*s && o < b + 90)
		*o++ = *s++;
	if (v != -1) { *o++ = ' '; o = pnum(o, v); }
	if (w != -1) { *o++ = ' '; o = pnum(o, w); }
	*o++ = '\n';
	sys(SYS_write, fd, (long)b, o - b);
	sys(SYS_close, fd, 0, 0);
}

#define IOC(d, t, n, s) (((unsigned)(d) << 30) | ((s) << 16) | ((t) << 8) | (n))
#define EVIOCGNAME(len) IOC(2, 'E', 0x06, len)
#define EVIOCGRAB IOC(1, 'E', 0x90, 4)
#define UI_SET_EVBIT IOC(1, 'U', 100, 4)
#define UI_SET_KEYBIT IOC(1, 'U', 101, 4)
#define UI_SET_ABSBIT IOC(1, 'U', 103, 4)
#define UI_SET_PROPBIT IOC(1, 'U', 110, 4)
#define UI_DEV_CREATE IOC(0, 'U', 1, 0)

/* struct input_event on 32-bit ARM: struct timeval of two 32-bit longs */
struct ev { s32 sec, usec; u16 type, code; s32 value; };
#define EV_SYN 0
#define EV_KEY 1
#define EV_ABS 3
#define SYN_REPORT 0
#define SYN_MT_REPORT 2
#define BTN_TOUCH 0x14a
#define ABS_X 0
#define ABS_Y 1
#define ABS_MT_TOUCH_MAJOR 0x30
#define ABS_MT_POSITION_X 0x35
#define ABS_MT_POSITION_Y 0x36
#define ABS_MT_TRACKING_ID 0x39
struct uidev { char name[80]; u16 bustype, vendor, product, version; u32 ff; s32 absmax[64], absmin[64], absfuzz[64], absflat[64]; };
static struct uidev ud;

static void emit(int fd, u16 t, u16 c, s32 v)
{
	struct ev e = { 0, 0, t, c, v };

	sys(SYS_write, fd, (long)&e, sizeof e);
}

/* 1 when librehu_touchcal wrote a factory calibration (gt9xx_props is not "1 0 0 0 1 0 1") */
static int calibrated(void)
{
	static const char *const props[] = { "/sys/devices/platform/touch/gt9xx_props",
					     "/sys/devices/soc/soc:touch@/gt9xx_props", 0 };
	char b[96];

	for (int i = 0; props[i]; i++) {
		int fd = op(props[i], O_RDONLY);
		long n;

		if (fd < 0)
			continue;
		n = sys(SYS_read, fd, (long)b, sizeof b - 1);
		sys(SYS_close, fd, 0, 0);
		if (n <= 0)
			return 0;
		b[n] = 0;
		while (n > 0 && (b[n - 1] == '\n' || b[n - 1] == ' '))
			b[--n] = 0;
		return !streq(b, "1 0 0 0 1 0 1");
	}
	return 0;
}

#define RAWX 1024
#define RAWY 600

void start_c(long *sp)
{
	int src, fw, fh, rot = lr_detect_def(0, &src, &fw, &fh);
	int W, H, u = -1, in = -1;
	char path[] = "/dev/input/eventXX", name[64];

	(void)sp;
	logs("touchrot: rotation", rot, src);
	if ((rot != 90 && rot != 270) || fw <= 0 || fh <= 0) {
		logs("touchrot: landscape panel, mtk-tpd left to TWRP", -1, -1);
		sys(SYS_exit, 0, 0, 0);
	}
	/* screen after rotation: W x H landscape */
	W = fw > fh ? fw : fh;
	H = fw > fh ? fh : fw;
	logs("touchrot: screen", W, H);

	/* 1. virtual device first, so that TWRP finds it when it scans /dev/input */
	for (int i = 0; i < 50 && u < 0; i++) {
		u = op("/dev/uinput", O_RDWR);
		if (u < 0)
			u = op("/dev/input/uinput", O_RDWR);
		if (u < 0)
			msleep(100);
	}
	if (u < 0) {
		logs("touchrot: no /dev/uinput", -1, -1);
		sys(SYS_exit, 1, 0, 0);
	}
	sys(SYS_ioctl, u, UI_SET_EVBIT, EV_KEY);
	sys(SYS_ioctl, u, UI_SET_EVBIT, EV_ABS);
	sys(SYS_ioctl, u, UI_SET_EVBIT, EV_SYN);
	sys(SYS_ioctl, u, UI_SET_KEYBIT, BTN_TOUCH);
	sys(SYS_ioctl, u, UI_SET_PROPBIT, 1 /* INPUT_PROP_DIRECT */);
	{
		static const int abs_[] = { ABS_X, ABS_Y, ABS_MT_TOUCH_MAJOR, ABS_MT_POSITION_X, ABS_MT_POSITION_Y,
					    ABS_MT_TRACKING_ID };
		for (int i = 0; i < 6; i++)
			sys(SYS_ioctl, u, UI_SET_ABSBIT, abs_[i]);
	}
	{
		const char *nm = "jac-touch-rot";
		for (int i = 0; nm[i]; i++)
			ud.name[i] = nm[i];
	}
	ud.bustype = 0x19;
	ud.vendor = 0x2be1;
	ud.product = 0x0911;
	ud.version = 1;
	ud.absmax[ABS_X] = ud.absmax[ABS_MT_POSITION_X] = W - 1;
	ud.absmax[ABS_Y] = ud.absmax[ABS_MT_POSITION_Y] = H - 1;
	ud.absmax[ABS_MT_TOUCH_MAJOR] = 255;
	ud.absmax[ABS_MT_TRACKING_ID] = 10;
	sys(SYS_write, u, (long)&ud, sizeof ud);
	if (sys(SYS_ioctl, u, UI_DEV_CREATE, 0) < 0) {
		logs("touchrot: UI_DEV_CREATE failed", -1, -1);
		sys(SYS_exit, 1, 0, 0);
	}

	/* 2. mtk-tpd */
	for (int t = 0; t < 200 && in < 0; t++) {
		for (int i = 0; i < 16 && in < 0; i++) {
			int fd;
			if (i < 10) { path[16] = (char)('0' + i); path[17] = 0; }
			else { path[16] = '1'; path[17] = (char)('0' + i - 10); }
			fd = op(path, O_RDONLY);
			if (fd < 0)
				continue;
			for (int k = 0; k < 64; k++)
				name[k] = 0;
			sys(SYS_ioctl, fd, EVIOCGNAME(63), (long)name);
			if (streq(name, "mtk-tpd"))
				in = fd;
			else
				sys(SYS_close, fd, 0, 0);
		}
		if (in < 0)
			msleep(100);
	}
	if (in < 0) {
		logs("touchrot: mtk-tpd not found", -1, -1);
		sys(SYS_exit, 1, 0, 0);
	}
	sys(SYS_ioctl, in, EVIOCGRAB, 1);
	logs("touchrot: mtk-tpd grabbed, uinput jac-touch-rot", -1, -1);

	/* 3. frames buffered up to SYN_REPORT; one transformed position per SYN_MT_REPORT */
	{
		static struct ev e[64], fr[128];
		int nf = 0, got = 0, cal = calibrated(), down = 0;
		s32 rx = 0, ry = 0;

		logs("touchrot: calibrated", cal, -1);
		for (;;) {
			long n = sys(SYS_read, in, (long)e, sizeof e);

			if (n <= 0) {
				msleep(50);
				continue;
			}
			for (int i = 0; i < (int)(n / (long)sizeof(struct ev)); i++) {
				struct ev *p = &e[i];
				int last = p->type == EV_SYN && p->code == SYN_REPORT;

				if (p->type == EV_ABS && (p->code == ABS_MT_POSITION_X || p->code == ABS_X)) {
					rx = p->value;
					got = 1;
					continue;
				}
				if (p->type == EV_ABS && (p->code == ABS_MT_POSITION_Y || p->code == ABS_Y)) {
					ry = p->value;
					got = 1;
					continue;
				}
				if (p->type == EV_SYN && p->code == SYN_MT_REPORT) {
					if (got && nf < 124) {
						int X, Y;
						if (!down) {
							/* calibration may come after start: read it at each touch down */
							cal = calibrated();
							down = 1;
						}
						if (cal) {
							X = ry;
							Y = H - 1 - rx;
						} else {
							int a = rx < 0 ? 0 : rx > RAWX ? RAWX : rx;
							int b = ry < 0 ? 0 : ry > RAWY ? RAWY : ry;
							X = (RAWX - a) * (W - 1) / RAWX;
							Y = b * (H - 1) / RAWY;
						}
						if (rot == 270) {
							X = W - 1 - X;
							Y = H - 1 - Y;
						}
						if (X >= 0 && X < W && Y >= 0 && Y < H) {
							fr[nf].type = EV_ABS; fr[nf].code = ABS_MT_POSITION_X; fr[nf].value = X; nf++;
							fr[nf].type = EV_ABS; fr[nf].code = ABS_MT_POSITION_Y; fr[nf].value = Y; nf++;
							fr[nf++] = *p;
						}
					} else if (nf < 127) {
						fr[nf++] = *p;	/* empty point: release in the type A protocol */
					}
					got = 0;
					continue;
				}
				if (!last) {
					if (p->type == EV_KEY && p->code == BTN_TOUCH && p->value == 0)
						down = 0;
					if (nf < 127)
						fr[nf++] = *p;
					continue;
				}
				/* end of frame */
				if (nf > 0) {
					for (int k = 0; k < nf; k++)
						emit(u, fr[k].type, fr[k].code, fr[k].value);
					emit(u, EV_SYN, SYN_REPORT, 0);
				}
				nf = 0;
			}
		}
	}
}

__attribute__((naked)) void _start(void) { asm volatile("mov r0, sp\n bl start_c\n mov r7, #1\n svc 0"); }
