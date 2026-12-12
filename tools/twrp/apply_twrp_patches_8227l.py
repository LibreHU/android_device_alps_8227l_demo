#!/usr/bin/env python3
"""
apply_twrp_patches_8227l.py - TWRP 9.0 (omni twrp-9.0) source patches for the Jancar JCAC10003 (AC8227L)

Taken from the UJC201 / AC8257 TWRP (android_device_alps_ac8257_demo, branch twrp, tools/apply_twrp_patches.py,
copied in tools/twrp/ujc201/), keeping what is not specific to the UJC201:

  1. data.cpp: tw_cpu_temp shows the text of TW_CUSTOM_CPU_TEMP_PATH as is when it contains "CPU" (status line
     written by /sbin/jacfix: CPU temperature + MCU state). TWRP 9.0 has its own code after the value (the next
     variable, not "return -1"), so the anchor differs from the UJC201 one (android-12.1).
  2. Theme landscape_mdpi/ui.xml (1024 x 600): header "%tw_cpu_temp%" instead of "CPU: %tw_cpu_temp% °C".
  3. gui/pages.cpp: windows drawn over every page (/tmp/twpopup, written by jacfix: steering wheel key, wheelkeys
     prompt) and the clock set from the MCU (/tmp/mcu_time, local time, mktime() in the TWRP time zone). Files read
     whole (jac_read_all): TWFunc::read_file(string&) of TWRP 9.0 reads one word only.
  4. gui/ (objects.hpp, pages.hpp, pages.cpp): key navigation (steering wheel / front keys through jacfix, USB
     keyboard): frame on the active element, arrows / VOL+ VOL- / OK (tools/twrp/ujc201/keynav/keynav.inc).
  5. Theme (tools/twrp/jac8227l_theme.py, like ujc201_theme.py): Advanced entries (vehicle / MCU dashboard, MCU info,
     keys learn / show, USB host / PC mode), dashboard page "jac_vehicle", right side of the status bar
     (%property.jac.car%), texts in the 19 languages of the image (gui/theme/common/languages).

Not taken: BCB on "para" (the AC8227L LK reads MISC), raw images of another size than the partition (boot 10 / 32
MiB of the AC8257; BOOTIMG is 16 MiB here, no resize), Power info (no input voltage probe known on this board).

Usage: apply_twrp_patches_8227l.py <workspace>/bootable/recovery   (idempotent)
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'ujc201'))
import apply_twrp_patches as u  # noqa: E402
sys.path.insert(0, HERE)
import jac8227l_theme  # noqa: E402

DATA_OLD_90 = '''		value = TWFunc::to_string(convert_temp);
		return 0;
	}
	else if (varName == "tw_battery")'''
DATA_NEW_90 = '''#ifdef TW_CUSTOM_CPU_TEMP_PATH
		{
			/* JAC8227L-statustext : ready-made line (written by jacfix). Whole file: TWFunc::read_file(string&) of
			 * TWRP 9.0 reads one word ("file >> results": "CPU:" only), TWRP 12.1 reads the lines. */
			std::ifstream f(EXPAND(TW_CUSTOM_CPU_TEMP_PATH));
			string txt((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
			if (f.is_open() && txt.find("CPU") != string::npos) {
				while (!txt.empty() && (txt[txt.size() - 1] == '\\n' || txt[txt.size() - 1] == '\\r'))
					txt.erase(txt.size() - 1);
				value = txt;
				return 0;
			}
		}
#endif
		value = TWFunc::to_string(convert_temp);
		return 0;
	}
	else if (varName == "tw_battery")'''
# The UJC201 popup / MCU clock code reads /tmp/twpopup and /tmp/mcu_time with TWFunc::read_file(string&), which
# reads the whole file in TWRP 12.1 but one word in TWRP 9.0 ("file >> results"): "K" instead of the popup line,
# "2024-05-07" instead of the date and time (the clock was never set). Here: a reader of the whole file.
READ_ALL = """#include <fstream>
#include <iterator>
/* JAC8227L-readall : whole file (the string variant of TWFunc::read_file in TWRP 9.0 stops at the first blank) */
static int jac_read_all(const std::string& fn, std::string& results)
{
	std::ifstream file(fn.c_str());
	if (!file.is_open())
		return -1;
	results.assign((std::istreambuf_iterator<char>(file)), std::istreambuf_iterator<char>());
	return 0;
}
"""
PAGES_RENDER_NEW_90 = u.PAGES_RENDER_NEW.replace('#include <math.h>\n', '#include <math.h>\n' + READ_ALL, 1) \
    .replace('TWFunc::read_file(', 'jac_read_all(')
assert 'jac_read_all("/tmp/mcu_time"' in PAGES_RENDER_NEW_90 and 'jac_read_all("/tmp/twpopup"' in PAGES_RENDER_NEW_90
UI_OLD = '<text>{@cpu_temp=CPU: %tw_cpu_temp% °C}</text>'
UI_NEW = '<text>%tw_cpu_temp%</text>'


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    root = sys.argv[1]
    j = lambda p: os.path.join(root, p)
    u.patch(j('data.cpp'), DATA_OLD_90, DATA_NEW_90, 'JAC8227L-statustext')
    u.patch(j('gui/theme/landscape_mdpi/ui.xml'), UI_OLD, UI_NEW, UI_NEW, count=1)
    u.patch(j('gui/pages.cpp'), u.PAGES_RENDER_OLD, PAGES_RENDER_NEW_90, 'UJC201-popup')
    u.patch(j('gui/pages.cpp'), u.PAGES_UPDATE_OLD, u.PAGES_UPDATE_NEW, 'UJC201 : fenetre apparue')
    u.keynav(root)
    la, ui = j('gui/theme/common/landscape.xml'), j('gui/theme/landscape_mdpi/ui.xml')
    l2, u2, msg = jac8227l_theme.apply(open(la, encoding='utf-8').read(), open(ui, encoding='utf-8').read())
    open(la, 'w', encoding='utf-8').write(l2)
    open(ui, 'w', encoding='utf-8').write(u2)
    print('theme:', ', '.join(msg))
    print('languages:', ' '.join(jac8227l_theme.languages(j('gui/theme/common/languages'))))


if __name__ == '__main__':
    main()
