# 読者によるコメントの通報（1人1コメントにつき1回まで）
# 通報が Comment::HIDE_REPORTS_THRESHOLD 件集まったコメントは自動で非表示にする
class CommentReport < ApplicationRecord
  belongs_to :comment
  belongs_to :user

  validates :user_id, uniqueness: { scope: :comment_id, message: "このコメントはすでに通報しています" }
  validate :cannot_report_own_comment

  after_create :hide_comment_if_needed

  private

  def cannot_report_own_comment
    errors.add(:base, "自分のコメントは通報できません") if comment && comment.user_id == user_id
  end

  def hide_comment_if_needed
    comment.hide_if_reported!
  end
end
