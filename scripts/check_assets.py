#!/usr/bin/env python3
"""资源自检：8 张状态图都在、带透明通道、四角透明、主体不透明占比合理。退出码 0=全过。"""
import sys, os
from PIL import Image
STATES = ["morning", "lunch", "sleepy", "revive", "countdown", "offwork", "overtime", "slacking"]
root = os.path.join(os.path.dirname(__file__), "..", "Resources")
fails = 0
for s in STATES:
    p = os.path.join(root, f"pet_{s}.png")
    try:
        im = Image.open(p)
        assert im.mode == "RGBA", f"mode={im.mode}"
        assert max(im.size) <= 1024 and min(im.size) >= 128, f"size={im.size}"
        A = im.getchannel("A")
        w, h = im.size
        for c in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
            assert A.getpixel(c) == 0, f"corner {c} not transparent"
        opaque = sum(1 for v in A.tobytes() if v > 200) / (w * h)
        assert 0.15 < opaque < 0.8, f"opaque ratio {opaque:.2f}"
        print(f"PASS pet_{s}.png {im.size} opaque={opaque:.2f}")
    except Exception as e:
        fails += 1
        print(f"FAIL pet_{s}.png {e}")
print(f"{len(STATES) - fails} passed, {fails} failed")
sys.exit(1 if fails else 0)
