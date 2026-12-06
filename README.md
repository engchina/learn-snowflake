# ☕ さくらコーヒーで学ぶ Snowflake 実戦自習コース

架空のコーヒーチェーン **「さくらコーヒー株式会社」** のデータ推進室に配属された新人アナリスト ——
それが、このコースでの **あなた** です。

全国32店舗・会員1.5万人・約35万件の注文データ（すべて合成データ）を使い、
**現場から届く「困りごと」を1つずつ解決しながら** Snowflake の機能を1つずつ身につけます。
メニューを暗記するのではなく、「なぜその機能が必要なのか」をストーリーで理解するのがこのコースの狙いです。

- 📸 すべての操作に **実画面のスクリーンショット＋ハイライト（番号付き赤枠）** 付き
- 🧪 すべての SQL / Python は `course/sql/` にあり、そのまま実行可能
- 🗂️ 合成データは `data/generate.py`（標準ライブラリのみ・seed 固定）で何度でも同じものを再生成可能
- 🎓 初級 → 中級 → 上級、各10章。最後まで進めば「小白（初心者）」から「高手（エキスパート）」へ
- 🏅 第4部からは SnowPro Advanced（Data Engineer / Architect / Administrator）と Gen AI 認定の対策ポイント付き

> 画面は 2026年12月時点の Snowsight（日本語 UI）です。Snowflake は頻繁に UI が更新されるため、
> ボタンの位置や名称が多少異なる場合があります。その場合は **赤枠の「役割」** を手がかりに探してください。

---

## 登場人物とストーリー

| 人物 | 役割 |
|---|---|
| **あなた** | データ推進室に配属された新人アナリスト。SQL はほぼ未経験。 |
| **高橋 室長** | データ推進室長。毎章、現場の課題をあなたに渡してくれる。 |
| **各店の店長たち** | 「売上が知りたい」「自分の店のデータだけ見たい」など、リアルな要望を出してくる。 |

### 物語のあらすじ
1. **第1部（初級）**：基幹システムから出てきた CSV を Snowflake に載せ、初めての売上レポートを店長会議に出す。
2. **第2部（中級）**：チームが増え、権限・自動化・アプリ化が必要に。店長向けアプリを Streamlit で作る。
3. **第3部（上級）**：個人情報を守りながら AI を活用。口コミから **大宮駅店の不調** を見抜き、マシン故障を予兆検知し、
   最後は「データに何でも聞けるエージェント」を全社に展開する。
4. **第4部（データエンジニアリング）**：データを正しく・壊さず・繰り返し流し続ける。会員ランクの履歴を残すところから始める。
5. **第5部（生成 AI）**：AI を毎日の業務の部品にする。答えの形・コスト・検索・エージェントを設計する。
6. **第6部（アーキテクチャと管理）**：データが増えても速く、安く、安全に動く全社の基盤を設計する。

---

## 目次

