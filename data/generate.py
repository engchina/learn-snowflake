"""さくらコーヒー 合成データ生成スクリプト（標準ライブラリのみ・seed固定で再現可能）

python data/generate.py  ->  data/output/ 以下に CSV / JSON / テキストを出力
"""
import csv, gzip, json, math, os, random
from datetime import date, datetime, timedelta

random.seed(20260101)
OUT = os.path.join(os.path.dirname(__file__), "output")
START, END = date(2025, 1, 1), date(2026, 11, 30)

# ---------------------------------------------------------------- stores
CITIES = [  # (都道府県, 市区, 地域, 緯度, 経度)
    ("東京都", "渋谷区", "関東", 35.659, 139.700), ("東京都", "新宿区", "関東", 35.690, 139.700),
    ("東京都", "千代田区", "関東", 35.681, 139.767), ("東京都", "港区", "関東", 35.658, 139.751),
    ("東京都", "中央区", "関東", 35.671, 139.765), ("東京都", "品川区", "関東", 35.628, 139.739),
    ("東京都", "武蔵野市", "関東", 35.703, 139.580), ("東京都", "立川市", "関東", 35.698, 139.413),
    ("神奈川県", "横浜市西区", "関東", 35.466, 139.622), ("神奈川県", "川崎市川崎区", "関東", 35.531, 139.697),
    ("神奈川県", "鎌倉市", "関東", 35.319, 139.550), ("埼玉県", "さいたま市大宮区", "関東", 35.906, 139.624),
    ("千葉県", "千葉市中央区", "関東", 35.613, 140.113), ("千葉県", "浦安市", "関東", 35.653, 139.902),
    ("大阪府", "大阪市北区", "関西", 34.702, 135.496), ("大阪府", "大阪市中央区", "関西", 34.668, 135.501),
    ("大阪府", "堺市堺区", "関西", 34.573, 135.483), ("京都府", "京都市下京区", "関西", 34.985, 135.758),
    ("京都府", "京都市中京区", "関西", 35.009, 135.766), ("兵庫県", "神戸市中央区", "関西", 34.691, 135.195),
    ("愛知県", "名古屋市中村区", "中部", 35.170, 136.881), ("愛知県", "名古屋市中区", "中部", 35.168, 136.908),
    ("静岡県", "静岡市葵区", "中部", 34.971, 138.389), ("石川県", "金沢市", "中部", 36.578, 136.648),
    ("北海道", "札幌市中央区", "北海道・東北", 43.068, 141.351), ("宮城県", "仙台市青葉区", "北海道・東北", 38.260, 140.882),
    ("福岡県", "福岡市博多区", "九州・沖縄", 33.590, 130.420), ("福岡県", "福岡市中央区", "九州・沖縄", 33.589, 130.394),
    ("熊本県", "熊本市中央区", "九州・沖縄", 32.803, 130.708), ("沖縄県", "那覇市", "九州・沖縄", 26.212, 127.681),
    ("広島県", "広島市中区", "中国・四国", 34.392, 132.459), ("岡山県", "岡山市北区", "中国・四国", 34.666, 133.918),
]
STORE_TYPES = ["駅ナカ", "路面店", "ショッピングモール", "オフィス街"]
TYPE_BOOST = {"駅ナカ": 1.35, "路面店": 1.0, "ショッピングモール": 1.15, "オフィス街": 1.1}
SURNAMES = "佐藤 鈴木 高橋 田中 伊藤 渡辺 山本 中村 小林 加藤 吉田 山田 佐々木 山口 松本 井上 木村 林 斎藤 清水 山崎 森 池田 橋本 阿部 石川 山下 中島 石井 小川 前田 岡田 長谷川 藤田 後藤 近藤 村上 遠藤 青木 坂本".split()
GIVEN = "翔太 蓮 大翔 陽翔 湊 悠真 颯太 樹 大和 結翔 陽菜 結衣 葵 さくら 美咲 凛 結菜 莉子 芽依 美桜 健一 誠 直樹 拓也 和也 恵 智子 裕子 真由美 由美子 翼 光 遥 優 薫".split()
NAMES_STORE = ["渋谷公園通り", "新宿南口", "丸の内", "六本木ヒルズ前", "銀座三丁目", "大崎", "吉祥寺", "立川", "横浜みなとみらい",
               "川崎ラゾーナ", "鎌倉小町通り", "大宮駅", "千葉中央", "舞浜", "梅田", "心斎橋", "堺東", "京都駅", "四条烏丸", "神戸三宮",
               "名古屋駅", "栄", "静岡駅", "金沢香林坊", "札幌大通", "仙台一番町", "博多駅", "天神", "熊本下通", "那覇国際通り", "広島本通", "岡山駅"]

