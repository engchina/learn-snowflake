# Lab 9 非構造化データと Cortex AI 関数

[← 前のラボ](lab08.md) ｜ [第0部の目次](README.md)

> **ノートブック**：`ob_lab_9_unstructured_data_cortex_llm_functions.ipynb` ｜ **所要時間**：30分

## 🎯 このラボで学ぶこと

- ステージ上の PDF を **ディレクトリテーブル** で一覧する
- **`AI_PARSE_DOCUMENT`** で PDF からテキストを取り出し、ナレッジベース表を作る
- **`AI_CLASSIFY`** で各行に植物名を付ける
- **`AI_SUMMARIZE_AGG`** で複数行をまとめて要約する
- **`AI_COMPLETE`** で LLM に答えさせる（ナレッジベースの情報を渡す）

## 🧪 ハンズオン

### Step 1. PDF ファイルを確認する

穴埋め `####` は **`LIST`** です。

```sql
LIST @common_db.resources.course_files/garden_kb;

SELECT * FROM DIRECTORY('@common_db.resources.course_files')
WHERE CONTAINS(relative_path, 'garden_kb/');
```

![PDF 一覧](../images/ascent/lab09/01_list_pdfs.png)

1. ステージのフォルダを LIST。
2. 植物の「豆知識」PDF が 129 個。

### Step 2. AI_PARSE_DOCUMENT で PDF を読む

```sql
SELECT AI_PARSE_DOCUMENT(
    TO_FILE('@common_db.resources.course_files', 'garden_kb/snippet_9.pdf'),
    {'mode': 'OCR'}
):content::STRING AS output;
```

![AI_PARSE_DOCUMENT](../images/ascent/lab09/02_parse_document.png)

1. PDF の本文（アスパラガスの豆知識）がテキストで返ります。

### Step 3. ナレッジベース表を作る

```sql
CREATE OR REPLACE TABLE vegetable_knowledge_base (
    source_document STRING,
    insight         STRING,
    plant_name      STRING
);

INSERT INTO vegetable_knowledge_base (source_document, insight)
SELECT
    split_part(relative_path, '/', -1) AS file_name,
    AI_PARSE_DOCUMENT(
        TO_FILE('@common_db.resources.course_files', relative_path),
        {'mode': 'OCR'}
    ):content::STRING
FROM DIRECTORY('@common_db.resources.course_files')
WHERE CONTAINS(relative_path, 'garden_kb/');
```

穴埋め `SELECT # FROM #########_#########_####;` の答えは **`SELECT * FROM vegetable_knowledge_base;`** です。

![ナレッジベース](../images/ascent/lab09/03_kb_table.png)

1. 129 行。ただし **どの植物の話か（PLANT_NAME）はまだ空** です。

### Step 4. AI_CLASSIFY で植物名を付ける

```sql
SELECT AI_CLASSIFY('apple', ['fruit', 'veggies', 'flowers']);
```

![AI_CLASSIFY](../images/ascent/lab09/04_classify.png)

1. 候補の中から `fruit` が選ばれました。

これを使って、`VEGETABLE_DETAILS`（Lab 6）の植物名を候補にし、`INSIGHT` 列を分類して `PLANT_NAME` を埋めます。

```sql
UPDATE vegetable_knowledge_base
SET plant_name = AI_CLASSIFY(
        insight,
        (SELECT ARRAY_AGG(plant_name) WITHIN GROUP (ORDER BY plant_name ASC)
         FROM vegetable_details)          -- 候補ラベル＝既知の植物名の配列
    ):labels[0]::STRING                   -- 結果の JSON から1つ目のラベルを取り出す
WHERE insight IS NOT NULL
AND insight <> '';                        -- 129 行が更新される
```

![分類後](../images/ascent/lab09/05_kb_classified.png)

1. 129 行すべてに植物名が付きました（手作業なら大変な作業です）。

### Step 5. AI_SUMMARIZE_AGG で要約する

```sql
SELECT LISTAGG(insight) AS all_insights,
       REGEXP_COUNT(TRIM(all_insights), '\\S+') AS word_count,
       AI_SUMMARIZE_AGG(insight) AS ai_agg_summary,
       REGEXP_COUNT(TRIM(ai_agg_summary), '\\S+') AS summarized_word_count
FROM vegetable_knowledge_base
WHERE plant_name = 'Pumpkin';
```

![要約](../images/ascent/lab09/06_summarize_agg.png)

1. カボチャの豆知識 820 語が 109 語に要約されました。`AI_SUMMARIZE_AGG` は **複数行をまとめて** 要約する集計関数です。

### Step 6. AI_COMPLETE で質問する

> ⚠️ ノートブックでは `mixtral-8x7b` を使っていますが、2026年12月時点では **レガシー扱いでエラー** になります
> （`The model … has been in legacy state, please use other models.`）。`mistral-large2` も同じでした。
> ここでは **`openai-gpt-5.2`** に置き換えています。使えるモデルはリージョンや時期で変わるので、エラーが出たらモデル名を変えて試してください。

```sql
SELECT AI_COMPLETE('openai-gpt-5.2',
                   'You are an I.T expert. Explain what Snowflake is.') AS complete_response;
```

![AI_COMPLETE](../images/ascent/lab09/07_ai_complete.png)

1. モデル名を第1引数で指定します。
2. モデル自身の知識（学習データ）に基づいた回答。

最後に、**ナレッジベースの内容をプロンプトに入れて** 質問します（RAG の考え方）。

```sql
SET my_question = 'which plant would take the shortest amount of time to cook';

SELECT AI_COMPLETE(
    'openai-gpt-5.2',
    $my_question ||
    '<information>' ||
    (SELECT LISTAGG(insight, ' ') FROM vegetable_knowledge_base) ||
    '</information>'
) AS cortex_output;
```

![ナレッジベースで回答](../images/ascent/lab09/08_kb_question.png)

1. モデル名を置き換えたセル。
2. ナレッジベースの情報から「ほうれん草（spinach）が最も短時間で調理できる」と回答しました。

> 💡 ノートブックではプロンプト（「与えた情報だけで答えて」という指示）を変数 `prompt` に用意しています。`$my_question` の代わりに `$prompt` を渡すと、より「資料に忠実な」回答になります。

## ✅ 最終クイズの答え

| 問題 | 答え |
|---|---|
| 以前動いていた SELECT が「テーブルが存在しない」になったら？ | **コンテキストロール** を確認 |
| 最も高いコンピューティングパワーを持つのは？ | **Snowflake ウェアハウス** |
| ストレージの階層で最も下位にあるのは？ | **Snowflake テーブル** |
| 外部ステージの説明は？ | **Snowflake とクラウドフォルダーの間の「窓」を提供できる** |
| Cortex の LLM／AI 関数ではないのは？ | **AI_CONTENT** |
| COMPLETE / AI_COMPLETE の主な目的は？ | **プロンプトに基づき、言語モデルからの応答を生成すること** |

## 💡 まとめ

- PDF などの非構造化データも、SQL の関数だけでテキスト化・分類・要約できる。
- `AI_COMPLETE` はモデル名を指定して使う。モデルの提供状況は変わるので、エラー時は別のモデルへ。
- 自社データ（ナレッジベース）をプロンプトに入れると、データに基づいた回答が得られる。

---

🎉 これで ASCENT Essentials の全ラボが終わりです。続きは [第1部（初級）](../01-beginner/ch01.md) へ。
