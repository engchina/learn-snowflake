-- =========================================================
-- 第42章 AI 関数をたくさんの行にかける：重複を除く・複数ラベル分類・抽出・AI で JOIN・まとめて要約
-- =========================================================
USE ROLE SYSADMIN;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.ANALYTICS;

-- ① AI にかける前に：同じ文章が何件ある？（AI 関数は、同じ文章でも1行ずつ料金がかかる）
SELECT COUNT(*)                    AS REVIEWS,
       COUNT(DISTINCT REVIEW_TEXT) AS DISTINCT_TEXTS,
       ROUND(100 * (1 - COUNT(DISTINCT REVIEW_TEXT) / COUNT(*)), 1) AS SAVED_PCT
FROM SAKURA_COFFEE.RAW.REVIEWS
WHERE REVIEW_DATE >= '2026-11-01';

-- ② 複数ラベルの分類：ラベルに説明を付け、1つの口コミに複数の話題を付ける
--    重複を除いた文章だけを AI にかけて、結果を保存する
CREATE OR REPLACE TABLE REVIEW_LABELS AS
SELECT REVIEW_TEXT,
       AI_CLASSIFY(
         REVIEW_TEXT,
         [{'label': '接客',       'description': 'スタッフの態度・対応・言葉づかい'},
          {'label': '待ち時間',   'description': 'レジや受け取りまでの待ち、モバイルオーダーの遅れ'},
          {'label': '味',         'description': '飲み物や食べ物の味・温度・品質'},
          {'label': '価格',       'description': '値段・お得感・ポイント'},
          {'label': '店内の環境', 'description': '席・清潔さ・静かさ・Wi-Fi・電源'},
          {'label': 'メニュー',   'description': '商品の種類・新商品・季節限定'}],
         {'task_description': 'カフェの口コミが、どの話題について書かれているかを選ぶ',
          'output_mode': 'multi'}
       ):labels AS LABELS
FROM (SELECT DISTINCT REVIEW_TEXT
      FROM SAKURA_COFFEE.RAW.REVIEWS
      WHERE REVIEW_DATE >= '2026-11-01');

--    口コミの表に JOIN して戻し、話題ごとに件数と星の平均を見る
SELECT l.VALUE::STRING AS LABEL, COUNT(*) AS REVIEWS, ROUND(AVG(r.RATING), 2) AS AVG_RATING
FROM SAKURA_COFFEE.RAW.REVIEWS r
JOIN REVIEW_LABELS rl ON rl.REVIEW_TEXT = r.REVIEW_TEXT,
     LATERAL FLATTEN(rl.LABELS) l
WHERE r.REVIEW_DATE >= '2026-11-01'
GROUP BY 1
ORDER BY AVG_RATING;

-- ③ AI_EXTRACT：文章から、決めた項目の値を抜き出す
SELECT REVIEW_TEXT,
       AI_EXTRACT(
         text           => REVIEW_TEXT,
         responseFormat => {'item': '話題にしている商品名は？', 'good_point': 'よかった点は？', 'bad_point': '悪かった点は？'}
       ):response AS EXTRACTED
FROM (SELECT DISTINCT REVIEW_TEXT
      FROM SAKURA_COFFEE.RAW.REVIEWS
      WHERE REVIEW_DATE >= '2026-11-01' AND LANGUAGE = 'ja')
ORDER BY REVIEW_TEXT
LIMIT 10;

-- ④ AI_FILTER で JOIN する：「この対策で、この不満は解決できる？」を AI に判定させる
CREATE OR REPLACE TEMPORARY TABLE ACTIONS (ACTION_ID STRING, ACTION STRING) AS
SELECT * FROM VALUES
  ('A1', 'ピーク時間帯にレジのスタッフを1人増やす'),
  ('A2', 'モバイルオーダーの受け取り棚を作り、できた商品から並べる'),
  ('A3', '接客の研修を行い、笑顔とお声がけを徹底する'),
  ('A4', 'Wi-Fi のルーターを新しくする');

SELECT a.ACTION_ID, a.ACTION, COUNT(*) AS COMPLAINTS_SOLVED
FROM (SELECT DISTINCT REVIEW_TEXT
      FROM SAKURA_COFFEE.RAW.REVIEWS
      WHERE STORE_ID = 'S012' AND RATING <= 2 AND REVIEW_DATE >= '2026-07-01') r
JOIN ACTIONS a
  ON AI_FILTER(PROMPT('次の対策を行えば、この口コミの不満は解決しますか？\n対策：{0}\n口コミ：{1}', a.ACTION, r.REVIEW_TEXT))
GROUP BY 1, 2
ORDER BY COMPLAINTS_SOLVED DESC;

-- ⑤ AI_SUMMARIZE_AGG：グループごとに、たくさんの口コミを1つの要約にまとめる
SELECT s.STORE_NAME,
       COUNT(*)                            AS REVIEWS,
       ROUND(AVG(r.RATING), 2)             AS AVG_RATING,
       AI_SUMMARIZE_AGG(r.REVIEW_TEXT)     AS SUMMARY
FROM SAKURA_COFFEE.RAW.REVIEWS r
JOIN SAKURA_COFFEE.RAW.STORES s ON s.STORE_ID = r.STORE_ID
WHERE r.REVIEW_DATE >= '2026-10-01' AND r.STORE_ID IN ('S001', 'S007', 'S012')
GROUP BY 1
ORDER BY AVG_RATING;