stores = []
for i, (pref, city, region, lat, lon) in enumerate(CITIES, 1):
    stype = random.choice(STORE_TYPES)
    stores.append(dict(
        store_id=f"S{i:03d}", store_name=f"さくらコーヒー {NAMES_STORE[i-1]}店", prefecture=pref, city=city, region=region,
        store_type=stype, open_date=(date(2015, 4, 1) + timedelta(days=random.randint(0, 3300))).isoformat(),
        seats=random.choice([24, 32, 40, 48, 60, 80]), latitude=round(lat + random.uniform(-.01, .01), 5),
        longitude=round(lon + random.uniform(-.01, .01), 5),
        manager_name=random.choice(SURNAMES) + " " + random.choice(GIVEN)))
# ストーリー用：S030 那覇は2025-10-01開店の新店
stores[29]["open_date"] = "2025-10-01"

# ---------------------------------------------------------------- products
P = [  # name, category, price(税抜), cost, temp(H/I/-), seasonal
    ("さくらブレンド", "コーヒー", 380, 70, "H", None), ("アイスコーヒー", "コーヒー", 380, 65, "I", None),
    ("カフェラテ", "コーヒー", 450, 95, "H", None), ("アイスカフェラテ", "コーヒー", 450, 95, "I", None),
    ("カプチーノ", "コーヒー", 450, 90, "H", None), ("エスプレッソ", "コーヒー", 320, 55, "H", None),
    ("キャラメルマキアート", "コーヒー", 520, 120, "H", None), ("コールドブリュー", "コーヒー", 480, 85, "I", None),
    ("抹茶ラテ", "ティー", 500, 115, "H", None), ("アイス抹茶ラテ", "ティー", 500, 115, "I", None),
    ("ほうじ茶ラテ", "ティー", 480, 105, "H", None), ("アールグレイティー", "ティー", 400, 60, "H", None),
    ("ピーチアイスティー", "ティー", 450, 80, "I", None),
    ("さくらラテ", "季節限定", 560, 130, "H", (3, 4)), ("さくらフラッペ", "季節限定", 620, 150, "I", (3, 4)),
    ("マンゴーフラッペ", "季節限定", 620, 160, "I", (6, 8)), ("栗のモンブランラテ", "季節限定", 580, 140, "H", (9, 11)),
    ("ジンジャーホットチョコ", "季節限定", 560, 125, "H", (12, 2)),
    ("ハムチーズサンド", "フード", 480, 180, "-", None), ("たまごサンド", "フード", 450, 160, "-", None),
    ("クロワッサン", "フード", 280, 80, "-", None), ("チーズケーキ", "フード", 480, 150, "-", None),
    ("チョコスコーン", "フード", 320, 90, "-", None), ("抹茶ロールケーキ", "フード", 450, 140, "-", None),
    ("サラダラップ", "フード", 520, 200, "-", None),
    ("さくらブレンド 豆200g", "コーヒー豆", 1400, 520, "-", None), ("エチオピア シングルオリジン 200g", "コーヒー豆", 1800, 700, "-", None),
    ("デカフェ ブレンド 200g", "コーヒー豆", 1500, 560, "-", None),
    ("さくらタンブラー", "グッズ", 2800, 900, "-", None), ("ドリップバッグ 10個入", "グッズ", 1200, 380, "-", None),
]
products = []
for i, (name, cat, price, cost, temp, season) in enumerate(P, 1):
    products.append(dict(product_id=f"P{i:03d}", product_name=name, category=cat, temperature={"H": "HOT", "I": "ICED"}.get(temp, ""),
                         price=price, cost=cost, is_seasonal=season is not None,
                         season_start_month=season[0] if season else "", season_end_month=season[1] if season else ""))

