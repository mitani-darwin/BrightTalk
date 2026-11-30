require "application_system_test_case"

class UpdateProgressModalTest < ApplicationSystemTestCase
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:test_user)
    sign_in @user
    @post = posts(:first_post)
    @post.update!(user: @user)
  end

  test "編集画面に進捗モーダルの要素が非表示で用意されていること" do
    visit edit_post_path(@post)

    assert_selector "form[data-turbo='false']"
    assert_selector "#updateSubmitBtn"
    assert_selector "#updateProgressModal", visible: :hidden
    assert_selector "#updateProgressBar", visible: :hidden
    assert_selector "#updateStatusText", visible: :hidden
    assert_selector "#updateDetails", visible: :hidden
  end

  test "モーダル関連の関数が定義されていること" do
    visit edit_post_path(@post)

    assert_equal true, page.evaluate_script("typeof initializeUpdateProgressModal === 'function'")
    assert_equal true, page.evaluate_script("typeof handleUpdateSubmit === 'function'")
    assert_equal true, page.evaluate_script("typeof startUpdateProgress === 'function'")
  end

  test "更新ボタンを押すと進捗モーダルが表示されること" do
    visit edit_post_path(@post)
    fill_in "post[title]", with: "Updated Title"
    set_content_editor_value("Updated content")

    stub_native_form_submit
    click_button "投稿"

    assert_selector "#updateProgressModal", visible: :visible
  end

  test "進捗アニメーションでバーと状態表示が進むこと" do
    visit edit_post_path(@post)

    assert_equal "0", page.evaluate_script("document.getElementById('updateProgressBar').getAttribute('aria-valuenow')")

    page.execute_script("startUpdateProgress()")

    assert_no_selector "#updateStatusText", text: "準備中...", visible: :all, wait: 3
    width = page.evaluate_script("document.getElementById('updateProgressBar').style.width")
    assert_not_includes [ "", "0%" ], width
  end

  test "進捗モーダルが無くても更新できること" do
    visit edit_post_path(@post)
    fill_in "post[title]", with: "Test Title Update"
    set_content_editor_value("Test content update")

    page.execute_script("document.getElementById('updateProgressModal').remove()")
    click_button "投稿"

    assert_text "投稿が更新されました"
    assert_equal "Test Title Update", @post.reload.title
    assert_equal "Test content update", @post.content
  end
end
