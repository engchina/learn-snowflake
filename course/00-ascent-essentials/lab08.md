# Lab 8 ステージと半構造化データ

[← 前のラボ](lab07.md) ｜ [第0部の目次](README.md) ｜ [次のラボ →](lab09.md)

> **ノートブック**：`ob_lab_8_stages_and_semi_structured_data.ipynb` ｜ **所要時間**：35分

## 🎯 このラボで学ぶこと

- S3 バケットを指す **外部ステージ** を作る
- `LIST` でステージのファイルを見る
- `COPY INTO` でパイプ区切り・タブ区切り・JSON を取り込む
- JSON を **VARIANT** 型で持ち、`record:キー::型` で取り出す。ビューで表形式にする

## 🧪 ハンズオン

### Step 1. 外部ステージを作る（画面）

`USER_UTIL_DB` → `PUBLIC` スキーマのページで、右上の **作成 → ステージ → 外部ステージ → Amazon S3** を選びます。

![ステージ作成](../images/ascent/lab08/01_create_stage.png)

1. ステージ名：`like_a_window_into_an_s3_bucket`
2. URL：`s3://uni-lab-files`（公開バケットなので認証は不要）
3. ディレクトリテーブルはオンのまま。**作成**。

![ステージのファイル](../images/ascent/lab08/02_stage_files.png)

1. S3 バケットにあるファイルが一覧できます。
2. ステージの URL。

> 💡 ステージは **ファイルの置き場所そのものではありません**。すでにある S3 バケットを Snowflake から覗く「窓」の設定です（ステージ名もそれを表しています）。

SQL で作る場合は次のとおりです。

```sql
CREATE STAGE {{user}}_UTIL_DB.PUBLIC.like_a_window_into_an_s3_bucket
  URL = 's3://uni-lab-files'
  DIRECTORY = (ENABLE = TRUE);
```

### Step 2. LIST でファイルを見る

```sql
USE SCHEMA {{user}}_UTIL_DB.PUBLIC;
LIST @like_a_window_into_an_s3_bucket;
CALL common_db.resources.local_grader('OB08', '{{user}}');
```

![LIST](../images/ascent/lab08/03_list.png)

1. `@ステージ名` でステージを指定します（`LS` と略してもOK）。
2. 13 ファイル。

> 💡 オブジェクト名は、ダブルクォートで囲まない限り **大文字として扱われます**。一方、S3 のファイル名は大文字小文字を区別します。

### Step 3. パイプ区切りファイルを COPY INTO で取り込む

穴埋め `#######` は **`VEGGIES`** です。

```sql
USE SCHEMA {{user}}_GARDEN_PLANTS.VEGGIES;

CREATE OR REPLACE TABLE vegetable_details_soil_type
( plant_name VARCHAR(25)
 ,soil_type  NUMBER(1,0)
);

COPY INTO vegetable_details_soil_type
FROM @{{user}}_util_db.public.like_a_window_into_an_s3_bucket
FILES = ('VEG_NAME_TO_SOIL_TYPE_PIPE.txt')
FILE_FORMAT = (
    TYPE = csv
    FIELD_DELIMITER = '|'
    SKIP_HEADER = 1
);
```

![COPY INTO パイプ](../images/ascent/lab08/04_copy_pipe.png)

1. ファイル形式をインラインで指定（パイプ区切り、ヘッダー1行）。
2. 42 行ロード。
3. 採点 OB09 も SUCCESS。

> 💡 TSV やパイプ区切りなどの「フラットファイル」は、すべて `TYPE = CSV` で読み、`FIELD_DELIMITER` で区切り文字を指定します。

### Step 4. チャレンジ：TSV を lu_soil_type に取り込む

ロードウィザードでも SQL でもよい課題です。ここでは SQL（オプション2）で解きました。穴埋めの答えは次のとおりです。

```sql
USE SCHEMA {{user}}_GARDEN_PLANTS.VEGGIES;

CREATE OR REPLACE TABLE lu_soil_type(
    soil_type_id     NUMBER,
    soil_type        VARCHAR(15),
    soil_description VARCHAR(75)
);

COPY INTO lu_soil_type                       -- ##_####_####
FROM @{{user}}_util_db.public.like_a_window_into_an_s3_bucket
FILES = ('LU_SOIL_TYPE.tsv')
FILE_FORMAT = (
    TYPE = CSV                               -- ####=###
    FIELD_DELIMITER = '\t'                   -- #####_######### = ###（タブ）
    SKIP_HEADER = 1                          -- ####_######=#
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
);

CALL common_db.resources.local_grader('OB10', '{{user}}');
```

![COPY INTO TSV](../images/ascent/lab08/05_copy_tsv.png)

1. タブ区切りは `'\t'`。
2. 8 行ロード。
3. OB10 も SUCCESS。

### Step 5. JSON を VARIANT 列に取り込む

```sql
CREATE OR REPLACE TABLE {{user}}_GARDEN_PLANTS.VEGGIES.VEGETABLE_DETAILS_PLANT_HEIGHT (
    record VARIANT
);

COPY INTO vegetable_details_plant_height
FROM @common_db.resources.course_files/veg_plant_height.json
FILE_FORMAT = (TYPE = 'JSON');

SELECT
    record:PLANT_NAME::STRING         AS plant_name,
    record:UOM                        AS uom,           -- キャストしない
    record:LOW_END_OF_RANGE::INTEGER  AS low_end_of_range,
    record:HIGH_END_OF_RANGE::INTEGER AS high_end_of_range
FROM vegetable_details_plant_height;
```

![VARIANT のクエリ](../images/ascent/lab08/06_variant_query.png)

1. `record:キー` で JSON の値を取り出し、`::型` でキャストします。
2. キャストしていない UOM は `"F"` のようにダブルクォート付き。**値はまだ VARIANT** という意味です。

### Step 6. チャレンジ：ビューを作る

条件は「UOM を VARCHAR にキャスト」「LOW と HIGH の列の順番を入れ替える」です。

```sql
CREATE OR REPLACE VIEW vegetable_details_plant_height_vw AS
SELECT
    record:PLANT_NAME::STRING         AS plant_name,
    record:UOM::VARCHAR               AS uom,                -- キャスト
    record:HIGH_END_OF_RANGE::INTEGER AS high_end_of_range,  -- 3列目
    record:LOW_END_OF_RANGE::INTEGER  AS low_end_of_range    -- 4列目
FROM vegetable_details_plant_height;

SELECT * FROM vegetable_details_plant_height_vw;
CALL common_db.resources.local_grader('OB11', '{{user}}');
```

![ビューと OB11](../images/ascent/lab08/07_view_ob11.png)

1. UOM はクォートなしの文字列になり、HIGH → LOW の順に並びました。
2. OB11 も SUCCESS。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| ステージに LIKE_A_WINDOW_INTO_AN_S3_BUCKET と名付けた理由は？ | **「ステージ」は場所を連想させるが、場所は作成した Snowflake オブジェクトではなく S3 バケットだから** |
| 大文字・小文字について正しいのは？ | **ダブルクォートで囲まない限り、常に UPPER_CASE で入力したと見なされる** |

## 💡 まとめ

- 外部ステージ＝クラウドストレージへの「窓」。`LIST @stage` で中身が見える。
- `COPY INTO` の `FILE_FORMAT` で、区切り文字・ヘッダー・JSON などを指定する。
- JSON は VARIANT にそのまま入れ、`record:キー::型` とビューで表のように扱える。