def in_season(p, d):
    if not p["is_seasonal"]:
        return True
    s, e = p["season_start_month"], p["season_end_month"]
    return s <= d.month <= e if s <= e else (d.month >= s or d.month <= e)

# ---------------------------------------------------------------- customers (会員)
customers = []
for i in range(1, 15001):
    signup = START - timedelta(days=900) + timedelta(days=int(random.random() ** 0.8 * 1600))
    birth = date(1950, 1, 1) + timedelta(days=random.randint(0, 365 * 55))
    st = random.choice(stores)
    customers.append(dict(
        customer_id=f"C{i:06d}", last_name=random.choice(SURNAMES), first_name=random.choice(GIVEN),
        gender=random.choice(["女性", "男性", "女性", "男性", "回答しない"]), birth_date=birth.isoformat(),
        email=f"member{i:06d}@example.com", phone=f"090-0000-{i % 10000:04d}", prefecture=st["prefecture"],
        home_store_id=st["store_id"], signup_date=min(signup, END).isoformat(),
        member_rank=random.choices(["ブロンズ", "シルバー", "ゴールド", "プラチナ"], [55, 28, 13, 4])[0],
        marketing_opt_in=random.random() < 0.6))
by_home = {}
for c in customers:
    by_home.setdefault(c["home_store_id"], []).append(c)

# ---------------------------------------------------------------- orders / order_items
HOLIDAYS = {(1, 1), (1, 2), (1, 3), (5, 3), (5, 4), (5, 5), (8, 13), (8, 14), (8, 15), (12, 24), (12, 25)}
HOUR_W = {7: 6, 8: 12, 9: 9, 10: 7, 11: 7, 12: 10, 13: 9, 14: 7, 15: 9, 16: 7, 17: 6, 18: 6, 19: 4, 20: 3, 21: 1}
PAY = ["クレジットカード", "交通系IC", "QRコード決済", "現金", "アプリ残高"]
store_factor = {s["store_id"]: random.uniform(0.7, 1.3) * TYPE_BOOST[s["store_type"]] for s in stores}
store_factor["S012"] *= 0.78  # ストーリー：大宮駅店は接客トラブルで2026年に客数減（後で口コミ分析で判明）

def daily_orders(s, d):
    t = (d - START).days
    trend = 1 + 0.00035 * t  # ゆるやかな成長
    dow = d.weekday()
    week = (1.25 if dow >= 5 else 1.0) if s["store_type"] in ("ショッピングモール", "路面店") else (0.75 if dow >= 5 else 1.1)
    hol = 1.3 if (d.month, d.day) in HOLIDAYS else 1.0
    yearly = 1 + 0.08 * math.sin(2 * math.pi * (d.timetuple().tm_yday - 80) / 365)
    f = store_factor[s["store_id"]]
    if s["store_id"] == "S012" and d >= date(2026, 4, 1):
        f *= 0.8
    lam = 11 * trend * week * hol * yearly * f
    return max(0, int(random.gauss(lam, math.sqrt(lam))))

def pick_products(d):
    hot_w = 1.6 if d.month in (11, 12, 1, 2, 3) else (0.5 if d.month in (6, 7, 8, 9) else 1.0)
    cand, w = [], []
    for p in products:
        if not in_season(p, d):
            continue
        base = {"コーヒー": 10, "ティー": 4, "季節限定": 6, "フード": 4, "コーヒー豆": 0.5, "グッズ": 0.25}[p["category"]]
        if p["temperature"] == "HOT":
            base *= hot_w
        elif p["temperature"] == "ICED":
            base *= 2.0 - hot_w * 0.9
        cand.append(p); w.append(base)
    n_drinks = random.choices([1, 2, 3, 4], [70, 20, 7, 3])[0]
    items = random.choices(cand, w, k=n_drinks)
    if random.random() < 0.35:
        items.append(random.choice([p for p in products if p["category"] == "フード"]))
    return items

