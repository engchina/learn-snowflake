"""第49章の納品書（スキャンした PDF の想定）を作る。python data/make_documents.py"""
import os
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(__file__), "output", "documents")
FONT = "C:/Windows/Fonts/YuGothM.ttc"  # ponytail: Windows の游ゴシック前提。ほかの OS ではフォントのパスを変える
W, H = 1240, 1754  # A4・150dpi


def f(size):
    return ImageFont.truetype(FONT, size)


def yen(n):
    return f"{n:,}"


def table(d, x, y, cols, rows, widths, right):
    """罫線つきの表。right は右寄せにする列の番号"""
    h = 52
    for r, row in enumerate([cols] + rows):
        cx = x
        for c, (v, w) in enumerate(zip(row, widths)):
            d.rectangle([cx, y + r * h, cx + w, y + (r + 1) * h], outline="black", width=2,
                        fill="#e8e8e8" if r == 0 else None)
            tw = d.textlength(str(v), font=f(26))
            tx = cx + w - tw - 14 if (r > 0 and c in right) else cx + 14
            d.text((tx, y + r * h + 10), str(v), font=f(26), fill="black")
            cx += w
    return y + (len(rows) + 1) * h


def yamanoue(no, date, store, items):
    im = Image.new("RGB", (W, H), "white"); d = ImageDraw.Draw(im)
    d.text((W // 2, 110), "納 品 書", font=f(64), fill="black", anchor="mm")
    d.text((860, 190), f"No. {no}", font=f(28), fill="black")
    d.text((860, 230), f"納品日 {date}", font=f(28), fill="black")
    d.text((100, 300), f"{store} 御中", font=f(36), fill="black")
    d.line([100, 350, 640, 350], fill="black", width=2)
    d.text((100, 380), "下記のとおり納品いたします。", font=f(26), fill="black")
    for i, t in enumerate(["山の上珈琲焙煎所", "長野県松本市梓川 1-2-3", "TEL 0263-00-0000"]):
        d.text((800, 300 + i * 40), t, font=f(30 if i == 0 else 24), fill="black")
    rows = [[n, q, yen(p), yen(q * p)] for n, q, p in items]
    y = table(d, 100, 480, ["品名", "数量(kg)", "単価(円/kg)", "金額(円)"], rows, [480, 160, 200, 200], {1, 2, 3})
    sub = sum(q * p for _, q, p in items); tax = sub * 8 // 100
    for i, (k, v) in enumerate([("小計", sub), ("消費税（8%）", tax), ("合計", sub + tax)]):
        d.rectangle([580, y + 30 + i * 52, 1140, y + 82 + i * 52], outline="black", width=2)
        d.text((594, y + 40 + i * 52), k, font=f(26), fill="black")
        d.text((1126, y + 40 + i * 52), yen(v), font=f(26), fill="black", anchor="ra")
    d.text((100, y + 260), "※ コーヒー豆は、焙煎後3日以内にお届けしています。", font=f(22), fill="black")
    return im


def blueharbor(no, date, store, items, printed_total=None):
    im = Image.new("RGB", (W, H), "white"); d = ImageDraw.Draw(im)
    d.rectangle([80, 80, 1160, 180], fill="#1f3b63")
    d.text((110, 105), "Blue Harbor Roasters 株式会社", font=f(40), fill="white")
    d.text((1130, 145), "納品明細書", font=f(30), fill="white", anchor="rs")
    for i, (k, v) in enumerate([("伝票番号", no), ("納品日", date), ("お届け先", store)]):
        d.text((100, 230 + i * 50), k, font=f(26), fill="#555555")
        d.text((260, 230 + i * 50), v, font=f(28), fill="black")
    d.text((800, 230), "横浜市中区海岸通 4-5-6", font=f(22), fill="black")
    d.text((800, 265), "担当：港", font=f(22), fill="black")
    rows = [[i + 1, c, n, yen(p), q, yen(q * p)] for i, (c, n, p, q) in enumerate(items)]
    y = table(d, 100, 420, ["No", "商品コード", "商品名", "単価", "数量(kg)", "金額"], rows,
              [70, 170, 380, 140, 130, 150], {3, 4, 5})
    sub = sum(q * p for _, _, p, q in items); tax = sub * 8 // 100
    total = printed_total or sub + tax
    for i, (k, v) in enumerate([("税抜合計", sub), ("消費税等（8%）", tax), ("税込合計", total)]):
        d.text((700, y + 40 + i * 48), k, font=f(26), fill="black")
        d.text((1140, y + 40 + i * 48), f"¥{yen(v)}", font=f(26), fill="black", anchor="ra")
    d.line([700, y + 182, 1140, y + 182], fill="black", width=2)
    d.text((100, y + 240), "備考：お支払いは月末締め・翌月末払いでお願いいたします。", font=f(22), fill="black")
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    docs = {
        "yamanoue_YM-2611-031.pdf": yamanoue("YM-2611-031", "2026年11月28日", "さくらコーヒー 渋谷公園通り店",
                                             [("エチオピア イルガチェフェ", 12, 3200), ("ブラジル サントス", 20, 1900),
                                              ("コロンビア スプレモ", 8, 2400)]),
        "yamanoue_YM-2611-047.pdf": yamanoue("YM-2611-047", "2026年11月30日", "さくらコーヒー 大宮駅店",
                                             [("ブラジル サントス", 15, 1900), ("グアテマラ アンティグア", 10, 2600),
                                              ("デカフェ コロンビア", 5, 2800)]),
        "blueharbor_BH-0457.pdf": blueharbor("BH-0457", "2026/11/29", "さくらコーヒー 横浜みなとみらい店",
                                             [("BH-101", "ブレンド用ベース豆", 1750, 25), ("BH-205", "ケニア AA", 3400, 6)]),
        # 合計の印字ミス（正しくは 65,340）。第49章で、明細と合計の食い違いを見つける
        "blueharbor_BH-0462.pdf": blueharbor("BH-0462", "2026/11/30", "さくらコーヒー 六本木ヒルズ前店",
                                             [("BH-101", "ブレンド用ベース豆", 1750, 18),
                                              ("BH-310", "インドネシア マンデリン", 2900, 10)], printed_total=66340),
    }
    for name, im in docs.items():
        im.convert("1").save(os.path.join(OUT, name), "PDF", resolution=150)  # 白黒のスキャンの想定
        print(name)
