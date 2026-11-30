require "application_system_test_case"

class FormUITest < ApplicationSystemTestCase
  include Devise::Test::IntegrationHelpers

  def setup
    @user = users(:test_user)
    @category = categories(:general)
    @post_type = post_types(:tutorial)
  end

  test "投稿ボタンとキャンセルボタンが内容欄の下に2列で表示されること" do
    sign_in @user
    visit new_post_path
    wait_for_content_editor

    # 右側のメイン列（内容欄と同じ列）にボタンがある
    within "#formContainer .lg\\:col-span-8 .post-form-buttons" do
      submit = find_button("投稿")
      cancel = find_link("キャンセル")
      assert_includes submit[:class], "flex-1", "投稿ボタンは均等幅で並ぶ"
      assert_includes cancel[:class], "flex-1", "キャンセルボタンは均等幅で並ぶ"
    end

    # ボタンは内容欄より下にある
    editor_bottom = page.evaluate_script("document.querySelector('[data-controller~=\"code-editor\"]').getBoundingClientRect().bottom")
    buttons_top = page.evaluate_script("document.querySelector('.post-form-buttons').getBoundingClientRect().top")
    assert_operator buttons_top, :>=, editor_bottom
  end

  test "画像ファイル選択時にマークダウンリンクが挿入されること" do
    sign_in @user
    visit new_post_path
    
    fill_in "post[title]", with: "画像挿入テスト"
    set_content_editor_value("", cursor: 0)
    
    # Simulate image file selection
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")
    
    # Wait for JavaScript to process the file
    assert_markdown_inserted(/!\[test_image\.jpg\]\(attachment:test_image\.jpg\)/)
  end

  test "動画ファイル選択時にマークダウンリンクが挿入されること" do
    sign_in @user
    visit new_post_path
    
    fill_in "post[title]", with: "動画挿入テスト"
    set_content_editor_value("", cursor: 0)
    
    # Simulate video file selection
    attach_file "videoInput", Rails.root.join("test", "fixtures", "files", "test_video.mp4")
    
    # Wait for JavaScript to process the file
    assert_markdown_inserted(/\[test_video\.mp4\]\(attachment:test_video\.mp4\)/)
  end

  test "既存画像の挿入ボタンが動作すること" do
    # Create post with existing image
    post_with_image = Post.create!(
      title: "既存画像テスト",
      content: "既存画像のテスト",
      purpose: "テスト目的",
      target_audience: "テストユーザー",
      user: @user,
      category: @category,
      post_type: @post_type,
      status: :published
    )

    post_with_image.images.attach(
      io: File.open(Rails.root.join("test", "fixtures", "files", "test_image.jpg")),
      filename: "existing_image.jpg",
      content_type: "image/jpeg"
    )

    sign_in @user
    visit edit_post_path(post_with_image)
    
    assert_selector ".insert-existing-image", wait: 10
    set_content_editor_value("")
    
    # Click insert button
    find(".insert-existing-image").click
    
    assert_markdown_inserted(/!\[existing_image\.jpg\]\(attachment:existing_image\.jpg\)/)
    
    # Check for success message
    assert_selector "#dynamicAlerts", text: "挿入しました", wait: 5
  end

  test "既存動画の挿入ボタンが動作すること" do
    # Create post with existing video
    post_with_video = Post.create!(
      title: "既存動画テスト",
      content: "既存動画のテスト",
      purpose: "テスト目的",
      target_audience: "テストユーザー",
      user: @user,
      category: @category,
      post_type: @post_type,
      status: :published
    )

    post_with_video.videos.attach(
      io: File.open(Rails.root.join("test", "fixtures", "files", "test_video.mp4")),
      filename: "existing_video.mp4",
      content_type: "video/mp4"
    )

    sign_in @user
    visit edit_post_path(post_with_video)
    
    assert_selector ".insert-existing-video", wait: 10
    set_content_editor_value("")
    
    # Click insert button
    find(".insert-existing-video").click
    
    assert_markdown_inserted(/\[existing_video\.mp4\]\(attachment:existing_video\.mp4\)/)
    
    # Check for success message
    assert_selector "#dynamicAlerts", text: "挿入しました", wait: 5
  end

  test "画像削除ボタンが動作すること" do
    # Create post with existing image
    post_with_image = Post.create!(
      title: "画像削除テスト",
      content: "画像削除のテスト",
      purpose: "テスト目的",
      target_audience: "テストユーザー",
      user: @user,
      category: @category,
      post_type: @post_type,
      status: :published
    )

    post_with_image.images.attach(
      io: File.open(Rails.root.join("test", "fixtures", "files", "test_image.jpg")),
      filename: "delete_test_image.jpg",
      content_type: "image/jpeg"
    )

    attachment_id = post_with_image.images.first.id

    sign_in @user
    visit edit_post_path(post_with_image)
    
    # Wait for form to load
    assert_selector ".delete-image-btn", wait: 10
    
    # Mock the confirmation dialog to always return true
    page.execute_script("window.confirm = function() { return true; }")
    
    # Click delete button
    find(".delete-image-btn").click
    
    # Wait for deletion to complete
    sleep 2
    
    # Check that image card was removed from DOM
    assert_no_selector "#image-card-#{attachment_id}", wait: 10
    
    # Check for success message
    assert_selector "#dynamicAlerts", text: "画像「delete_test_image.jpg」を削除しました", wait: 5
  end

  test "動画削除ボタンが動作すること" do
    # Create post with existing video
    post_with_video = Post.create!(
      title: "動画削除テスト",
      content: "動画削除のテスト",
      purpose: "テスト目的",
      target_audience: "テストユーザー",
      user: @user,
      category: @category,
      post_type: @post_type,
      status: :published
    )

    post_with_video.videos.attach(
      io: File.open(Rails.root.join("test", "fixtures", "files", "test_video.mp4")),
      filename: "delete_test_video.mp4",
      content_type: "video/mp4"
    )

    attachment_id = post_with_video.videos.first.id

    sign_in @user
    visit edit_post_path(post_with_video)
    
    # Wait for form to load
    assert_selector ".delete-video-btn", wait: 10
    
    # Mock the confirmation dialog to always return true
    page.execute_script("window.confirm = function() { return true; }")
    
    # Click delete button
    find(".delete-video-btn").click
    
    # Wait for deletion to complete
    sleep 2
    
    # Check that video card was removed from DOM
    assert_no_selector "#video-card-#{attachment_id}", wait: 10
    
    # Check for success message
    assert_selector "#dynamicAlerts", text: "動画「delete_test_video.mp4」を削除しました", wait: 5
  end

  test "マークダウンリンク挿入がカーソル位置で動作すること" do
    sign_in @user
    visit new_post_path
    
    # 「Before\n\n」の直後にカーソルを置く
    set_content_editor_value("Before\n\nAfter", cursor: 8)
    
    # Simulate image file selection
    attach_file "post[images][]", Rails.root.join("test", "fixtures", "files", "test_image.jpg")
    
    # Wait for JavaScript to process
    assert_markdown_inserted(/!\[test_image\.jpg\]\(attachment:test_image\.jpg\)/)

    expected_content = "Before\n\n![test_image.jpg](attachment:test_image.jpg)\n\nAfter"
    assert_equal expected_content, content_editor_value

  end

  private

  def assert_markdown_inserted(regex)
    assert_content_editor_matches(regex)
  end
end
