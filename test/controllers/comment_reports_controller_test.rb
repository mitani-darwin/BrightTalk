require "test_helper"

class CommentReportsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @author = users(:test_user)
    @reporter = users(:another_user)
    @post = posts(:first_post)
    @comment = Comment.create!(content: "通報されるコメント", user: @author, post: @post)
  end

  test "ログインユーザーは他人のコメントを通報できること" do
    sign_in @reporter

    assert_difference("CommentReport.count", 1) do
      post post_comment_report_path(@post, @comment)
    end
    assert_redirected_to post_path(@post, anchor: "comments")
    follow_redirect!
    assert_match "コメントを通報しました", response.body
    assert_match "通報済み", response.body
  end

  test "未ログインでは通報できないこと" do
    assert_no_difference("CommentReport.count") do
      post post_comment_report_path(@post, @comment)
    end
    assert_redirected_to new_user_session_path
  end

  test "同じコメントを2回通報することはできないこと" do
    sign_in @reporter
    post post_comment_report_path(@post, @comment)

    assert_no_difference("CommentReport.count") do
      post post_comment_report_path(@post, @comment)
    end
    follow_redirect!
    assert_match "このコメントはすでに通報しています", response.body
  end

  test "自分のコメントは通報できないこと" do
    sign_in @author

    assert_no_difference("CommentReport.count") do
      post post_comment_report_path(@post, @comment)
    end
    follow_redirect!
    assert_match "自分のコメントは通報できません", response.body
  end

  test "3人から通報されたコメントは非表示になること" do
    reporters = [ @reporter ] + 2.times.map { |i| User.create!(name: "通報者#{i}", email: "reporter#{i}@example.com", confirmed_at: Time.current) }

    reporters.each_with_index do |reporter, i|
      sign_in reporter
      post post_comment_report_path(@post, @comment)
      assert_equal i == 2, @comment.reload.hidden?, "#{i + 1}件目の通報後"
      sign_out reporter
    end

    get post_path(@post)
    assert_no_match "通報されるコメント", response.body
  end

  test "非表示になったコメントはそれ以上通報できないこと" do
    @comment.update!(hidden_at: Time.current)
    sign_in @reporter

    assert_no_difference("CommentReport.count") do
      post post_comment_report_path(@post, @comment)
    end
    assert_response :not_found
  end
end
