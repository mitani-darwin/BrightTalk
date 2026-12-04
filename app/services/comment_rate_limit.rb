# 同じユーザーによるコメントの連投を制限する（DB の投稿履歴で判定し、外部サービスは使わない）
class CommentRateLimit
  # 期間 => その期間に投稿できる最大件数
  LIMITS = {
    1.minute => 1,
    1.hour => 10
  }.freeze

  def initialize(user, limits: LIMITS, now: Time.current)
    @user = user
    @limits = limits
    @now = now
  end

  # 制限を超えているか（超えていれば次の投稿を拒否する）
  def exceeded?
    @limits.any? do |period, max_count|
      @user.comments.where(created_at: (@now - period)..).count >= max_count
    end
  end
end
