# Lab 2 ID とアクセス

[← 前のラボ](lab01.md) ｜ [第0部の目次](README.md) ｜ [次のラボ →](lab03.md)

> **ノートブック**：`ob_lab_2_identity_and_access.ipynb` ｜ **所要時間**：25分

## 🎯 このラボで学ぶこと

- SQL でデータベースを作る（`CREATE DATABASE IF NOT EXISTS`）
- `SHOW` / `DESCRIBE` でオブジェクトの情報を見る
- **ロールを切り替えると、見えるデータベースが変わる** こと
- 他のロールに **USAGE 権限を付与** する（Snowsight の画面から）

## 🧪 ハンズオン

### Step 1. コンテキスト情報を取得する

各ラボの最初の Python セルは、ユーザー名・ロール・ウェアハウスを取り出して変数 `user` と `your_db` に入れます。**ノートブックを開き直したら、まずこのセルを実行** します（変数が消えるため）。

![コンテキスト](../images/ascent/lab02/01_context.png)

1. ウェアハウスを `{user}_WH` に切り替え、データベース名 `{user}_DB` を作っています。
2. セッションの情報（アカウント・ロール・ウェアハウス）が表示されます。

> 💡 ラボの既定ロールは `(animal)_LEARNER_RL`。ラボに必要な権限だけが付いた専用ロールです。

### Step 2. データベースを作る

```sql
USE ROLE {{user}}_LEARNER_RL;
CREATE DATABASE IF NOT EXISTS {{your_db}};
```

![データベース作成](../images/ascent/lab02/02_create_db.png)

1. `IF NOT EXISTS` を付けると、すでにあるときは何もせずエラーにもなりません。
2. `USER_DB` が作成されました。作ったロール（LEARNER_RL）が **所有者** になります。

確認は `SHOW DATABASES LIKE '%{{your_db}}%';`、中身は `DESCRIBE DATABASE` で見られます。

![DESCRIBE DATABASE](../images/ascent/lab02/03_describe.png)

1. `DESCRIBE DATABASE` でスキーマの一覧が出ます。
2. データベースを作ると **`INFORMATION_SCHEMA`**（システムのビュー。削除不可）と **`PUBLIC`**（空のスキーマ。削除可）の2つが自動で作られます。

### Step 3. ロールを切り替えて、見え方の違いを確かめる

```sql
USE ROLE {{user}}_CREATE_DB_RL;
SHOW DATABASES;
```

![CREATE_DB ロール](../images/ascent/lab02/04_create_db_role.png)

1. 別のロール `CREATE_DB_RL` に切り替えます。
2. 21 行。**さっき作った `USER_DB` は表示されません**（このロールには権限がないため）。

```sql
USE ROLE {{user}}_LEARNER_RL;
SHOW DATABASES;
```

![LEARNER ロール](../images/ascent/lab02/05_learner_role.png)

1. LEARNER ロールに戻します。
2. 26 行に増えました。
3. 所有者である `USER_DB` が見えます。

> ⚠️ 作ったはずのオブジェクトが「存在しない（Does not exist or not authorized）」と言われたら、まず **今のロール** を確認しましょう。

### Step 4. チャレンジ①：`USER_UTIL_DB` を作る

穴埋め `______` に入るのは **`CREATE`** です。

```sql
USE ROLE {{user}}_LEARNER_RL;
CREATE DATABASE IF NOT EXISTS {{user}}_UTIL_DB;
```

![UTIL_DB 作成](../images/ascent/lab02/06_util_db.png)

確認すると、`USER_` で始まるデータベースが4つ（`USER$USER`、`USER_DB`、`USER_RESOURCES_DB`、`USER_UTIL_DB`）見えます。

![USER_ のデータベース](../images/ascent/lab02/07_my_dbs.png)

### Step 5. チャレンジ②：Snowsight で USAGE 権限を付与する

`CREATE_DB_RL` からも `USER_DB` と `PUBLIC` スキーマが見えるように、画面から権限を付けます。

1. **カタログ → データベースエクスプローラー** で `USER_DB` → `PUBLIC` を開き、**アクセス** タブ → **＋権限**
2. ロールに `USER_CREATE_DB_RL`、権限に **`USAGE`** を選んで **権限を付与**
3. 同じことを **データベース `USER_DB`** にも行います

![権限付与ダイアログ](../images/ascent/lab02/08_grant_dialog.png)

1. 付与先のロールを選びます。
2. 権限は `USAGE`（オブジェクトを使う・見るための基本権限）。
3. **権限を付与** をクリック。

![付与後](../images/ascent/lab02/09_grant_done.png)

1. `USER_CREATE_DB_RL` に `USAGE` が付きました。

SQL で書くと次と同じです。

```sql
GRANT USAGE ON DATABASE USER_DB TO ROLE USER_CREATE_DB_RL;
GRANT USAGE ON SCHEMA USER_DB.PUBLIC TO ROLE USER_CREATE_DB_RL;
```

> 💡 データベースとスキーマは **両方** に USAGE が必要です。片方だけでは中のスキーマが見えません。

## ✅ 知識テストの答え

| 問題 | 答え |
|---|---|
| データベースの所有権について正しいのは？ | **所有権は、最初はそのデータベースを作成したロールが持つ** |
| 存在するはずの DB が見えない・エラーになるとき最初に確認するのは？ | **現在のロール** |

## 💡 まとめ

- オブジェクトは **作成したロールが所有者** になる。
- 見えるもの・できることは **ロールで決まる**。迷ったらロールを確認。
- 他のロールに見せたいときは `GRANT USAGE`（画面の「＋権限」でも可）。
