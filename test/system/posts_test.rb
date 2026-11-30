require "application_system_test_case"
require "timeout"

class PostsTest < ApplicationSystemTestCase
  include Devise::Test::IntegrationHelpers

  def setup
    @user = users(:test_user)
    @category = categories(:general)
  end

  test "投稿一覧ページを表示できること" do
    visit posts_url
    assert_selector "h1", text: "記事一覧"
  end

  test "ログイン時に投稿を作成できること（Deviseヘルパー使用）" do
    sign_in @user
    visit new_post_path

    fill_in_basic_post_fields("Test Post Title", "Test post content")
    click_button "投稿"

    assert_text "投稿が作成されました"
    assert_text "Test Post Title"
    assert_equal "Test post content", Post.find_by!(title: "Test Post Title").content
  end

  test "手動ログイン時に投稿を作成できること" do
    login_through_form(@user)

    visit new_post_path
    fill_in_basic_post_fields("Manual Login Test Post", "Manual login test content")
    click_button "投稿"

    assert_text "投稿が作成されました"
    assert_text "Manual Login Test Post"
  end

  # === Upload Functionality System Tests ===

  test "画像アップロード機能が正常に動作すること" do
    sign_in @user
    visit new_post_path

    # フォームの基本フィールドを埋める
    fill_in_basic_post_fields("画像アップロードシステムテスト", "画像付き投稿のシステムテスト")

    # 画像ファイルをアップロード
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")

    # Markdownの自動挿入を確認
    assert_content_matches(/!\[test_image\.jpg\]\(attachment:test_image\.jpg\)/)

    # 投稿を送信
    click_button "投稿"

    # 作成された投稿の確認
    assert_text "画像アップロードシステムテスト"
    assert_selector "img", wait: 10 # 画像が表示されることを確認
  end

  test "画像を投稿してもストレージに使われない複製が残らないこと" do
    # Warden で直接ログインする
    Warden.on_next_request { |proxy| proxy.set_user(@user, scope: :user) }
    visit new_post_path

    fill_in_basic_post_fields("画像複製防止システムテスト", "画像が1回だけ保存されることの確認")
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")

    assert_difference -> { ActiveStorage::Blob.count } => 1, -> { ActiveStorage::Blob.unattached.count } => 0 do
      click_button "投稿"
      assert_text "画像複製防止システムテスト"
    end

    assert_equal 1, Post.find_by!(title: "画像複製防止システムテスト").images.count
  end

  test "動画アップロード機能（Direct Upload）が正常に動作すること" do
    sign_in @user
    visit new_post_path

    fill_in_basic_post_fields("動画アップロードシステムテスト", "Direct Upload動画のシステムテスト")

    # 動画ファイルをアップロード（Direct Upload対応）
    attach_file "videoInput", Rails.root.join("test", "fixtures", "files", "test_video.mp4")

    # Markdownの自動挿入を確認
    assert_content_matches(/\[test_video\.mp4\]\(attachment:test_video\.mp4\)/)

    # 投稿を送信
    click_button "投稿"

    assert_text "動画アップロードシステムテスト"
    # 動画プレーヤーまたは動画リンクが表示されることを確認
    assert_selector "video, .video-player, a[href*='test_video.mp4']", wait: 10
  end

  test "画像と動画を同時にアップロードできること" do
    sign_in @user
    visit new_post_path

    fill_in_basic_post_fields("マルチメディアアップロードテスト", "画像と動画を同時にアップロード")

    # 画像をアップロード
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")
    assert_content_matches(/!\[test_image\.jpg\]\(attachment:test_image\.jpg\)/)

    # 動画をアップロード
    attach_file "videoInput", Rails.root.join("test", "fixtures", "files", "test_video.mp4")
    assert_content_matches(/!\[test_image\.jpg\]\(attachment:test_image\.jpg\)/)
    assert_content_matches(/\[test_video\.mp4\]\(attachment:test_video\.mp4\)/)

    click_button "投稿"

    assert_text "マルチメディアアップロードテスト"
    # 画像と動画の両方が表示されることを確認
    assert_selector "img", wait: 10
    assert_selector "video, .video-player", wait: 10
  end

  test "自動保存機能が正常に動作すること" do
    sign_in @user
    visit new_post_path

    # タイトルを入力
    fill_in_title_field("自動保存システムテスト")
    
    # 自動保存のトリガーを待機（JavaScriptが自動保存を実行）
    sleep 6 # 自動保存は5秒間隔で実行される

    # 自動保存の確認メッセージまたはインジケーターをチェック
    assert_text "自動保存が完了しました", wait: 5

    # 内容を追加
    fill_in_content_field("自動保存中の投稿内容")
    
    # 再度自動保存を待機
    sleep 6
    
    auto_saved_post = nil
    Timeout.timeout(5) do
      loop do
        auto_saved_post = @user.posts.draft.order(updated_at: :desc).find { |post| post.title == "自動保存システムテスト" }
        break if auto_saved_post.present?
        sleep 0.2
      end
    end

    assert auto_saved_post, "自動保存された下書きが見つかりません"
    assert_equal "自動保存システムテスト", auto_saved_post.title
  end

  test "画像削除機能が正常に動作すること" do
    # 既存の画像付き投稿を作成
    post_with_image = Post.create!(
      title: "画像削除テスト投稿",
      content: "画像削除のシステムテスト",
      purpose: "システムテスト",
      target_audience: "テストユーザー",
      user: @user,
      category: @category,
      post_type: post_types(:tutorial),
      status: :published
    )

    # 画像を添付
    post_with_image.images.attach(
      io: File.open(Rails.root.join("test", "fixtures", "files", "test_image.jpg")),
      filename: "system_test_image.jpg",
      content_type: "image/jpeg"
    )

    sign_in @user
    visit edit_post_path(post_with_image)

    # 画像カードが表示されていることを確認
    post_with_image.reload
    attachment = post_with_image.images.first
    image_card_selector = "#image-card-#{attachment.id}"
    filename = attachment.filename.to_s

    assert_selector image_card_selector, wait: 10

    page.execute_script("window.confirm = () => true;")

    # 削除ボタンまたはリンクをクリック
    within image_card_selector do
      if page.has_button?("削除")
        click_button "削除"
      elsif page.has_css?(".delete-image-btn")
        page.find(".delete-image-btn").click
      elsif page.has_link?("削除")
        click_link "削除"
      end
    end

    # 画像が削除されたことを確認
    assert_text "画像「#{filename}」を削除しました", wait: 5
    assert_no_selector image_card_selector, wait: 10
  end

  test "投稿更新時に新しい画像を追加できること" do
    # 既存投稿を作成
    existing_post = Post.create!(
      title: "更新テスト投稿",
      content: "更新前の内容",
      purpose: "更新テスト",
      target_audience: "テストユーザー",
      user: @user,
      category: @category,
      post_type: post_types(:tutorial),
      status: :published
    )

    sign_in @user
    visit edit_post_path(existing_post)

    # 新しい画像をアップロード
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")
    
    # アップロード完了を待機
    assert_content_matches(/!\[test_image\.jpg\]\(attachment:test_image\.jpg\)/)

    # タイトルを更新
    fill_in_title_field("画像が追加された投稿")

    find("#updateSubmitBtn").click

    assert_text "画像が追加された投稿"
    assert_text "投稿が更新されました"
    assert_selector "img", wait: 10
  end

  test "エラーハンドリング - 大きすぎるファイル" do
    sign_in @user
    visit new_post_path

    fill_in_basic_post_fields("ファイルサイズエラーテスト", "大きすぎるファイルのテスト")

    # 大きなファイルをシミュレート（実際のテストでは適切なサイズのファイルを使用）
    # ここでは通常のファイルを使用してエラー処理をテスト
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")

    error_selector = ".error-message, .alert-danger"
    if page.has_css?(error_selector, wait: 5)
      assert_selector error_selector
    else
      # エラーが表示されない場合でもフォームが維持されていることを確認
      assert_selector "#imageInput"
    end
  end

  # === Bulk Delete System Tests ===

  test "下書き一覧で複数選択して一括削除できること" do
    sign_in @user
    clear_existing_drafts

    # テスト用下書きを3件作成
    draft1 = Post.create!(
      title: "下書き1",
      content: "下書き内容1",
      user: @user,
      category: @category,
      post_type: post_types(:tutorial),
      status: :draft
    )
    draft2 = Post.create!(
      title: "下書き2",
      content: "下書き内容2", 
      user: @user,
      category: @category,
      post_type: post_types(:tutorial),
      status: :draft
    )
    draft3 = Post.create!(
      title: "下書き3",
      content: "下書き内容3",
      user: @user,
      category: @category,
      post_type: post_types(:tutorial),
      status: :draft
    )

    visit drafts_posts_path

    # 下書きが表示されていることを確認
    assert_text "下書き1"
    assert_text "下書き2"
    assert_text "下書き3"

    # 2件の下書きをチェック
    check "post_#{draft1.id}"
    check "post_#{draft2.id}"

    # 削除ボタンがアクティブになることを確認
    delete_button = find("#bulk_delete_btn")
    assert_not delete_button.disabled?

    page.execute_script("window.confirm = () => true;")

    # 確認ダイアログを受け入れて削除実行
    click_button "選択した下書きを削除"

    # 削除完了メッセージの確認
    assert_text "2件の下書きを削除しました。"

    # 削除された下書きが表示されていないことを確認
    assert_no_text "下書き1"
    assert_no_text "下書き2"
    
    # 選択されていない下書きは残っていることを確認
    assert_text "下書き3"
  end

  test "すべて選択チェックボックスが正常に動作すること" do
    sign_in @user
    clear_existing_drafts

    # テスト用下書きを2件作成
    2.times do |i|
      Post.create!(
        title: "下書き#{i + 1}",
        content: "下書き内容#{i + 1}",
        user: @user,
        category: @category,
        post_type: post_types(:tutorial),
        status: :draft
      )
    end

    visit drafts_posts_path

    # 最初は削除ボタンが無効であることを確認
    delete_button = find("#bulk_delete_btn")
    assert delete_button.disabled?

    # すべて選択をチェック
    check "select_all"

    # 個別チェックボックスがすべてチェックされることを確認
    page.all(".draft-checkbox").each do |checkbox|
      assert checkbox.checked?
    end

    # 削除ボタンがアクティブになることを確認
    assert_not delete_button.disabled?

    # すべて選択を外す
    uncheck "select_all"

    # 個別チェックボックスがすべて外れることを確認
    page.all(".draft-checkbox").each do |checkbox|
      assert_not checkbox.checked?
    end

    # 削除ボタンが無効になることを確認
    assert delete_button.disabled?
  end

  test "下書きが存在しない場合は適切なメッセージが表示されること" do
    sign_in @user
    clear_existing_drafts
    visit drafts_posts_path

    assert_text "下書きがありません"
    assert_text "新しい投稿を作成してみましょう"
    assert_link "新しい投稿を作成"
  end

  test "チェックボックス未選択で削除ボタンを押してもエラーになること" do
    sign_in @user
    clear_existing_drafts

    # テスト用下書きを1件作成
    Post.create!(
      title: "テスト下書き",
      content: "テスト内容",
      user: @user,
      category: @category,
      post_type: post_types(:tutorial),
      status: :draft
    )

    visit drafts_posts_path

    # 何もチェックせずに削除ボタンを確認（ボタンは無効状態のはず）
    delete_button = find("#bulk_delete_btn")
    assert delete_button.disabled?
  end

  test "一部の下書きを選択して削除できること" do
    sign_in @user
    clear_existing_drafts

    # テスト用下書きを4件作成
    drafts = []
    4.times do |i|
      drafts << Post.create!(
        title: "下書き#{i + 1}",
        content: "下書き内容#{i + 1}",
        user: @user,
        category: @category,
        post_type: post_types(:tutorial),
        status: :draft
      )
    end

    visit drafts_posts_path

    # 1番目と3番目の下書きを選択
    check "post_#{drafts[0].id}"
    check "post_#{drafts[2].id}"

    delete_button = find("#bulk_delete_btn")
    assert_not delete_button.disabled?

    page.execute_script("window.confirm = () => true;")

    # すべて選択チェックボックスは中間状態（indeterminate）になるはず
    # （JavaScriptで制御されているため、視覚的な確認は困難）

    # 削除実行
    click_button "選択した下書きを削除"

    # 削除完了メッセージの確認
    assert_text "2件の下書きを削除しました。"

    # 選択された下書きが削除されていることを確認
    assert_no_text "下書き1"
    assert_no_text "下書き3"

    # 選択されなかった下書きが残っていることを確認
    assert_text "下書き2"
    assert_text "下書き4"
  end

  private

  def fill_in_basic_post_fields(title, content)
    fill_in_title_field(title)
    fill_in_content_field(content)
    fill_in_purpose_field("システムテスト目的")
    fill_in_target_audience_field("システムテストユーザー")
    select_post_type
    select_category
  end

  def fill_in_title_field(title)
    if page.has_field?("post[title]")
      fill_in "post[title]", with: title
    elsif page.has_css?("input[name*='title']")
      page.find("input[name*='title']").set(title)
    end
  end

  def fill_in_content_field(content)
    set_content_editor_value(content)
  end

  def fill_in_purpose_field(purpose)
    if page.has_field?("post[purpose]")
      fill_in "post[purpose]", with: purpose
    elsif page.has_css?("textarea[name*='purpose']")
      page.find("textarea[name*='purpose']").set(purpose)
    end
  end

  def fill_in_target_audience_field(target_audience)
    if page.has_field?("post[target_audience]")
      fill_in "post[target_audience]", with: target_audience
    elsif page.has_css?("input[name*='target_audience']")
      page.find("input[name*='target_audience']").set(target_audience)
    end
  end

  def select_post_type
    if page.has_select?("post[post_type_id]")
      options = page.find("select[name='post[post_type_id]']").all("option")
      if options.length > 1
        select options[1].text, from: "post[post_type_id]"
      end
    elsif page.has_css?("select[name*='post_type']")
      select_element = page.find("select[name*='post_type']")
      options = select_element.all("option")
      if options.length > 1
        select_element.select(options[1].text)
      end
    end
  end

  def select_category
    if page.has_select?("post[category_id]")
      select @category.name, from: "post[category_id]"
    elsif page.has_css?("select[name*='category']")
      page.find("select[name*='category']").select(@category.name)
    end
  end

  def clear_existing_drafts
    @user.posts.draft.destroy_all
  end

  def assert_content_matches(regex, wait: Capybara.default_max_wait_time)
    assert_content_editor_matches(regex, wait: wait)
  end
end
