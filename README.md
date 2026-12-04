# BrightTalk

BrightTalk は、開発の知見や日々の学びを記事として投稿・共有するブログプラットフォームです（本番: https://www.brighttalk.jp ）。
Ruby on Rails 8.1 で作られており、ログインはパスキー（WebAuthn）のみ、画面は Tailwind CSS で統一しています。

## 主な機能

### 記事の投稿・閲覧
- Markdown で記事を書けるエディタ（CodeMirror 6）。下書きの自動保存と、下書き／公開の切り替えに対応しています。
- 記事には「目的」「対象読者」「要点」などの項目と、投稿タイプ・カテゴリー・タグを付けられます。
- 画像・動画は1つの記事に複数添付できます（ActiveStorage + S3）。
  - 画像は投稿時に EXIF（撮影位置などの情報）を取り除きます（ruby-vips）。
  - 動画は 100MB 未満なら通常の直接アップロード、100MB 以上なら S3 の分割アップロードで送ります。
- 記事一覧ではキーワード検索とカテゴリー・タグによる絞り込みができます。記事詳細には目次、読了時間、同じ著者の前後の記事、関連記事を表示します。
- いいね・ブックマーク、ユーザーごとの記事一覧とプロフィール（アバター・ヘッダー画像・SNS リンク）があります。

### ログイン
- ログインはパスキー（WebAuthn）のみです。メールアドレスとパスワードによるログインはありません。
- 新規登録ではメールアドレスの確認を行い、そのあとパスキーを登録します（Devise + `webauthn` gem）。

### コメントと誹謗中傷対策
ログインしているユーザーは、Web ブラウザ・iOS アプリのどちらからでもコメントを書き、自分のコメントを削除できます。誹謗中傷対策には AI や外部サービスを使わず、次の仕組みを組み合わせています。

| 対策 | 内容 | 主な実装 |
|---|---|---|
| NG ワード | `config/comment_ng_words.yml` の語を含むコメントを拒否します。表記ゆれ（全角/半角、カタカナ/ひらがな、空白や記号）はならしてから照合します。 | `CommentModeration` |
| 通報と自動非表示 | 読者は他人のコメントを通報できます（1人1回）。3人から通報されたコメントは自動で非表示になり、書いた本人にだけ理由つきで表示されます。 | `CommentReport` |
| 連投制限 | 同じユーザーのコメントは 1分に1件・1時間に10件までです。 | `CommentRateLimit` |
| 接続元の制限 | 日本の IP アドレスからのみ投稿できます。VPN やクラウド事業者の IP アドレスからは投稿できません（本番のみ有効）。 | `CommentIpRestriction` |
| IP アドレスの記録 | 書く人の IP アドレスを入力欄の下に表示し、コメントと一緒に記録します（他の人には表示しません）。 | `comments.client_ip` |

NG ワードは部分一致で判定します。「ばか」（→「ばかり」）のように普通の文章にも現れる語は登録しないでください。

### フィード・API・サイトマップ
- RSS / Atom: `GET /feeds/rss`、`GET /feeds/atom`（`/rss.xml`、`/atom.xml` でも取得できます）
- 記事一覧 API: `GET /posts.json`（クエリ: `category_id`、`post_type_id`、`date_range`）
- サイトマップ: `GET /sitemap.xml`（キャッシュが24時間より古ければ再生成します。手動で更新するときは `bundle exec rake sitemap:refresh`）
- お問い合わせフォーム（Amazon SES でメール送信）

## 技術スタック

| 分類 | 使用技術 |
|---|---|
| 言語 | Ruby 3.4.13 / JavaScript |
| フレームワーク | Ruby on Rails 8.1 |
| フロントエンド | Vite（vite_rails）+ Stimulus + Turbo |
| CSS | Tailwind CSS v4（tailwindcss-rails）、Font Awesome |
| エディタ / 動画 | CodeMirror 6 / Video.js |
| 認証 | Devise + WebAuthn（パスキー） |
| データベース | SQLite（Solid Queue・Solid Cache・Solid Cable も SQLite を使うため Redis は不要） |
| ファイル保存 | Amazon S3（ActiveStorage）、CloudFront |
| 画像処理 | ruby-vips + image_processing |
| メール | Amazon SES（mail-ses） |
| インフラ / デプロイ | Terraform（AWS）、Kamal |
| CI | GitHub Actions |

## セットアップ

### 必要なもの
- macOS または Linux
- Ruby 3.4.13（`.ruby-version`）
- Node.js と npm
- libvips（macOS: `brew install vips` / Ubuntu: `sudo apt install libvips`）

### 手順
```bash
git clone https://github.com/mitani-darwin/BrightTalk.git
cd BrightTalk
bundle install
npm install
bin/rails db:prepare   # データベースの作成とマイグレーション
bin/rails db:seed      # 投稿タイプなどのマスターデータを投入
```

