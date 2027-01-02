"""Draws every picture of the icon: `python3 tool/app_icon/icon.py`, or just some of them: `... icon.py loading`.

Android's adaptive icon is 108dp wide and launchers show the middle 72dp, cropped to any shape, so the scene is
drawn 18 cells past the icon on every side.
"""
import math, shutil, sys
from pathlib import Path
from pancakes import frame, still
from px import save_loop, save_png
ROOT = Path(__file__).parents[2]
RES = ROOT/'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
FULL, ICON = (-18, -18, 108, 108), (0, 0, 72, 72)
VIEW = dict(zip(('left', 'top', 'w', 'h'), FULL))

def rounded(rows, radius):
    """For Android 7, which has no adaptive icons."""
    n = len(rows); r = radius*n; off = lambda c: max(r-c-.5, c+.5-(n-r), 0)
    return [[(*c, round(255*max(0, min(1, r-math.hypot(off(x), off(y))+.5)))) for x, c in enumerate(row)] for y, row in enumerate(rows)]

def launcher():
    art = frame(still(12, **VIEW)); themed = frame(still(12, **VIEW, flat=True, line=1.5))
    for name, d in DENSITIES.items():
        folder = RES/f'mipmap-{name}'; big, small = round(108*d), round(48*d)
        save_png(folder/'ic_launcher_foreground.png', art.part(*FULL, big, big))
        save_png(folder/'ic_launcher.png', rounded(art.part(*ICON, small, small), .2))
        save_png(folder/'ic_launcher_monochrome.png', [[(255, 255, 255, c[0]) for c in r] for r in themed.part(*FULL, big, big)])

def play():
    save_png(ROOT/'store/play_icon_512.png', frame(still(16)).part(*ICON, 512, 512))    # Play rounds the corners itself

def loading():
    """The loading screen's GIF, and its first frame for Android's launch screen."""
    art = still(16); (ROOT/'assets').mkdir(exist_ok=True); (RES/'drawable-nodpi').mkdir(exist_ok=True)
    save_loop(str(ROOT/'assets/loading.gif'), lambda t: frame(art, t), 24, 80)
    shutil.copy(ROOT/'assets/loading.png', RES/'drawable-nodpi/loading_still.png')

if __name__ == '__main__':
    for job in sys.argv[1:] or ('launcher', 'play', 'loading'): globals()[job]()
