"""スクリーンショットにハイライト（赤枠・番号バッジ・吹き出し・周囲の減光）を描く。

usage: python tools/annotate.py spec.json
spec = [{"src": "raw.png", "out": "course/images/ch01/01.png", "vw": 1280,
         "dim": true, "crop": [x, y, w, h],            # crop は任意（CSS px）
         "marks": [{"rect": [x, y, w, h], "n": 1, "label": "ここをクリック", "side": "right"}]}]
rect / crop は CSS ピクセル（getBoundingClientRect の値）。画像倍率は自動計算。
"""
import json, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

RED = (232, 32, 42, 255)
SS = 3  # supersampling 倍率（アンチエイリアス用）
FONT = "C:/Windows/Fonts/NotoSansJP-Bold.ttf"


def render(spec):
    im = Image.open(spec["src"]).convert("RGBA")
    W, H = im.size
    s = W / spec.get("vw", 1280)
    k = s * SS
    pad = 4
    # 0) 個人情報などをモザイク処理（"masks": [[x, y, w, h], ...]  CSS px）
    for x, y, w, h in spec.get("masks", []):
        bx = (int(x * s), int(y * s), int((x + w) * s), int((y + h) * s))
        reg = im.crop(bx)
        reg = reg.resize((max(1, reg.width // 12), max(1, reg.height // 12)), Image.BILINEAR).resize(reg.size, Image.NEAREST)
        im.paste(reg.filter(ImageFilter.GaussianBlur(2)), bx[:2])
    # 0b) ブラウザ拡張の表示などを背景色で塗りつぶす（"fills": [[x, y, w, h], ...]  CSS px、各行を矩形の左外側の色で塗る）
    for x, y, w, h in spec.get("fills", []):
        d = ImageDraw.Draw(im)
        for yy in range(int(y * s), min(H, int((y + h) * s) + 1)):
            d.line((int(x * s), yy, int((x + w) * s), yy), fill=im.getpixel((max(0, int((x - 4) * s)), yy)))
    marks = spec.get("marks", [])

    def box(m):
        x, y, w, h = m["rect"]
        p = m.get("pad", pad)
        return [(x - p) * k, (y - p) * k, (x + w + p) * k, (y + h + p) * k]

    # 1) 減光レイヤー（ハイライト部分だけ明るく残す）
    if spec.get("dim", True) and marks:
        mask = Image.new("L", (W * SS, H * SS), 110)
        md = ImageDraw.Draw(mask)
        for m in marks:
            md.rounded_rectangle(box(m), radius=8 * k, fill=0)
        mask = mask.resize((W, H), Image.LANCZOS)
        shade = Image.new("RGBA", (W, H), (15, 23, 42, 0))
        shade.putalpha(mask)
        im = Image.alpha_composite(im, shade)

    # 2) 枠・バッジ・吹き出し（高解像度で描いて縮小）
    layer = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    font_n = ImageFont.truetype(FONT, int(15 * k))
    font_l = ImageFont.truetype(FONT, int(14 * k))
    # 枠 → 吹き出し → バッジ の順に描く（吹き出しが他の枠に隠れないように）
    for m in marks:
        if m.get("mask"):
            continue
        d.rounded_rectangle(box(m), radius=8 * k, outline=RED, width=int(3 * k))
    for m in marks:
        if not m.get("label"):
            continue
        b = box(m)
        tw = d.textlength(m["label"], font=font_l)
        bw, bh = tw + 20 * k, 30 * k
        side = m.get("side", "right")
        gap = 14 * k
        cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
        if side == "right":
            lx, ly = b[2] + gap, cy - bh / 2
        elif side == "left":
            lx, ly = b[0] - gap - bw, cy - bh / 2
        elif side == "top":
            lx, ly = cx - bw / 2, b[1] - gap - bh
        else:
            lx, ly = cx - bw / 2, b[3] + gap
        lx += m.get("dx", 0) * k
        ly += m.get("dy", 0) * k
        lx = min(max(lx, 4 * k), W * SS - bw - 4 * k)
        ly = min(max(ly, 4 * k), H * SS - bh - 4 * k)
        sh = Image.new("RGBA", layer.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).rounded_rectangle([lx + 2 * k, ly + 3 * k, lx + bw + 2 * k, ly + bh + 3 * k], radius=6 * k, fill=(0, 0, 0, 70))
        layer = Image.alpha_composite(layer, sh.filter(ImageFilter.GaussianBlur(4 * k)))
        d = ImageDraw.Draw(layer)
        d.rounded_rectangle([lx, ly, lx + bw, ly + bh], radius=6 * k, fill=RED)
        d.text((lx + 10 * k, ly + bh / 2), m["label"], font=font_l, fill="white", anchor="lm")
    for m in marks:
        if m.get("n") is None:
            continue
        b = box(m)
        r = 13 * k
        bx, by = b[0], b[1]
        d.ellipse([bx - r, by - r, bx + r, by + r], fill=RED, outline="white", width=int(2 * k))
        d.text((bx, by), str(m["n"]), font=font_n, fill="white", anchor="mm")
    layer = layer.resize((W, H), Image.LANCZOS)
    im = Image.alpha_composite(im, layer)

    if spec.get("crop"):
        x, y, w, h = spec["crop"]
        im = im.crop((int(x * s), int(y * s), int((x + w) * s), int((y + h) * s)))
    im.convert("RGB").save(spec["out"], optimize=True)


if __name__ == "__main__":
    import os
    for sp in json.load(open(sys.argv[1], encoding="utf-8")):
        os.makedirs(os.path.dirname(sp["out"]), exist_ok=True)
        render(sp)
        print("wrote", sp["out"])
