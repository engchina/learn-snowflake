-- =========================================================
-- 第23章 Cortex AI 関数で口コミを分析する
-- ⚠️ ③ 以降の AI 関数はトライアルアカウントでは使えない（"not available for trial accounts" エラー）。有料アカウントで実行する
-- =========================================================
USE ROLE SYSADMIN;
USE SECONDARY ROLES ALL;
USE WAREHOUSE SAKURA_WH;
USE SCHEMA SAKURA_COFFEE.RAW;

-- ① 口コミをロード（reviews.csv を第6章と同じ手順で @SALES_STAGE/reviews/ にアップロードしておく）
CREATE OR REPLACE TABLE REVIEWS (
  REVIEW_ID    VARCHAR(7)  COMMENT '口コミID',
  STORE_ID     VARCHAR(4)  COMMENT '店舗ID',
  CUSTOMER_ID  VARCHAR(7)  COMMENT '会員ID',
  REVIEW_DATE  DATE        COMMENT '投稿日',
  RATING       NUMBER(1)   COMMENT '星の数（1〜5）',
  LANGUAGE     VARCHAR(2)  COMMENT '言語（ja / en）',
  REVIEW_TEXT  VARCHAR     COMMENT '口コミ本文'
) COMMENT = 'アプリに投稿された口コミ';

COPY INTO REVIEWS
FROM @SALES_STAGE/reviews/
FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"' COMPRESSION = AUTO);

-- ② まずは数字で見る：大宮駅店の星の平均は、いつから下がった？
SELECT DATE_TRUNC('quarter', REVIEW_DATE)                     AS "四半期",
       ROUND(AVG(IFF(STORE_ID = 'S012', RATING, NULL)), 2)     AS "大宮駅店",
       ROUND(AVG(IFF(STORE_ID <> 'S012', RATING, NULL)), 2)    AS "ほかの店舗"
FROM REVIEWS
GROUP BY 1 ORDER BY 1;

-- ③ AI_SENTIMENT：文章の感情（positive / negative / neutral / mixed）を判定
--    観点（アスペクト）を渡すと、観点ごとの感情もわかる
SELECT REVIEW_DATE, RATING, REVIEW_TEXT,
       AI_SENTIMENT(REVIEW_TEXT, ['接客', '待ち時間', '味']) AS SENTIMENT
FROM REVIEWS
WHERE STORE_ID = 'S012' AND REVIEW_DATE >= '2026-04-01'
ORDER BY REVIEW_DATE DESC
LIMIT 10;

-- ④ AI_CLASSIFY：口コミを「不満の種類」に分類（1件に複数あれば multi で全部）
CREATE OR REPLACE TABLE SAKURA_COFFEE.ANALYTICS.REVIEW_COMPLAINTS AS
SELECT REVIEW_ID, STORE_ID, REVIEW_DATE, RATING, REVIEW_TEXT,
       AI_CLASSIFY(REVIEW_TEXT,
                   ['接客態度', 'レジの待ち時間', 'モバイルオーダー', '商品の品質', '店内の清潔さ', 'Wi-Fi'],
                   {'output_mode': 'multi'}):labels AS COMPLAINTS
FROM REVIEWS
WHERE RATING <= 2 AND REVIEW_DATE >= '2026-01-01';

-- 店舗グループごとに、不満の種類を数える（大宮駅店とほかの店舗を比べる）
SELECT c.VALUE::STRING                                              AS "不満の種類",
       COUNT_IF(r.STORE_ID = 'S012')                                AS "大宮駅店",
       ROUND(COUNT_IF(r.STORE_ID <> 'S012') / 31, 1)                AS "ほかの店舗（1店あたり）"
FROM SAKURA_COFFEE.ANALYTICS.REVIEW_COMPLAINTS r,
     LATERAL FLATTEN(r.COMPLAINTS) c
GROUP BY 1 ORDER BY 2 DESC;

-- ⑤ AI_FILTER：自然文の条件で絞り込む（WHERE 句で使える）
SELECT REVIEW_DATE, STORE_ID, REVIEW_TEXT
FROM REVIEWS
WHERE STORE_ID = 'S012' AND REVIEW_DATE >= '2026-04-01'
  -- 「店員の態度に対する不満を含んでいますか？」だけだと、待ち時間への不満まで拾われた。含めないものも書く
  AND AI_FILTER(PROMPT('この口コミには、店員の接客態度（冷たい・無愛想など）への不満が書かれていますか？待ち時間や商品への不満は含めません。 {0}', REVIEW_TEXT))
LIMIT 10;

-- ⑥ AI_TRANSLATE：英語の口コミを日本語に翻訳（訪日客の声も同じ土俵で読める）
SELECT REVIEW_TEXT                                AS "原文",
       AI_TRANSLATE(REVIEW_TEXT, 'en', 'ja')      AS "日本語訳"
FROM REVIEWS
WHERE LANGUAGE = 'en'
LIMIT 5;

-- ⑦ AI_AGG：たくさんの口コミをまとめて読み、ひとつの答えを返す（集計関数）
SELECT AI_AGG(REVIEW_TEXT,
         'あなたはカフェチェーンの店舗改善コンサルタントです。これは大宮駅店の2026年4月以降の口コミです。' ||
         '評判が下がった主な原因を3つ、それぞれの改善策とあわせて、日本語の箇条書きで簡潔に答えてください。') AS "AIの分析"
FROM REVIEWS
WHERE STORE_ID = 'S012' AND REVIEW_DATE >= '2026-04-01';
