"""ブラウザ注入用 JS を作る。usage: js.py course/sql/chNN.sql [選択開始文字列 選択終了文字列]
出力：tools/rects.js のヘルパー定義 ＋ __SQL("...") ＋（任意）__SEL(...)"""
import json, sys, pathlib
root = pathlib.Path(__file__).parent
helpers = (root / "rects.js").read_text(encoding="utf-8")
sql = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
out = helpers + "\n__SQL(" + json.dumps(sql, ensure_ascii=True) + ");"
if len(sys.argv) == 4:
    out += f" __SEL({json.dumps(sys.argv[2], ensure_ascii=True)}, {json.dumps(sys.argv[3], ensure_ascii=True)})"
sys.stdout.reconfigure(encoding="utf-8")
print(out)