### 開発サーバーの起動
```bash
bundle exec foreman start -f Procfile.dev
```
Rails（ポート 3000）、Vite（ポート 3036）、Tailwind CSS の監視がまとめて起動します。http://localhost:3000 を開いてください。

Vite が動いていないと JavaScript（Turbo など）が読み込まれず、ログアウトなどが正しく動きません。個別に起動する場合は、次の3つをすべて起動してください。

```bash
bin/rails server
bin/vite dev --port 3036 --strictPort
bin/rails tailwindcss:watch
```

### 設定と秘密情報
- `RAILS_MASTER_KEY`: `config/credentials.yml.enc` の復号に使います。
- `AWS_ACCESS_KEY_ID`、`AWS_SECRET_ACCESS_KEY`、`AWS_REGION`: 開発環境でも S3（ActiveStorage）と SES を使います。
  - S3 を用意できない場合は、`config/environments/development.rb` の `config.active_storage.service` を `:local` に変えてください。
- `GOOGLE_ANALYTICS_ID`: 任意です。
- パスキーの RP ID と許可するオリジンは `config/initializers/webauthn.rb` に書いてあります（開発: `localhost`、本番: `www.brighttalk.jp`）。別のドメインで動かす場合は書き換えてください。
- コメントの接続元制限は `COMMENT_IP_RESTRICTION=true/false` で切り替えられます（既定では本番のみ有効）。
- 秘密情報は Git にコミットしないでください。

## テスト

```bash
bin/rails test                 # モデル・コントローラー・結合テスト
bin/rails test:system          # ブラウザを使うシステムテスト（Capybara + Selenium）
npm test                       # JavaScript のテスト（プレーンな Node スクリプト）
npx playwright install --with-deps   # JavaScript のテストの初回のみ
```

- テスト環境ではファイルをローカルディスクに保存するので、S3 は不要です。
- システムテストの前には、テスト環境用のアセットをビルドしてください。

  ```bash
  RAILS_ENV=test bin/vite build
  RAILS_ENV=test bin/rails tailwindcss:build
  ```
- `test/` 直下などにある `test_*.rb` や `*.html` は過去の不具合調査で使った一時ファイルで、`bin/rails test` では実行されません。

### Lint・静的解析
```bash
bundle exec rubocop
bundle exec brakeman
scripts/check_no_bootstrap_in_tw.sh   # ビューに Bootstrap のクラスが混ざっていないかを確認
```

CI（`.github/workflows/ci.yml`）では、JavaScript のテスト、Bootstrap クラスのチェック、Rails のテスト、RuboCop を実行します。

## デプロイと運用

```bash
kamal setup    # 初回のみ
kamal deploy   # 以降の更新
```

- 設定は `config/deploy.yml` にあります。秘密情報として `RAILS_MASTER_KEY`、`SECRET_KEY_BASE`、`AWS_ACCESS_KEY_ID`、`AWS_SECRET_ACCESS_KEY` が必要です。
- AWS のリソース（VPC、EC2、S3、CloudFront、ACM など）は `terraform/` で管理しています。S3 の分割アップロードで中断したパートは、lifecycle ルールで3日後に削除されます。
- コメントの接続元制限には IP 範囲リストが必要です。初回のデプロイ後に次のコマンドで取得してください。リストが無いと、誰もコメントできません。

  ```bash
  kamal app exec "bin/rails ip_ranges:update"
  ```

本番では、次の処理が `config/recurring.yml` に従って毎日自動で実行されます。

| 時刻 | 処理 |
|---|---|
| 4:00 | どの記事にも添付されないまま残ったファイルの削除（`PurgeUnattachedBlobsJob`） |
| 5:00 | IP 範囲リストの更新（`IpRangeUpdateJob`） |

ストレージの棚卸しは `bin/rails storage:audit` で確認でき（読み取り専用）、`CONFIRM=yes bin/rails storage:cleanup` で削除候補を消せます。

## ディレクトリ構成（主なもの）

```
app/
  controllers/     # posts / comments / comment_reports / passkey_* / multipart_uploads など
  models/          # Post, Comment, CommentReport, User, WebauthnCredential など
  services/        # コメント審査・IP 判定・S3 分割アップロード・ストレージ整理
  jobs/            # VideoUploadJob, IpRangeUpdateJob, PurgeUnattachedBlobsJob
  javascript/      # Stimulus コントローラー、passkey.js、multipart_upload.js
  frontend/        # Vite のエントリーポイントとスタイル
  views/           # Tailwind CSS のビュー（レイアウトは layouts/application.html.erb のみ）
config/
  routes/          # ルーティング（config/routes.rb から読み込み）
  comment_ng_words.yml
  hosting_ip_ranges.yml
  deploy.yml
terraform/         # AWS のインフラ定義
docs/              # 設計メモ・調査資料
```

開発者向けの詳しい説明（アーキテクチャ、注意点）は [CLAUDE.md](CLAUDE.md) にまとめています。

## ライセンス

MIT License。詳しくは [LICENSE](LICENSE) を参照してください。