orders_by_month, items_by_month = {}, {}
oid = 0
d = START
while d <= END:
    for s in stores:
        if d < date.fromisoformat(s["open_date"]):
            continue
        for _ in range(daily_orders(s, d)):
            oid += 1
            hr = random.choices(list(HOUR_W), list(HOUR_W.values()))[0]
            ts = datetime(d.year, d.month, d.day, hr, random.randint(0, 59), random.randint(0, 59))
            channel = random.choices(["店頭", "モバイルオーダー", "デリバリー"], [72, 22 + (d.year - 2025) * 6, 6])[0]
            member = None
            if random.random() < (0.45 if channel == "店頭" else 0.95):
                pool = by_home.get(s["store_id"]) if random.random() < 0.7 else None
                member = random.choice(pool or customers)
                if member["signup_date"] > d.isoformat():
                    member = None
            lines, total = [], 0
            for ln, p in enumerate(pick_products(d), 1):
                qty = 1 if random.random() < 0.92 else 2
                disc = 50 if (member and random.random() < 0.08) else 0
                total += p["price"] * qty - disc
                lines.append(dict(order_id=f"O{oid:08d}", line_no=ln, product_id=p["product_id"], quantity=qty,
                                  unit_price=p["price"], discount=disc))
            key = d.strftime("%Y%m")
            orders_by_month.setdefault(key, []).append(dict(
                order_id=f"O{oid:08d}", order_ts=ts.isoformat(sep=" "), store_id=s["store_id"],
                customer_id=member["customer_id"] if member else "", channel=channel,
                payment_method=random.choice(PAY) if channel == "店頭" else "クレジットカード",
                total_amount=total))
            items_by_month.setdefault(key, []).extend(lines)
    d += timedelta(days=1)

# ストーリー（第6章）：取込エラー練習用に 2025-03 のファイルへ不正行を3行混入
bad = orders_by_month["202503"]
bad[100]["order_ts"] = "2025-03-32 10:00:00"
bad[200]["total_amount"] = "千二百"
bad[300]["store_id"] = None

# ---------------------------------------------------------------- app events (JSON Lines)
EV = ["app_open", "view_menu", "add_to_cart", "purchase", "coupon_use"]
OS = [("iOS", ["17.6", "18.1", "18.4", "26.0"]), ("Android", ["14", "15", "16"])]
events = []
t0 = datetime(2026, 9, 1)
for i in range(1, 60001):
    c = random.choice(customers)
    os_, vers = random.choice(OS)
    ts = t0 + timedelta(seconds=random.randint(0, 91 * 86400))
    et = random.choices(EV, [30, 30, 18, 15, 7])[0]
    ev = {"event_id": f"E{i:07d}", "event_ts": ts.isoformat() + "+09:00", "event_type": et,
          "user": {"customer_id": c["customer_id"], "member_rank": c["member_rank"]},
          "device": {"os": os_, "os_version": random.choice(vers), "app_version": random.choice(["3.8.0", "3.9.1", "4.0.0", "4.0.2"])}}
    if et in ("view_menu", "add_to_cart"):
        ev["properties"] = {"product_id": random.choice(products)["product_id"], "screen": random.choice(["home", "menu", "recommend"])}
    elif et == "purchase":
        its = random.sample(products, random.randint(1, 3))
        ev["properties"] = {"store_id": random.choice(stores)["store_id"], "pickup": random.choice(["店頭受取", "デリバリー"]),
                            "items": [{"product_id": p["product_id"], "qty": 1, "price": p["price"]} for p in its]}
    elif et == "coupon_use":
        ev["properties"] = {"coupon_code": random.choice(["WELCOME100", "SAKURA2026", "AUTUMN50", "BDAY300"])}
    events.append(ev)
events.sort(key=lambda e: e["event_ts"])

# ---------------------------------------------------------------- reviews (口コミ)
POS = ["{p}がとても美味しかったです。", "店員さんの笑顔が素敵で、気持ちよく過ごせました。", "席が広くて仕事がはかどりました。",
       "モバイルオーダーで待たずに受け取れて便利です。", "{p}の香りが最高。また来ます！", "店内が清潔で落ち着いた雰囲気でした。",
       "季節限定の{p}が期待以上でした。", "Wi-Fiが速くて快適に作業できました。"]
