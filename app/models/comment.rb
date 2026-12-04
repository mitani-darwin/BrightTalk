class Comment < ApplicationRecord
  # この件数の通報が集まったら自動で非表示にする
  HIDE_REPORTS_THRESHOLD = 3

  belongs_to :user
  belongs_to :post
  has_many :reports, class_name: "CommentReport", dependent: :delete_all

  validates :content, presence: true, length: { maximum: 500 }

  # 表示順スコープ（新しい順）
  scope :ordered_for_display, -> { order(created_at: :desc) }
  # 通報により非表示になっていないコメント
  scope :visible, -> { where(hidden_at: nil) }

  def hidden?
    hidden_at.present?
  end

  def reported_by?(user)
    user.present? && reports.exists?(user_id: user.id)
  end

  # 通報が規定数に達していれば非表示にする
  def hide_if_reported!
    return if hidden?
    return if reports.count < HIDE_REPORTS_THRESHOLD

    update_column(:hidden_at, Time.current)
    Rails.logger.info("[CommentReport] 通報が#{HIDE_REPORTS_THRESHOLD}件に達したためコメントを非表示にしました comment_id=#{id}")
  end
end