### 第0部 Snowflake ASCENT – Essentials ハンズオン（Lab 1〜9）
Snowflake Japan のハンズオントレーニング「ASCENT – Essentials」の9つのラボを解いた記録は、トレーニング資料の内容を含むため非公開としています。
→ [engchina/learn-snowflake-ascent](https://github.com/engchina/learn-snowflake-ascent)（非公開リポジトリ）

### 第1部 初級「さくらコーヒーへようこそ」
| 章 | タイトル | 主な機能 |
|---|---|---|
| 01 | [Snowflake と Snowsight をはじめよう](course/01-beginner/ch01.md) | Snowsight UI、ナビゲーション、ロール切替、検索 |
| 02 | [ワークスペースで初めての SQL](course/01-beginner/ch02.md) | Workspaces、SQL ファイル、コンテキスト、結果パネル |
| 03 | [仮想ウェアハウスを理解する](course/01-beginner/ch03.md) | ウェアハウスの作成・サイズ・自動停止、クレジット |
| 04 | [データベース・スキーマ・テーブルを作る](course/01-beginner/ch04.md) | DDL、データ型、カタログ（データベースエクスプローラー） |
| 05 | [ローカルファイルをアップロードしてテーブルにする](course/01-beginner/ch05.md) | ファイルアップロード UI、スキーマ推論 |
| 06 | [ステージと COPY INTO で売上データを一括ロード](course/01-beginner/ch06.md) | 内部ステージ、ファイル形式、COPY、エラー処理 |
| 07 | [SQL で売上を分析する](course/01-beginner/ch07.md) | JOIN、集計、日付関数、ウィンドウ関数、QUALIFY |
| 08 | [チャートとダッシュボードで可視化する](course/01-beginner/ch08.md) | 結果チャート、ダッシュボード |
| 09 | [半構造化データ（JSON）を扱う](course/01-beginner/ch09.md) | VARIANT、パス記法、FLATTEN |
| 10 | [タイムトラベル・UNDROP・ゼロコピークローン](course/01-beginner/ch10.md) | Time Travel、UNDROP、CLONE |

### 第2部 中級「チームでデータを活かす」
| 章 | タイトル | 主な機能 |
|---|---|---|
| 11 | [ロールベースアクセス制御（RBAC）](course/02-intermediate/ch11.md) | ロール、ユーザー、GRANT、ロール階層 |
| 12 | [ビューで分析レイヤーを設計する](course/02-intermediate/ch12.md) | ビュー、セキュアビュー、マテリアライズドビュー |
| 13 | [ストリームとタスクで差分処理を自動化](course/02-intermediate/ch13.md) | Stream、Task、タスクグラフ |
| 14 | [ダイナミックテーブルで宣言的パイプライン](course/02-intermediate/ch14.md) | Dynamic Table、TARGET_LAG、リフレッシュ履歴 |
| 15 | [Snowflake Notebooks で探索的分析](course/02-intermediate/ch15.md) | Notebooks、SQL/Python セル、RFM 分析 |
| 16 | [Snowpark Python で DataFrame 処理](course/02-intermediate/ch16.md) | Snowpark DataFrame API |
| 17 | [UDF とストアドプロシージャ](course/02-intermediate/ch17.md) | SQL/Python UDF、プロシージャ |
| 18 | [Streamlit in Snowflake で店長向けアプリ](course/02-intermediate/ch18.md) | Streamlit in Snowflake |
| 19 | [パフォーマンスとコストを管理する](course/02-intermediate/ch19.md) | クエリ履歴、クエリプロファイル、キャッシュ、リソースモニター、予算 |
| 20 | [データ共有とマーケットプレイス](course/02-intermediate/ch20.md) | Marketplace、セキュアデータ共有、リスティング |

### 第3部 上級「AI とガバナンスで高みへ」
| 章 | タイトル | 主な機能 |
|---|---|---|
| 21 | [ガバナンス①：タグ・自動分類・マスキング](course/03-advanced/ch21.md) | Horizon、機密データ分類、マスキングポリシー |
| 22 | [ガバナンス②：行アクセス・データ品質・リネージ](course/03-advanced/ch22.md) | 行アクセスポリシー、DMF、リネージ |
| 23 | [Cortex AI 関数で口コミを分析する](course/03-advanced/ch23.md) | AI_SENTIMENT、AI_CLASSIFY、AI_TRANSLATE、AI_AGG 💳 |
| 24 | [Cortex Search で社内マニュアル検索](course/03-advanced/ch24.md) | Cortex Search、RAG 💳 |
| 25 | [セマンティックビューと Cortex Analyst](course/03-advanced/ch25.md) | Semantic View、自然言語→SQL |
| 26 | [Cortex Agents で店長アシスタント](course/03-advanced/ch26.md) | Cortex Agents、Snowflake Intelligence 💳 |
| 27 | [ML 関数で売上予測と異常検知](course/03-advanced/ch27.md) | FORECAST、ANOMALY_DETECTION |
| 28 | [Snowflake ML：学習とモデルレジストリ](course/03-advanced/ch28.md) | Snowpark ML、Model Registry |
| 29 | [Git 連携と CI/CD](course/03-advanced/ch29.md) | Git リポジトリ連携、EXECUTE IMMEDIATE FROM |
| 30 | [第1〜3部のまとめ：エンドツーエンドと次の一歩](course/03-advanced/ch30.md) | 全機能の振り返り、片付け、第4部へ |

### 第4部 データエンジニアリング「止まらないパイプラインへ」（SnowPro Advanced: Data Engineer 対策）
| 章 | タイトル | 主な機能 |
|---|---|---|
| 31 | [MERGE と SCD Type 2：会員ランクの履歴を残す](course/04-data-engineering/ch31.md) | COPY の読み込み履歴、MERGE、SCD Type 1/2、トランザクション |
| 32 | [SQL の表現力を上げる：PIVOT・ROLLUP・MATCH_RECOGNIZE・ASOF JOIN](course/04-data-engineering/ch32.md) | PIVOT/UNPIVOT、ROLLUP/GROUPING SETS、MATCH_RECOGNIZE、ASOF JOIN |
| 33 | [半構造化データとスキーマの変化：届くデータの形が変わっても止まらない](course/04-data-engineering/ch33.md) | INFER_SCHEMA、USING TEMPLATE、スキーマの自動変更、FLATTEN、構造化型 |
| 34 | [UDTF・ベクトル化 UDF・プロシージャを深掘りする](course/04-data-engineering/ch34.md) | SQL/Python UDTF、ベクトル化 UDF、OWNER/CALLER 権限、表を返すプロシージャ、例外 |
| 35 | [Snowpark を使いこなす：窓関数・キャッシュ・UDF とプロシージャの登録・Snowpark pandas](course/04-data-engineering/ch35.md) | Window、cache_result、@udf / @sproc、save_as_table、Snowpark pandas API |
| 36 | [ダイナミックテーブルを設計する：DOWNSTREAM・差分更新・リフレッシュの履歴](course/04-data-engineering/ch36.md) | TARGET_LAG = DOWNSTREAM、REFRESH_MODE（INCREMENTAL / FULL / AUTO）、refresh_mode_reason、DYNAMIC_TABLE_REFRESH_HISTORY |
| 37 | [タスクを使いこなす：タスクグラフ・サーバーレス・トリガー・失敗からの再実行](course/04-data-engineering/ch37.md) | AFTER / FINALIZE、CONFIG と戻り値、サーバーレスタスク、RETRY LAST、トリガータスク、TASK_HISTORY |
| 38 | [ファイルが届いたら読み込む：Snowpipe・読み込み前の検査・読み込みの監視](course/04-data-engineering/ch38.md) | VALIDATION_MODE、METADATA$FILENAME、CREATE PIPE、ON_ERROR = SKIP_FILE、ALTER PIPE REFRESH、COPY_HISTORY、AUTO_INGEST とストレージ統合 |
| 39 | [Iceberg テーブル：オープンな形式で、Snowflake の中にデータを置く](course/04-data-engineering/ch39.md) | CREATE ICEBERG TABLE（CATALOG = SNOWFLAKE）、型の決まり、メタデータとスナップショット、タイムトラベル、Dynamic Iceberg Table |
| 40 | [見張りを置く：イベントテーブル（ログ・トレース）とアラート](course/04-data-engineering/ch40.md) | CREATE EVENT TABLE、LOG_LEVEL / TRACE_LEVEL、SYSTEM$LOG・SYSTEM$ADD_EVENT、CREATE ALERT（サーバーレス）、ALERT_HISTORY、SYSTEM$SEND_EMAIL |

### 第5部 生成 AI「AI を業務の部品にする」（SnowPro Specialty: Gen AI 対策）
| 章 | タイトル | 主な機能 |
|---|---|---|
| 41 | [AI_COMPLETE を業務で使う：PROMPT・パラメータ・トークン・構造化出力](course/05-generative-ai/ch41.md) | PROMPT()、temperature / max_tokens、AI_COUNT_TOKENS、show_details、response_format 💳 |
| 42 | [AI 関数をたくさんの行にかける：重複を除く・複数ラベル分類・抽出・AI で JOIN・まとめて要約](course/05-generative-ai/ch42.md) | AI_CLASSIFY（multi）、AI_EXTRACT、AI_FILTER の JOIN、AI_SUMMARIZE_AGG、コストの工夫 💳 |
| 43 | [埋め込みとベクトル検索：AI_EMBED・VECTOR 型・意味の近さで探す](course/05-generative-ai/ch43.md) | AI_EMBED、VECTOR 型、VECTOR_COSINE_SIMILARITY、AI_SIMILARITY、多言語の検索 💳 |
| 44 | [Cortex Search を本番で使う：属性の絞り込み・並べ替えの調整・更新と監視](course/05-generative-ai/ch44.md) | ATTRIBUTES、@and / @gte フィルター、scoring_config、REFRESH、SUSPEND INDEXING、CORTEX_SEARCH_DATA_SCAN 💳 |
| 45 | [RAG を設計する：チャンク分割・まとめて検索・根拠つきの回答・評価](course/05-generative-ai/ch45.md) | SPLIT_TEXT_RECURSIVE_CHARACTER、SQL でまとめてベクトル検索、根拠つきの構造化出力、LLM による評価 💳 |
| 46 | [セマンティックビューを設計する：派生指標・ウィンドウ指標・非加算・非公開・AI への指示](course/05-generative-ai/ch46.md) | 派生指標、PARTITION BY EXCLUDING、NON ADDITIVE BY、PRIVATE、AGG()、AI_SQL_GENERATION、AI_VERIFIED_QUERIES |
| 47 | [Cortex Agents を SQL で作る：仕様（YAML）・ツールの使い分け・SQL から呼び出す](course/05-generative-ai/ch47.md) | CREATE AGENT、instructions / tools / tool_resources、DESCRIBE AGENT、DATA_AGENT_RUN 💳 |
| 48 | [AI のコストとガバナンス：使用量の見える化・タグ付け・使える人とモデルを決める](course/05-generative-ai/ch48.md) | CORTEX_AI_FUNCTIONS_USAGE_HISTORY、QUERY_TAG、CORTEX_USER、CORTEX_MODELS_ALLOWLIST、CORTEX_ENABLED_CROSS_REGION 💳 |
| 49 | [文書から AI でデータを取り出す：AI_PARSE_DOCUMENT・AI_EXTRACT で納品書を表にする](course/05-generative-ai/ch49.md) | TO_FILE、AI_PARSE_DOCUMENT（LAYOUT）、AI_EXTRACT（JSON スキーマ・表・scores） 💳 |
| 50 | [AI を見張り続ける：評価の自動化・モデルの比較・プロンプトインジェクション](course/05-generative-ai/ch50.md) | ストアドプロシージャ、AI_COMPLETE のモデル比較、LLM による評価、タスク（CRON）、プロンプトインジェクション対策 💳 |

> 💳 トライアルアカウントでは一部の AI 機能（Cortex AI 関数・Cortex Search・エージェントの実行）が使えません（2026年12月時点）。
> 該当する章は有料アカウントで実行してください。
> AI 機能の画面（第23・24・26章の一部、第4部・第5部、第55章）は、Snowflake Japan が2026年12月4日に開催したハンズオンイベント（[Snowflake ASCENT](https://www.snowflake.com/events/ascent-snowflake/)）で参加者に配られた学習用アカウントで、実際に実行して撮影しています。このようなイベントの学習用アカウントでは、AI 機能も試せます（期間限定）。

### 第6部 アーキテクチャと管理「全社の基盤を設計する」（SnowPro Advanced: Architect / Administrator 対策）
| 章 | タイトル | 主な機能 |
|---|---|---|
| 51 | [組織とアカウント：アカウント識別子・ORGADMIN・パラメータの階層](course/06-architecture/ch51.md) | 組織名-アカウント名とロケーター、SHOW ACCOUNTS / SHOW REGIONS、CREATE ACCOUNT、ORGANIZATION_USAGE、パラメータの階層と level |
| 52 | [ロールを設計する：アクセスロールと機能ロール・データベースロール・管理アクセススキーマ](course/06-architecture/ch52.md) | アクセスロールと機能ロール、CREATE DATABASE ROLE、FUTURE GRANTS、WITH MANAGED ACCESS、システムロールの役割分担 |
| 53 | [入り口を守る：ユーザーの種類・ネットワークポリシー・認証／パスワード／セッションのポリシー](course/06-architecture/ch53.md) | TYPE = SERVICE / PERSON、NETWORK RULE / NETWORK POLICY、AUTHENTICATION / PASSWORD / SESSION POLICY、POLICY_REFERENCES、LOGIN_HISTORY |
| 54 | [ウェアハウスを設計する：マルチクラスター・クエリアクセラレーション・Snowpark 最適化・リソースモニター](course/06-architecture/ch54.md) | MIN/MAX_CLUSTER_COUNT・SCALING_POLICY、ENABLE_QUERY_ACCELERATION、SNOWPARK-OPTIMIZED、RESOURCE MONITOR、WAREHOUSE_LOAD_HISTORY |
| 55 | [クエリを速くする：プルーニング・クラスタリング・検索最適化・ハイブリッドテーブル](course/06-architecture/ch55.md) | GET_QUERY_OPERATOR_STATS、SYSTEM$CLUSTERING_INFORMATION、CLUSTER BY、SEARCH OPTIMIZATION、HYBRID TABLE |
| 56 | [コストを管理する：何にいくら使ったか・予算・ストレージ・クエリごとのコスト](course/06-architecture/ch56.md) | METERING_DAILY_HISTORY、SNOWFLAKE.CORE.BUDGET、TABLE_STORAGE_METRICS、QUERY_ATTRIBUTION_HISTORY、USAGE_IN_CURRENCY_DAILY |
| 57 | [事業継続：レプリケーション・フェイルオーバー・クライアントリダイレクト](course/06-architecture/ch57.md) | SHOW REPLICATION ACCOUNTS、CREATE REPLICATION GROUP・AS REPLICA OF・REFRESH、FAILOVER GROUP、CONNECTION（クライアントリダイレクト） |
| 58 | [データ共有を設計する：相手ごとの行・データベースロール・共有の届け方](course/06-architecture/ch58.md) | CURRENT_ACCOUNT()、SIMULATED_DATA_SHARING_CONSUMER、DATABASE ROLE の共有、ALTER SHARE ADD ACCOUNTS、リスティング、リーダーアカウント |
| 59 | [アプリとして配る：Native App Framework と Snowpark Container Services](course/06-architecture/ch59.md) | APPLICATION PACKAGE、manifest.yml、セットアップスクリプト、REGISTER VERSION、CREATE APPLICATION、COMPUTE POOL、IMAGE REPOSITORY |
| 60 | [第4〜6部のまとめ：棚卸し・コストの振り返り・止め忘れを見つけて止める](course/06-architecture/ch60.md) | INFORMATION_SCHEMA（IS_HYBRID / IS_ICEBERG / IS_DYNAMIC）、METERING_DAILY_HISTORY、->> と $1〜$n、SUSPEND |

---

## はじめる前に

1. **Snowflake アカウント**：[30日間無料トライアル](https://signup.snowflake.com/) で十分です（Enterprise エディション推奨、リージョンは AWS 東京を推奨）。
   AI 機能（💳 の章）は、トライアルアカウントでは使えません。有料アカウントか、Snowflake のハンズオンイベント（[Snowflake ASCENT](https://www.snowflake.com/events/ascent-snowflake/) など）で配られる学習用アカウントを使ってください。
2. **合成データ**：このリポジトリの `data/output/` に生成済みです。自分で作り直す場合は：
   ```powershell
   python data/generate.py
   ```
3. **進め方**：各章は「📖 ストーリー → 🎯 ゴール → 🧪 ハンズオン → ✅ 確認 → 💡 まとめ → 📝 理解度チェック」の順で進みます。
   章をまたいでデータを使い続けるので、**順番に進めてください**。

## 合成データの全体像

| ファイル | 件数 | 内容 | 主に使う章 |
|---|---|---|---|
| `master/stores.csv` | 32 | 店舗マスタ（都道府県・業態・座席数・緯度経度） | 5〜 |
| `master/products.csv` | 30 | 商品マスタ（カテゴリ・価格・原価・季節限定） | 5〜 |
| `master/customers.csv` | 15,000 | 会員マスタ（氏名・メール・電話などの**架空の個人情報**） | 5, 21 |
| `master/customer_changes/*.csv` | 135 | 会員マスタの変更分（入会・変更・退会、2026/12/1〜3 の3ファイル） | 31 |
| `sales/orders/*.csv.gz` | 約35万 | 注文ヘッダー（2025/1〜2026/11、月別23ファイル） | 6〜 |
| `sales/order_items/*.csv.gz` | 約62万 | 注文明細 | 6〜 |
| `app_events/app_events.json.gz` | 60,000 | モバイルアプリのイベントログ（JSON） | 9 |
| `reviews/reviews.csv` | 4,000 | 店舗の口コミ（日本語＋一部英語） | 23 |
| `telemetry/machine_telemetry.csv.gz` | 約14万 | エスプレッソマシンのセンサー値（毎時） | 27 |
| `manuals/*.md` | 6 | 社内マニュアル | 24, 26 |

> ⚠️ 氏名・メール・電話番号はすべてランダム生成された **架空のデータ** です（メールは `@example.com`、電話は `090-0000-xxxx`）。