NEG = ["{p}がぬるくて残念でした。", "レジの待ち時間が20分以上かかりました。", "店員さんの対応が冷たく感じました。",
       "モバイルオーダーの商品が用意されておらず、かなり待たされました。", "テーブルが汚れていて気になりました。",
       "{p}の量が前より少なくなった気がします。", "Wi-Fiが頻繁に切れて仕事になりませんでした。", "注文と違う商品が出てきました。"]
NEU = ["{p}は普通でした。", "混雑していましたが、まあまあでした。", "値段相応だと思います。", "駅から近いので便利です。"]
EN = ["The {p} was great and the staff were friendly.", "Long queue at the register, waited almost 20 minutes.",
      "Nice quiet place to work, but the Wi-Fi was slow."]
reviews = []
ships = [c for c in customers]
for i in range(1, 4001):
    s = random.choice(stores)
    dt = START + timedelta(days=random.randint(0, (END - START).days))
    if s["store_id"] == "S012" and dt >= date(2026, 4, 1):
        rating = random.choices([1, 2, 3, 4, 5], [35, 30, 15, 12, 8])[0]  # ストーリー：大宮駅店の評判悪化
    else:
        rating = random.choices([1, 2, 3, 4, 5], [4, 7, 17, 38, 34])[0]
    p = random.choice(products)["product_name"]
    if random.random() < 0.06:
        text = random.choice(EN).format(p=p); lang = "en"
    else:
        pool = POS if rating >= 4 else NEG if rating <= 2 else NEU + POS[:2] + NEG[:2]
        if s["store_id"] == "S012" and rating <= 2:
            pool = NEG[1:4]
        text = "".join(random.sample(pool, k=min(len(pool), random.randint(1, 3)))).format(p=p); lang = "ja"
    reviews.append(dict(review_id=f"R{i:06d}", store_id=s["store_id"], customer_id=random.choice(ships)["customer_id"],
                        review_date=dt.isoformat(), rating=rating, language=lang, review_text=text))
reviews.sort(key=lambda r: r["review_date"])

# ---------------------------------------------------------------- espresso machine telemetry (時系列＋異常)
telemetry = []
machines = [(f"M{si:03d}{k}", s["store_id"]) for si, s in enumerate(stores, 1) for k in "AB"]
BROKEN = {"M007A": datetime(2026, 11, 18, 9), "M021B": datetime(2026, 11, 24, 14)}  # ストーリー：故障予兆
t = datetime(2026, 9, 1)
while t < datetime(2026, 12, 1):
    for mid, sid in machines:
        busy = HOUR_W.get(t.hour, 0)
        temp = random.gauss(93.0, 0.4) if busy else random.gauss(88.0, 0.5)
        pres = random.gauss(9.0, 0.15) if busy else random.gauss(8.6, 0.2)
        err = ""
        if mid in BROKEN and BROKEN[mid] - timedelta(days=3) <= t <= BROKEN[mid] + timedelta(hours=6):
            k = (t - (BROKEN[mid] - timedelta(days=3))).total_seconds() / 3600 / 78
            pres -= 2.8 * k; temp -= 6 * k
            if k > 0.9: err = "E41"
        telemetry.append(dict(machine_id=mid, store_id=sid, reading_ts=t.isoformat(sep=" "), boiler_temp_c=round(temp, 2),
                              pump_pressure_bar=round(pres, 2), shots=int(busy * random.uniform(1.5, 2.5)), error_code=err))
    t += timedelta(hours=1)

