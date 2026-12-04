require "test_helper"

class CommentRateLimitTest < ActiveSupport::TestCase
  setup do
    @user = users(:test_user)
    @post = posts(:first_post)
  end

  def comment_at(time)
    Comment.create!(content: "コメント", user: @user, post: @post, created_at: time)
  end

  test "コメントが無ければ制限にかからないこと" do
    assert_not CommentRateLimit.new(@user).exceeded?
  end

  test "直近1分以内にコメントしていれば制限にかかること" do
    comment_at(30.seconds.ago)
    assert CommentRateLimit.new(@user).exceeded?
  end

  test "1分より前のコメントだけなら制限にかからないこと" do
    comment_at(2.minutes.ago)
    assert_not CommentRateLimit.new(@user).exceeded?
  end

  test "直近1時間に10件コメントしていれば制限にかかること" do
    9.times { |i| comment_at((i + 2).minutes.ago) }
    assert_not CommentRateLimit.new(@user).exceeded?

    comment_at(20.minutes.ago)
    assert CommentRateLimit.new(@user).exceeded?
  end

  test "1時間より前のコメントは数えないこと" do
    10.times { |i| comment_at((61 + i).minutes.ago) }
    assert_not CommentRateLimit.new(@user).exceeded?
  end
end
