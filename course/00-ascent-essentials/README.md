# 第0部 Snowflake ASCENT – Essentials ハンズオン（Lab 1〜9）

[← コース目次](../../README.md)

Snowflake Japan が開催している **「Snowflake ASCENT – Essentials ハンズオントレーニング」** のラボ（Lab 1〜9）を、
実際のラボ環境で最後まで解いた記録です。各ラボのノートブックにある **`###` や `______` の穴埋め** と
**チャレンジ問題** には、すべて **動作確認済みの答え** を載せています。

> 📝 ここでは、ラボの手順を自分の言葉で要約し、ポイントと答えをまとめています。
> 原文のノートブックは、トレーニング当日に配布されるラボ環境（`USER_LABS` ワークスペース）で確認してください。
>
> 画面は 2026年12月時点の日本語 Snowsight です。ラボ環境では `(animal)` の部分が受講者ごとの名前に置き換わります
> （この記録では `USER`。データベースなら `USER_DB`、ロールなら `USER_LEARNER_RL` のようになります）。

## ラボ一覧

| # | ラボ | 主なテーマ | 穴埋め・チャレンジ |
|---|---|---|---|
| 1 | [Snowflake の操作](lab01.md) | Snowsight、ノートブックのセル、Jinja での変数置換 | `current_timestamp()` への書き換え |
| 2 | [ID とアクセス](lab02.md) | データベース作成、ロールによる見え方の違い、GRANT | `______` → `CREATE`、UI で USAGE を付与 |
| 3 | [データベースオブジェクトの階層構造](lab03.md) | DB → スキーマ → テーブル、SHOW、サンプルデータ | UI で DB・スキーマ作成、`SELECT 'hello'` |
| 4 | [テーブル・データ型・データのロード](lab04.md) | CREATE TABLE、INSERT、`SELECT *` の応用 | `SELECT # FROM #`、`'#'` の値 |
| 5 | [ウェアハウスとコンテキスト](lab05.md) | サイズ変更（UI と ALTER）、コスト管理 | SHOW 文を自分で書く |
| 6 | [ロードウィザードと Marketplace](lab06.md) | データロード画面、重複の削除、クローン、共有 | `######_######` の5つのセル |
| 7 | [コードを確認する](lab07.md) | 採点プロシージャ、クエリ履歴、Time Travel | （確認のみ） |
| 8 | [ステージと半構造化データ](lab08.md) | 外部ステージ、COPY INTO、JSON と VARIANT、ビュー | `#######`、`##_####_####`、ビューの修正 |
| 9 | [非構造化データと Cortex AI 関数](lab09.md) | AI_PARSE_DOCUMENT、AI_CLASSIFY、AI_SUMMARIZE_AGG、AI_COMPLETE | `####`、`SELECT # FROM …`、モデル名 |

## ラボ環境について

- ラボ用アカウントは **トレーニング当日に配布されるもの**（ログインリンクから登録）で、ロールは `(animal)_LEARNER_RL` が既定です。
- ノートブックは **ワークスペース `USER_RESOURCES_DB.NOTEBOOKS.USER_LABS`** に入っています。左のファイル一覧から開き、右上の **接続** でノートブックのサービスにつないでから実行します。
- 各ラボの最後にある **知識テスト** は、セルを実行するとクイズが表示されます。答えは各章の末尾にまとめました。

### ラボを最初からやり直したいとき

ノートブックの穴埋めをすでに書き換えてしまった場合、元の版は次のステージに残っています（日本語版は `locales/ja/`）。

```sql
LIST @COMMON_DB.RESOURCES.NOTEBOOK_FILES PATTERN = '.*locales/ja/ob_lab_.*';
```

ラボで作ったデータベースを消してやり直すときは次のとおりです（7日以内なら `UNDROP DATABASE` で戻せます）。

```sql
DROP DATABASE IF EXISTS USER_DB;              -- Lab 2
DROP DATABASE IF EXISTS USER_UTIL_DB;         -- Lab 2（Lab 8 の外部ステージもここ）
DROP DATABASE IF EXISTS USER_GARDEN_PLANTS;   -- Lab 3 以降
```

### 実際に解いて気づいた点

- **Lab 6 のロードウィザード**：手順ではファイルをダウンロードしてからアップロードしますが、ダイアログの **「ステージから追加」** で
  `COMMON_DB.RESOURCES.COURSE_FILES` のファイルを直接選べます。ダウンロードは不要でした。
- **Lab 9 の `AI_COMPLETE`**：ノートブックの `mixtral-8x7b` は **レガシー扱い** になっていてエラーになります（`mistral-large2` も同様）。
  この記録では **`openai-gpt-5.2`** に置き換えて実行しました。
