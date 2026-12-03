require "application_system_test_case"

class VideoUploadCodeeditorTest < ApplicationSystemTestCase
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:test_user)
    @post = posts(:first_post)
    @post.update!(user: @user)
    sign_in @user
  end

  test "動画選択時にCodeEditorにMarkdownが挿入される" do
    visit edit_post_path(@post)
    set_content_editor_value("")

    assert page.evaluate_script("typeof handleVideoUpload === 'function'")
    assert page.evaluate_script("typeof insertMarkdownAtCursor === 'function'")

    attach_file "videoInput", Rails.root.join("test", "fixtures", "files", "test_video.mp4")

    assert_content_editor_matches(/\[test_video\.mp4\]\(attachment:test_video\.mp4\)/)
  end

  test "動画を複数選択すると全てアップロードされ、それぞれのMarkdownが挿入される" do
    visit edit_post_path(@post)
    set_content_editor_value("")

    Dir.mktmpdir do |dir|
      paths = %w[clip_a.mp4 clip_b.mp4].map do |name|
        File.join(dir, name).tap { |path| FileUtils.cp(file_fixture("test_video.mp4"), path) }
      end
      attach_file "videoInput", paths

      assert_content_editor_matches(/\[clip_a\.mp4\]\(attachment:clip_a\.mp4\)/)
      assert_content_editor_matches(/\[clip_b\.mp4\]\(attachment:clip_b\.mp4\)/)
      # 2本とも Direct Upload が終わり、signed_id がフォームに追加される
      assert_selector "input[type=hidden][name='post[video_signed_ids][]']", visible: :hidden, count: 2, wait: 15
    end
  end

  test "既存動画の挿入ボタンが正常に動作する" do
    @post.videos.attach(
      io: File.open(Rails.root.join("test", "fixtures", "files", "test_video.mp4")),
      filename: "existing_video.mp4",
      content_type: "video/mp4"
    )

    visit edit_post_path(@post)
    set_content_editor_value("")

    first(".insert-existing-video", text: "挿入").click

    assert_content_editor_matches(/\[existing_video\.mp4\]\(attachment:existing_video\.mp4\)/)
  end

  test "CodeEditorの外にあるテキストエリアにはフォールバックで挿入される" do
    visit edit_post_path(@post)
    wait_for_content_editor

    value = page.execute_script(<<~JS)
      const textarea = document.createElement('textarea');
      document.body.appendChild(textarea);
      insertMarkdownAtCursor(textarea, '[fallback_test.mp4](attachment:fallback_test.mp4)');
      return textarea.value;
    JS

    assert_equal "[fallback_test.mp4](attachment:fallback_test.mp4)", value
  end

  test "カスタムイベントでCodeEditorにテキストを挿入できる" do
    visit edit_post_path(@post)
    set_content_editor_value("")

    page.execute_script(<<~JS)
      const host = document.querySelector("[data-controller~='code-editor']");
      host.dispatchEvent(new CustomEvent('code-editor:insert-text', { detail: { text: 'Test insertion via custom event' } }));
    JS

    assert_content_editor_matches(/Test insertion via custom event/)
  end
end
