require "test_helper"

class UserCommentsOnMyPageTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:test_user)
    @another_user = users(:another_user)
    @post = posts(:first_post)
  end

  test "マイページに自分のコメントが新しい順に、記事へのリンクつきで表示されること" do
    Comment.create!(content: "古いほうのコメント", user: @user, post: @post, created_at: 2.days.ago)
    Comment.create!(content: "新しいほうのコメント", user: @user, post: @post, created_at: 1.day.ago)
    Comment.create!(content: "他人のコメント", user: @another_user, post: @post)
    sign_in @user

    get user_path(@user)
    assert_response :success
    assert_select "#my-comments", text: /あなたのコメント/
    assert_select "#my-comments a[href='#{post_path(@post, anchor: "comments")}']"
    body = css_select("#my-comments").text
    assert_operator body.index("新しいほうのコメント"), :<, body.index("古いほうのコメント")
    assert_not_includes body, "他人のコメント"
  end

  test "通報で非表示になった自分のコメントは、その旨とあわせて表示されること" do
    Comment.create!(content: "非表示のコメント", user: @user, post: @post, hidden_at: Time.current)
    sign_in @user

    get user_path(@user)
    assert_select "#my-comments", text: /非表示のコメント/
    assert_select "#my-comments", text: /他の人には表示されていません/
  end

  test "コメントが無ければその旨を表示すること" do
    sign_in @user

    get user_path(@user)
    assert_select "#my-comments", text: /まだコメントがありません/
  end

  test "コメントが10件を超えたらページを分けること" do
    11.times { |i| Comment.create!(content: "コメント#{i}", user: @user, post: @post, created_at: i.hours.ago) }
    sign_in @user

    get user_path(@user)
    assert_select "#my-comments li[id^=my-comments-]", 10

    get user_path(@user, comments_page: 2)
    assert_select "#my-comments li[id^=my-comments-]", 1
    assert_select "#my-comments", text: /コメント10/
  end

  test "他の人のページにはコメント一覧を表示しないこと" do
    Comment.create!(content: "見られたくないコメント", user: @another_user, post: @post)
    sign_in @user

    get user_path(@another_user)
    assert_response :success
    assert_select "#my-comments", count: 0
    assert_select "#received-comments", count: 0
    assert_no_match "見られたくないコメント", response.body
  end

  test "自分の投稿についたコメントを、書いた人つきですべて表示すること" do
    other_post = Post.where.not(user: @user).first
    Comment.create!(content: "他の人からのコメント", user: @another_user, post: @post)
    Comment.create!(content: "通報されたコメント", user: @another_user, post: @post, hidden_at: Time.current)
    Comment.create!(content: "自分の記事への自分のコメント", user: @user, post: @post)
    Comment.create!(content: "他人の記事へのコメント", user: @user, post: other_post)
    sign_in @user

    get user_path(@user)
    received = css_select("#received-comments").text
    assert_includes received, "あなたの投稿へのコメント"
    assert_includes received, "他の人からのコメント"
    assert_includes received, @another_user.name
    assert_includes received, "通報されたコメント"
    assert_includes received, "自分の記事への自分のコメント"
    assert_not_includes received, "他人の記事へのコメント"
    assert_select "#received-comments", text: /3件/
  end

  test "自分の投稿についたコメントは20件ごとにページを分けること" do
    21.times { |i| Comment.create!(content: "届いたコメント#{i}", user: @another_user, post: @post, created_at: i.hours.ago) }
    sign_in @user

    get user_path(@user)
    assert_select "#received-comments li[id^=received-comments-]", 20

    get user_path(@user, received_comments_page: 2)
    assert_select "#received-comments li[id^=received-comments-]", 1
    assert_select "#received-comments", text: /届いたコメント20/
  end
end
