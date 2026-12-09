#!/usr/bin/env python3
"""把即梦生成的白底图抠成透明 PNG：从四边泛洪填充近白背景，角色有深色描边所以内部白色（工牌）不受影响。
用法: cutout.py 输入.png 输出.png [最大边=512]"""
import sys
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

def cutout(src, dst, max_side=512, white=232):
    im = Image.open(src).convert("RGB")
    b = max(4, im.width // 128)  # 即梦图边缘有 1-2px 彩色细边，先裁掉
    im = im.crop((b, b, im.width - b, im.height - b))
    a = np.asarray(im).astype(np.int16)
    near_white = (a.min(axis=2) >= white)
    m = Image.fromarray(np.where(near_white, 255, 0).astype(np.uint8), "L").copy()  # Pillow 12 fromarray 共享内存，不 copy 泛洪无效
    w, h = m.size
    step = 8
    for x in range(0, w, step):
        for y in (0, h - 1):
            if m.getpixel((x, y)) == 255: ImageDraw.floodfill(m, (x, y), 128)
    for y in range(0, h, step):
        for x in (0, w - 1):
            if m.getpixel((x, y)) == 255: ImageDraw.floodfill(m, (x, y), 128)
    bg = np.asarray(m) == 128
    # 背景外沿 2px 过渡带：按"有多不白"给半透明，去白边
    grown = np.asarray(Image.fromarray((bg * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    fringe = grown & ~bg
    darkness = (255 - a.min(axis=2)).clip(0, 255)
    alpha = np.full((h, w), 255, np.int16)
    alpha[bg] = 0
    alpha[fringe] = np.minimum(255, darkness[fringe] * 3)
    rgba = np.dstack([a, alpha]).astype(np.uint8)
    out = Image.fromarray(rgba, "RGBA")
    bbox = out.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    out = out.crop(bbox)
    pad = int(max(out.size) * 0.04)
    canvas = Image.new("RGBA", (out.width + 2 * pad, out.height + 2 * pad), (0, 0, 0, 0))
    canvas.paste(out, (pad, pad))
    canvas.thumbnail((max_side, max_side), Image.LANCZOS)
    canvas.save(dst)
    return canvas.size

if __name__ == "__main__":
    print(sys.argv[2], cutout(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 512))
