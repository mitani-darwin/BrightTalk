
class Post < ApplicationRecord
  extend FriendlyId
  friendly_id :title, use: :slugged

  belongs_to :user
  belongs_to :category, optional: true
  belongs_to :post_type, optional: true

  # 自動保存フラグ（バリデーション制御用）
  attr_accessor :auto_save

  has_many :post_tags, dependent: :destroy
  has_many :tags, through: :post_tags
  has_many :likes, dependent: :destroy
  has_many :comments, dependent: :destroy
  has_many :bookmarks, dependent: :destroy
  has_many :bookmarked_users, through: :bookmarks, source: :user

  # Active Storage for images
  has_many_attached :images
  # Active Storage for videos
  has_many_attached :videos
  # 一覧画面などで使うサムネイル画像（未設定時は本文の1枚目の画像を使う）
  has_one_attached :thumbnail

  THUMBNAIL_CONTENT_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze
  THUMBNAIL_MAX_SIZE = 10.megabytes

  # フォームの「サムネイルを削除」チェックボックス用
  attr_reader :remove_thumbnail

  def remove_thumbnail=(value)
    @remove_thumbnail = ActiveModel::Type::Boolean.new.cast(value)
  end

  before_save :purge_thumbnail_if_requested

  validates :title, presence: true, length: { maximum: 100 }, unless: :auto_saved_draft?
  validates :content, presence: true, unless: :auto_saved_draft?
  validates :purpose, presence: true, length: { maximum: 200 }, unless: :draft?
  validates :target_audience, presence: true, length: { maximum: 100 }, unless: :draft?
  validates :category_id, presence: true, unless: :draft?
  validates :post_type_id, presence: true, unless: :draft?
  validate :thumbnail_must_be_valid_image

  # 投稿状態のenum定義
  enum :status, {
    draft: 0,      # 下書き
    published: 1   # 公開済み
  }


  # 最新の投稿を取得するスコープ
  scope :recent, -> { order(created_at: :desc) }
  scope :published_posts, -> { where(status: :published) }
  scope :draft_posts, -> { where(status: :draft) }

  # デフォルトは公開状態
  after_initialize :set_default_status, if: :new_record?

  # 画像保存後にEXIF情報を削除（S3アップロード後に処理）
  after_commit :process_images_for_exif_removal, on: [ :create, :update ], unless: -> { Rails.env.test? }

  # 動画保存後に非同期でS3にアップロード
  after_commit :process_videos_for_async_upload, on: [ :create, :update ], unless: -> { Rails.env.test? }

  # Markdownを HTMLに変換（attachment:URLsを適切に処理）
  def content_as_html
    return "" if content.blank?
    ApplicationController.helpers.format_content_with_images(content, self)
  end

  # 同じ投稿者の前の投稿を取得
  def previous_post_by_author
    user.posts.published
        .where("created_at < ?", created_at)
        .order(created_at: :desc)
        .first if user.present?
  end

  # 同じ投稿者の次の投稿を取得
  def next_post_by_author
    user.posts.published
        .where("created_at > ?", created_at)
        .order(created_at: :asc)
        .first if user.present?
  end

  # 関連記事を取得（タグ、カテゴリ、投稿タイプで関連性を判定）
  def related_posts(limit: 6)
    # 自分の投稿は除外
    scope = Post.published.where.not(id: id).includes(:user, :category, :tags)
    
    # 同じタグを持つ投稿を優先して取得
    if tags.any?
      # 一致するタグの多い順に ID を取得（group 付きの count は Hash を返すため、ID の配列で扱う）
      tagged_ids = Post.published.where.not(id: id)
                       .joins(:post_tags)
                       .where(post_tags: { tag_id: tags.pluck(:id) })
                       .group("posts.id")
                       .order(Arel.sql("COUNT(post_tags.id) DESC, posts.created_at DESC"))
                       .limit(limit)
                       .pluck(:id)
      tagged_posts = scope.where(id: tagged_ids).index_by(&:id).values_at(*tagged_ids)

      return tagged_posts if tagged_posts.size >= limit

      # タグで見つからない場合は残り分をカテゴリで補完
      remaining_limit = limit - tagged_posts.size
      category_posts = scope.where(category: category)
                           .where.not(id: tagged_ids)
                           .order(created_at: :desc)
                           .limit(remaining_limit)
      
      return (tagged_posts + category_posts).uniq
    end
    
    # タグがない場合はカテゴリで検索
    if category.present?
      category_posts = scope.where(category: category)
                           .order(created_at: :desc)
                           .limit(limit)
      
      return category_posts if category_posts.count >= limit
      
      # カテゴリでも足りない場合は投稿タイプで補完
      remaining_limit = limit - category_posts.count
      type_posts = scope.where(post_type: post_type)
                       .where.not(id: category_posts.pluck(:id))
                       .order(created_at: :desc)
                       .limit(remaining_limit)
      
      return (category_posts + type_posts).uniq
    end
    
    # それでも足りない場合は最新の投稿を返す
    scope.order(created_at: :desc).limit(limit)
  end

  # 自動保存されたドラフトかどうかを判定
  def auto_saved_draft?
    draft? && auto_save == true
  end

  private

  def set_default_status
    self.status ||= :published
  end


  # 画像保存前の前処理（EXIF削除）
  def process_images_for_exif_removal
    targets = images.attachments.to_a
    targets << thumbnail.attachment if thumbnail.attached?
    return if targets.empty?

    targets.each do |attachment|
      next unless attachment.blob&.content_type&.start_with?("image/")
      next if attachment.blob.metadata["exif_removed"] == true

      begin
        Rails.logger.info "Processing image for EXIF removal: #{attachment.filename}"

        # 新しいblobを作成してEXIF削除を実行
        Tempfile.create([ "original_", File.extname(attachment.filename.to_s) ], binmode: true) do |original_tempfile|
          # S3から元の画像をダウンロード（直接ダウンロード）
          attachment.blob.service.download(attachment.blob.key) do |chunk|
            original_tempfile.write(chunk)
          end
          original_tempfile.rewind

          begin
            require "ruby-vips"
          rescue LoadError => e
            Rails.logger.warn "ruby-vips not available, skipping EXIF removal for #{attachment.filename}: #{e.message}"
            return
          end

          # ファイルの検証（この画像だけスキップし、残りの画像の処理は続ける）
          unless File.exist?(original_tempfile.path) && File.size(original_tempfile.path) > 0
            Rails.logger.error "Downloaded file is empty or missing for #{attachment.filename}"
            next
          end

          # ファイルの先頭バイトを確認してフォーマットを検証
          header = File.binread(original_tempfile.path, 12)
          if header.nil? || header.length < 4
            Rails.logger.error "File header is too short or empty for #{attachment.filename}"
            next
          end

          # PNG, JPEG, WebP のマジックバイトを確認
          is_png = header[0, 8] == "\x89PNG\r\n\x1A\n".b
          is_jpeg = header[0, 3] == "\xFF\xD8\xFF".b
          is_webp = header[0, 4] == "RIFF".b && header[8, 4] == "WEBP".b

          unless is_png || is_jpeg || is_webp
            Rails.logger.error "File format not supported or corrupted for #{attachment.filename}. Header: #{header.unpack('H*').first}"
            next
          end

          begin
            # Vipsで画像を読み込み（EXIFは自動的に読み込まれる）
            image = Vips::Image.new_from_file(original_tempfile.path, access: :sequential)
          rescue Vips::Error => e
            Rails.logger.error "Failed to load image with ruby-vips for #{attachment.filename}: #{e.message}"
            Rails.logger.error "File size: #{File.size(original_tempfile.path)} bytes"
            Rails.logger.error "File path: #{original_tempfile.path}"
            
            # ファイルの最初の数バイトをログに出力してデバッグ
            File.open(original_tempfile.path, 'rb') do |file|
              sample = file.read(32)
              Rails.logger.error "File sample (hex): #{sample.unpack('H*').first}"
            end
            next
          end

          # EXIFを完全に削除して新しい画像を作成
          Tempfile.create([ "vips_processed_", File.extname(attachment.filename.to_s) ]) do |processed_tempfile|
            # オプションでEXIFを削除してファイルに書き込み
            write_options = { strip: true }

            # ファイル形式に応じて最適な書き込みオプションを設定
            case attachment.content_type
            when "image/jpeg"
              write_options.merge!({ Q: 95, optimize_coding: true, strip: true })
            when "image/png"
              write_options.merge!({ compression: 6, strip: true })
            when "image/webp"
              write_options.merge!({ Q: 95, strip: true })
            end

            # 処理済み画像を書き込み
            image.write_to_file(processed_tempfile.path, **write_options)

            # 新しいチェックサムを計算（base64形式でActive Storageが期待する形式）
            new_checksum = Digest::MD5.file(processed_tempfile.path).base64digest
            processed_data_size = File.size(processed_tempfile.path)

            # S3に処理済み画像をアップロード
            if attachment.blob.service.respond_to?(:upload)
              File.open(processed_tempfile.path, "rb") do |file|
                attachment.blob.service.upload(
                  attachment.blob.key,
                  file,
                  checksum: new_checksum,
                  content_type: attachment.content_type
                )
              end
            end

            # blobのメタデータを更新（S3アップロード後）
            attachment.blob.update!(
              checksum: new_checksum,
              byte_size: processed_data_size,
              metadata: attachment.blob.metadata.merge("exif_removed" => true, "processed_by" => "ruby-vips")
            )

            Rails.logger.info "EXIF情報をruby-vipsで削除完了: #{attachment.filename}"
          end
        end

      rescue => e
        Rails.logger.error "ruby-vipsによるEXIF削除中にエラーが発生しました (#{attachment.blob&.filename}): #{e.class.name}: #{e.message}"
        Rails.logger.error "Stack trace: #{e.backtrace.first(3).join(", ")}"
      end
    end
  end

  def thumbnail_must_be_valid_image
    return unless thumbnail.attached?

    unless THUMBNAIL_CONTENT_TYPES.include?(thumbnail.blob.content_type)
      errors.add(:thumbnail, "はPNG・JPEG・WebP・GIF形式の画像を選択してください")
    end
    if thumbnail.blob.byte_size > THUMBNAIL_MAX_SIZE
      errors.add(:thumbnail, "のサイズは#{THUMBNAIL_MAX_SIZE / 1.megabyte}MB以下にしてください")
    end
  end

  def purge_thumbnail_if_requested
    return unless remove_thumbnail && thumbnail.attached?
    # 新しいサムネイルが同時に選択された場合は置き換えを優先する
    return if attachment_changes["thumbnail"].present?

    # nil を代入すると保存後に添付が外れ、コミット後に blob が削除される（保存失敗時は何も消えない）
    self.thumbnail = nil
  end

  # 動画保存後の非同期S3アップロード処理
  def process_videos_for_async_upload
    return unless videos.attached?

    videos.each do |attachment|
      next unless attachment.blob&.content_type&.start_with?("video/")
      next if attachment.blob.metadata["async_upload_completed"] == true

      begin
        Rails.logger.info "Processing video for async s3 upload: #{attachment.filename}"

        # 非同期ジョブをエンキュー
        VideoUploadJob.perform_later(attachment)

        Rails.logger.info "VideoUploadJob enqueued for: #{attachment.filename}"

      rescue => e
        Rails.logger.error "動画の非同期アップロードジョブのエンキュー中にエラーが発生しました (#{attachment.blob&.filename}): #{e.class.name}: #{e.message}"
        Rails.logger.error "Stack trace: #{e.backtrace.first(3).join(", ")}"
      end
    end
  end
end