# ---------------------------------------------------------------- 社内マニュアル (Cortex Search 用)
MANUALS = {
    "espresso_machine_maintenance.md": """# エスプレッソマシン保守マニュアル
## 日次メンテナンス
- 閉店後にグループヘッドをブラシで清掃し、専用洗剤でバックフラッシュを5回行う。
- スチームワンドは使用ごとに濡れ布巾で拭き、空吹かしを2秒行う。
## 異常時の対応
- ポンプ圧が8.0 bar を下回る状態が30分以上続く場合は、抽出を中止し保守窓口（内線 4410）へ連絡する。
- ボイラー温度が85℃を下回る場合はヒーター故障の可能性がある。エラーコード E41 は「ポンプ圧力低下」を示す。
- 再起動は1回まで。改善しない場合は予備機へ切り替える。
## 定期点検
- 3か月ごとにガスケットとシャワースクリーンを交換する。""",
    "refund_policy.md": """# 返金・交換ポリシー
- 商品に不備（異物混入、注文間違い、温度不良）があった場合は、レシート提示で無料交換または全額返金する。
- モバイルオーダーで受取予定時刻から15分以上お待たせした場合、次回使える100円クーポンをアプリで付与する。
- 返金は購入当日中に限り店頭で受け付ける。クレジットカード決済の場合は取消処理を行う。
- コーヒー豆・グッズは未開封に限り購入後14日以内であれば返品可能。""",
    "membership_program.md": """# さくらメンバーズ 会員規約（抜粋）
- 購入金額100円（税抜）ごとに1ポイントを付与する。ゴールドは1.5倍、プラチナは2倍。
- ランクは過去12か月の購入金額で毎月1日に判定する。ブロンズ: 〜1万円、シルバー: 1万円〜、ゴールド: 3万円〜、プラチナ: 8万円〜。
- 誕生月には300円分のバースデークーポン（BDAY300）を配信する。
- 会員の個人情報（氏名、メールアドレス、電話番号、生年月日）は個人情報保護方針に従い厳重に管理し、分析用途ではマスキングする。""",
    "food_safety.md": """# 衛生管理マニュアル
- 牛乳・オーツミルクは開封後24時間以内に使用し、冷蔵庫は10℃以下を維持する。
- フードは納品後の消費期限を必ず確認し、期限切れ商品は廃棄ログに記録する。
- 手洗いは30秒以上、出勤時・トイレ後・休憩後に必ず実施する。
- アレルギーに関する問い合わせには、アレルゲン一覧表を提示し、推測で回答しない。""",
    "customer_service.md": """# 接客ガイドライン
- お客様の目を見て「いらっしゃいませ」と挨拶する。
- レジ待ちが5人を超えたら、2台目のレジを開ける。モバイルオーダー専用カウンターの担当を必ず1名置く。
- クレームを受けたら、まず謝意を伝え、事実を確認し、店長に報告する。口コミ評価が2以下の場合は48時間以内に店長が改善策を本部へ報告する。
- Wi-Fi の不具合はルーターの再起動を行い、改善しない場合はIT窓口（内線 4200）に連絡する。""",
    "seasonal_menu_2026.md": """# 2026年 季節限定メニュー計画
- 春（3〜4月）: さくらラテ、さくらフラッペ。桜の開花予報に合わせて販促を強化する。
- 夏（6〜8月）: マンゴーフラッペ。気温30℃超えの日はアイス系の仕込みを1.5倍にする。
- 秋（9〜11月）: 栗のモンブランラテ。
- 冬（12〜2月）: ジンジャーホットチョコ。年末年始は来店客が約30%増加するため人員を増強する。""",
}

