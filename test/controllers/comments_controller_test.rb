
require "test_helper"

class CommentsControllerTest < ActionDispatch::IntegrationTest
  def setup
    @user = users(:test_user)
    @another_user = users(:another_user)
    @post = posts(:first_post)
    @ios_headers = { "X-Client-Platform" => "BrightTalk-iOS" }
    # 連投制限にかからないよう、既存コメントは1日前に書いたものにしておく
    @comment = Comment.create!(
      content: "テストコメント",
      user: @user,
      post: @post,
      created_at: 1.day.ago
    )
  end

  test "ログインユーザーがコメントを作成できること" do
    sign_in @user

    assert_difference("Comment.count", 1) do
      post post_comments_path(@post), params: {
        comment: {
          content: "新しいコメント"
        }
      }, headers: @ios_headers
    end

    assert_redirected_to @post
    follow_redirect!
    assert_match "新しいコメント", response.body
  end

  test "未ログインユーザーはコメントを作成できないこと" do
    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: {
        comment: {
          content: "未ログインコメント"
        }
      }, headers: @ios_headers
    end

    assert_redirected_to new_user_session_path
  end

  test "無効なデータでコメント作成が失敗すること" do
    sign_in @user

    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: {
        comment: {
          content: "" # 空のコンテンツ
        }
      }, headers: @ios_headers
    end

    # CommentsControllerではリダイレクトでエラーを処理しているため
    assert_redirected_to @post
    follow_redirect!
    assert_match "コメントの投稿に失敗しました", response.body
  end

  test "コメント作成者がコメントを削除できること" do
    sign_in @user

    assert_difference("Comment.count", -1) do
      delete post_comment_path(@post, @comment), headers: @ios_headers
    end

    assert_redirected_to @post
  end

  test "他人のコメントは削除できないこと" do
    sign_in @user
    other_comment = Comment.create!(
      content: "他人のコメント",
      user: @another_user,
      post: @post
    )

    assert_no_difference("Comment.count") do
      delete post_comment_path(@post, other_comment), headers: @ios_headers
    end

    assert_redirected_to @post
    follow_redirect!
    assert_match "コメントの削除権限がありません", response.body
  end

  test "未ログインユーザーはコメントを削除できないこと" do
    assert_no_difference("Comment.count") do
      delete post_comment_path(@post, @comment), headers: @ios_headers
    end

    assert_redirected_to new_user_session_path
  end

  test "存在しないコメントの削除で404エラーになること" do
    sign_in @user

    delete post_comment_path(@post, 99999), headers: @ios_headers
    assert_response :not_found
  end

  test "長すぎるコメントは作成できないこと" do
    sign_in @user

    long_content = "a" * 501 # 500文字制限を超える

    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: {
        comment: {
          content: long_content
        }
      }, headers: @ios_headers
    end

    # CommentsControllerではリダイレクトでエラーを処理
    assert_redirected_to @post
    follow_redirect!
    assert_match "コメントの投稿に失敗しました", response.body
  end

  test "HTMLタグがエスケープされること" do
    sign_in @user

    malicious_content = "<script>alert('XSS')</script>安全なコメント"

    post post_comments_path(@post), params: {
      comment: {
        content: malicious_content
      }
    }, headers: @ios_headers

    assert_redirected_to @post
    follow_redirect!
    # HTMLタグがエスケープされているかチェック
    assert_match "&lt;script&gt;", response.body  # エスケープされたスクリプトタグ
    assert_no_match "<script>alert('XSS')</script>", response.body  # エスケープされていない悪意のあるスクリプト
    assert_match "安全なコメント", response.body
  end

  test "存在しない投稿にコメントを作成しようとして404エラーになること" do
    sign_in @user

    # 存在しない投稿IDでコメント作成を試行
    post "/posts/99999/comments", params: {
      comment: {
        content: "存在しない投稿へのコメント"
      }
    }, headers: @ios_headers
    assert_response :not_found
  end

  test "存在しない投稿のコメントを削除しようとして404エラーになること" do
    sign_in @user

    # 存在しない投稿IDでコメント削除を試行
    delete "/posts/99999/comments/#{@comment.id}", headers: @ios_headers
    assert_response :not_found
  end

  test "正常なコメント作成時にフラッシュメッセージが表示されること" do
    sign_in @user

    post post_comments_path(@post), params: {
      comment: {
        content: "正常なコメント"
      }
    }, headers: @ios_headers

    assert_redirected_to @post
    follow_redirect!
    assert_match "コメントが投稿されました", response.body
  end

  test "コメント削除時にフラッシュメッセージが表示されること" do
    sign_in @user

    delete post_comment_path(@post, @comment), headers: @ios_headers

    assert_redirected_to @post
    follow_redirect!
    assert_match "コメントが削除されました", response.body
  end

  test "Deviseヘルパーでのログイン確認" do
    # Deviseのsign_inヘルパーが正しく動作することを確認
    sign_in @user

    # ログイン状態でコメント作成
    post post_comments_path(@post), params: {
      comment: {
        content: "Deviseヘルパーテスト"
      }
    }, headers: @ios_headers

    assert_redirected_to @post

    # コメントが正しく作成されたか確認
    comment = Comment.last
    assert_equal @user, comment.user
    assert_equal "Deviseヘルパーテスト", comment.content
  end

  test "fixtureデータの整合性確認" do
    # fixtureのユーザーとコメントの関連が正しいか確認
    assert_equal @user, @comment.user
    assert_equal @post, @comment.post
    assert @comment.persisted?

    # another_userが異なるユーザーであることを確認
    assert_not_equal @user, @another_user
  end

  test "コメント作成時にuser_idが正しく設定されること" do
    sign_in @user

    post post_comments_path(@post), params: {
      comment: {
        content: "ユーザーIDテスト"
      }
    }, headers: @ios_headers

    comment = Comment.last
    assert_equal @user.id, comment.user_id
    assert_equal @post.id, comment.post_id
  end

  test "コメント削除の権限チェックが正しく動作すること" do
    # 他のユーザーのコメントを作成
    other_comment = Comment.create!(
      content: "別ユーザーのコメント",
      user: @another_user,
      post: @post
    )

    sign_in @user

    # 自分のコメントは削除できる
    assert_difference("Comment.count", -1) do
      delete post_comment_path(@post, @comment), headers: @ios_headers
    end

    # 他人のコメントは削除できない（権限チェック）
    assert_no_difference("Comment.count") do
      delete post_comment_path(@post, other_comment), headers: @ios_headers
    end

    assert_redirected_to @post
  end

  test "存在する投稿の存在しないコメント削除で404エラーになること" do
    sign_in @user

    # 存在する投稿だが存在しないコメントIDで削除を試行
    delete post_comment_path(@post, 99999), headers: @ios_headers
    assert_response :not_found
  end

  test "URLパラメータでの404エラーテスト" do
    sign_in @user

    # 直接URLで存在しないリソースにアクセス
    delete "/posts/#{@post.id}/comments/99999", headers: @ios_headers
    assert_response :not_found

    # 存在しない投稿の存在しないコメント
    delete "/posts/99999/comments/99999", headers: @ios_headers
    assert_response :not_found
  end
  test "Webブラウザ（iOSヘッダーなし）からもコメントを作成できること" do
    sign_in @user

    assert_difference("Comment.count", 1) do
      post post_comments_path(@post), params: {
        comment: {
          content: "Webからのコメント"
        }
      }
    end

    assert_redirected_to @post
    follow_redirect!
    assert_match "Webからのコメント", response.body
  end

  test "slug を持つ記事（URL が slug）にもコメントを作成・削除できること" do
    @post.update_column(:slug, "slugged-post")
    sign_in @user

    assert_difference("Comment.count", 1) do
      post post_comments_path(@post), params: { comment: { content: "slug 記事へのコメント" } }
    end
    assert_equal "/posts/slugged-post/comments", post_comments_path(@post)
    assert_redirected_to @post

    assert_difference("Comment.count", -1) do
      delete post_comment_path(@post, @comment)
    end
    assert_redirected_to @post
  end

  test "コメントが新しい順に表示されること" do
    @comment.update!(created_at: 2.days.ago)
    Comment.create!(content: "新しいほうのコメント", user: @another_user, post: @post)

    get post_path(@post)
    assert_response :success
    assert_operator response.body.index("新しいほうのコメント"), :<, response.body.index("テストコメント")
  end

  test "Webブラウザからも自分のコメントを削除できること" do
    sign_in @user

    assert_difference("Comment.count", -1) do
      delete post_comment_path(@post, @comment)
    end

    assert_redirected_to @post
  end

  test "Webブラウザの記事ページにコメントフォームが表示されること" do
    sign_in @user

    get post_path(@post)
    assert_response :success
    assert_select "textarea[name='comment[content]']"
    assert_no_match "iOSアプリからのみ利用できます", response.body
  end

  test "IP制限が有効なとき、日本国内の一般回線からはコメントを作成できること" do
    with_comment_ip_restriction do
      sign_in @user

      assert_difference("Comment.count", 1) do
        post post_comments_path(@post), params: { comment: { content: "国内からのコメント" } },
                                         env: { "REMOTE_ADDR" => "203.0.113.1" }
      end
      assert_redirected_to @post
    end
  end

  test "IP制限が有効なとき、日本国外からはコメントを作成できないこと" do
    with_comment_ip_restriction do
      sign_in @user

      assert_no_difference("Comment.count") do
        post post_comments_path(@post), params: { comment: { content: "国外からのコメント" } },
                                         env: { "REMOTE_ADDR" => "203.0.113.2" }
      end
      assert_redirected_to @post
      follow_redirect!
      assert_match "日本国外からはコメントを投稿できません", response.body
    end
  end

  test "IP制限が有効なとき、VPN（クラウド事業者）経由ではコメントを作成できないこと" do
    with_comment_ip_restriction do
      sign_in @user

      assert_no_difference("Comment.count") do
        post post_comments_path(@post), params: { comment: { content: "VPNからのコメント" } },
                                         env: { "REMOTE_ADDR" => "203.0.113.3" }
      end
      follow_redirect!
      assert_match "VPN・プロキシ経由ではコメントを投稿できません", response.body
    end
  end

  test "IP制限が有効なとき、IP範囲リストが無ければコメントを作成できないこと" do
    with_comment_ip_restriction(databases: { japan: nil, hosting: nil }) do
      sign_in @user

      assert_no_difference("Comment.count") do
        post post_comments_path(@post), params: { comment: { content: "判定不可のコメント" } },
                                         env: { "REMOTE_ADDR" => "203.0.113.1" }
      end
      follow_redirect!
      assert_match "接続元を確認できなかったため", response.body
    end
  end

  test "IP制限が有効でも、国外から自分のコメントは削除できること" do
    with_comment_ip_restriction do
      sign_in @user

      assert_difference("Comment.count", -1) do
        delete post_comment_path(@post, @comment), env: { "REMOTE_ADDR" => "203.0.113.2" }
      end
    end
  end

  test "NG ワードを含むコメントは作成できないこと" do
    sign_in @user

    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: { comment: { content: "こんな記事を書くやつは消えろ" } }
    end
    assert_redirected_to @post
    follow_redirect!
    assert_match "誹謗中傷にあたる可能性のある表現が含まれているため", response.body
  end

  test "表記を変えた NG ワードを含むコメントも作成できないこと" do
    sign_in @user

    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: { comment: { content: "ｷﾓｲ記事" } }
    end
    follow_redirect!
    assert_match "誹謗中傷にあたる可能性のある表現が含まれているため", response.body
  end

  test "記事内容への批判コメントは作成できること" do
    sign_in @user

    assert_difference("Comment.count", 1) do
      post post_comments_path(@post), params: { comment: { content: "この手順は古いバージョンでは動かないと思います" } }
    end
  end

  test "コメント入力欄の下に投稿者の IP アドレスが表示されること" do
    sign_in @user

    get post_path(@post), env: { "REMOTE_ADDR" => "198.51.100.7" }
    assert_select "#comments form", text: /あなたの IP アドレス: 198\.51\.100\.7/
  end

  test "コメントと一緒に投稿者の IP アドレスが保存されること" do
    sign_in @user

    post post_comments_path(@post), params: { comment: { content: "IP 記録のテスト" } },
                                     env: { "REMOTE_ADDR" => "198.51.100.7" }
    assert_equal "198.51.100.7", Comment.last.client_ip
  end

  test "1分以内に続けてコメントすることはできないこと" do
    sign_in @user

    assert_difference("Comment.count", 1) do
      post post_comments_path(@post), params: { comment: { content: "1件目" } }
    end
    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: { comment: { content: "2件目" } }
    end
    follow_redirect!
    assert_match "短時間に続けてコメントすることはできません", response.body
  end

  test "1分たてば次のコメントを投稿できること" do
    sign_in @user
    post post_comments_path(@post), params: { comment: { content: "1件目" } }

    travel 61.seconds do
      assert_difference("Comment.count", 1) do
        post post_comments_path(@post), params: { comment: { content: "2件目" } }
      end
    end
  end

  test "1時間に10件を超えてコメントすることはできないこと" do
    10.times { |i| Comment.create!(content: "過去のコメント#{i}", user: @user, post: @post, created_at: (i + 2).minutes.ago) }
    sign_in @user

    assert_no_difference("Comment.count") do
      post post_comments_path(@post), params: { comment: { content: "11件目" } }
    end
    follow_redirect!
    assert_match "短時間に続けてコメントすることはできません", response.body
  end

  test "連投制限は他のユーザーのコメントには影響しないこと" do
    Comment.create!(content: "直前のコメント", user: @another_user, post: @post)
    sign_in @user

    assert_difference("Comment.count", 1) do
      post post_comments_path(@post), params: { comment: { content: "別ユーザーのコメント" } }
    end
  end

  test "通報で非表示になったコメントは他の人には表示されず、件数にも含まれないこと" do
    @comment.update!(hidden_at: Time.current)
    sign_in @another_user

    get post_path(@post)
    assert_no_match "テストコメント", response.body
    assert_select "#comments h2", text: /0件/
  end

  test "通報で非表示になった自分のコメントは、本人には理由つきで表示されること" do
    @comment.update!(hidden_at: Time.current)
    sign_in @user

    get post_path(@post)
    assert_match "テストコメント", response.body
    assert_match "このコメントは他の人には表示されていません", response.body
  end

  test "他人のコメントには通報ボタンが表示され、自分のコメントには表示されないこと" do
    other_comment = Comment.create!(content: "他人のコメント", user: @another_user, post: @post)
    sign_in @user

    get post_path(@post)
    assert_select "form[action='#{post_comment_report_path(@post, other_comment)}']"
    assert_select "form[action='#{post_comment_report_path(@post, @comment)}']", count: 0
  end

  private

  # 203.0.113.1: 国内の一般回線 / 203.0.113.2: 国外 / 203.0.113.3: 国内のクラウド事業者
  def with_comment_ip_restriction(databases: {
    japan: IpRangeSet.from_cidrs([ "203.0.113.0/31", "203.0.113.3/32" ]),
    hosting: IpRangeSet.from_cidrs([ "203.0.113.3/32" ])
  })
    original = Rails.configuration.x.comment_ip_restriction_enabled
    Rails.configuration.x.comment_ip_restriction_enabled = true
    IpRangeDatabase.override = databases
    yield
  ensure
    Rails.configuration.x.comment_ip_restriction_enabled = original
    IpRangeDatabase.override = nil
  end
end