# ---------------------------------------------------------------- write
def write_csv(path, rows, gz=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    op = gzip.open if gz else open
    with op(path, "wt", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader(); w.writerows(rows)

write_csv(f"{OUT}/master/stores.csv", stores)
write_csv(f"{OUT}/master/products.csv", products)
write_csv(f"{OUT}/master/customers.csv", customers)
for k in sorted(orders_by_month):
    write_csv(f"{OUT}/sales/orders/orders_{k}.csv.gz", orders_by_month[k], gz=True)
    write_csv(f"{OUT}/sales/order_items/order_items_{k}.csv.gz", items_by_month[k], gz=True)
os.makedirs(f"{OUT}/app_events", exist_ok=True)
with gzip.open(f"{OUT}/app_events/app_events.json.gz", "wt", encoding="utf-8") as f:
    for e in events:
        f.write(json.dumps(e, ensure_ascii=False) + "\n")
write_csv(f"{OUT}/reviews/reviews.csv", reviews)
write_csv(f"{OUT}/telemetry/machine_telemetry.csv.gz", telemetry, gz=True)
os.makedirs(f"{OUT}/manuals", exist_ok=True)
for name, body in MANUALS.items():
    with open(f"{OUT}/manuals/{name}", "w", encoding="utf-8") as f:
        f.write(body + "\n")

# ---------------------------------------------------------------- customer_changes（第31章：会員システムから毎日届く変更分）
# 既存データの乱数列を変えないよう、別の Random を使う
rc = random.Random(20261201)
RANKS = ["ブロンズ", "シルバー", "ゴールド", "プラチナ"]
pref_of = {s["store_id"]: s["prefecture"] for s in stores}
state = {c["customer_id"]: dict(member_rank=c["member_rank"], home_store_id=c["home_store_id"],
                                prefecture=c["prefecture"], marketing_opt_in=c["marketing_opt_in"]) for c in customers}
next_new, deleted = 15001, set()

def chg(cid, kind, d, hour=None):
    ts = datetime(d.year, d.month, d.day, hour if hour is not None else rc.randint(7, 21), rc.randint(0, 59), rc.randint(0, 59))
    return dict(customer_id=cid, change_type=kind, **state[cid], changed_at=ts.isoformat(sep=" "))

def pick():
    while True:
        cid = rc.choice(list(state))
        if cid not in deleted and cid != "C000002":
            return cid

for d, (n_rank, n_move, n_opt, n_new, n_del, n_noop) in {
        date(2026, 12, 1): (30, 8, 5, 10, 3, 0), date(2026, 12, 2): (20, 6, 4, 8, 2, 3), date(2026, 12, 3): (15, 5, 3, 6, 2, 0)}.items():
    rows = []
    for _ in range(n_rank):
        cid = pick(); r = RANKS.index(state[cid]["member_rank"])
        state[cid]["member_rank"] = RANKS[min(r + 1, 3) if r < 3 and rc.random() < 0.8 else max(r - 1, 0)]
        rows.append(chg(cid, "UPDATE", d))
    for _ in range(n_move):
        cid = pick(); st = rc.choice(stores)["store_id"]
        state[cid].update(home_store_id=st, prefecture=pref_of[st]); rows.append(chg(cid, "UPDATE", d))
    for _ in range(n_opt):
        cid = pick(); state[cid]["marketing_opt_in"] = not state[cid]["marketing_opt_in"]; rows.append(chg(cid, "UPDATE", d))
    for _ in range(n_noop):  # アプリで「保存」を押しただけ（値は変わらない）
        rows.append(chg(pick(), "UPDATE", d))
    for _ in range(n_new):
        cid = f"C{next_new:06d}"; next_new += 1; st = rc.choice(stores)["store_id"]
        state[cid] = dict(member_rank="ブロンズ", home_store_id=st, prefecture=pref_of[st], marketing_opt_in=rc.random() < 0.6)
        rows.append(chg(cid, "INSERT", d))
    for _ in range(n_del):
        cid = pick(); deleted.add(cid); rows.append(chg(cid, "DELETE", d))
    if d.day == 1:  # ストーリー用：C000002 がプラチナに昇格。同じ日に2回変更された会員も1人入れる
        state["C000002"]["member_rank"] = "プラチナ"; rows.append(chg("C000002", "UPDATE", d, 10))
        cid = pick(); state[cid]["member_rank"] = "シルバー"; rows.append(chg(cid, "UPDATE", d, 9))
        state[cid]["marketing_opt_in"] = not state[cid]["marketing_opt_in"]; rows.append(chg(cid, "UPDATE", d, 18))
    if d.day == 3:  # C000002 が引っ越して、よく行く店が変わる。12/1 に入会した C015001 はシルバーに昇格
        state["C000002"].update(home_store_id="S001", prefecture=pref_of["S001"]); rows.append(chg("C000002", "UPDATE", d, 11))
        state["C015001"]["member_rank"] = "シルバー"; rows.append(chg("C015001", "UPDATE", d, 15))
    rows.sort(key=lambda r: r["changed_at"])
    write_csv(f"{OUT}/master/customer_changes/customer_changes_{d:%Y%m%d}.csv", rows)

if __name__ == "__main__":
    n_items = sum(len(v) for v in items_by_month.values())
    assert oid > 100000 and n_items > oid, (oid, n_items)
    assert len({c["customer_id"] for c in customers}) == len(customers)
    print(f"stores={len(stores)} products={len(products)} customers={len(customers)} orders={oid} items={n_items} "
          f"events={len(events)} reviews={len(reviews)} telemetry={len(telemetry)}")
