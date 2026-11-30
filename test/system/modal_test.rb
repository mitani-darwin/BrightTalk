require "application_system_test_case"

class ModalTest < ApplicationSystemTestCase
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:test_user)
    sign_in @user
  end

  test "投稿ボタンを押すと進捗モーダルを表示してからフォームを送信すること" do
    visit new_post_path
    fill_in_post_form(title: "Test Modal Post", content: "This is a test post to check modal functionality")
    assert_selector "#updateProgressModal", visible: :hidden

    stub_native_form_submit
    click_button "投稿"

    assert_selector "#updateProgressModal", visible: :visible
    assert_selector "#updateProgressText", text: /\d+%/
    assert_equal true, page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      setTimeout(() => done(window.__formSubmitted === true), 500);
    JS
  end

  test "必須項目が空のときは進捗モーダルを出さずにエラーを表示し、送信しないこと" do
    visit new_post_path
    wait_for_content_editor

    stub_native_form_submit
    click_button "投稿"

    assert_selector "#dynamicAlerts", text: "必須項目を入力または選択してください"
    assert_selector ".js-validation-message", text: "必須項目を入力または選択してください"
    assert_selector "#updateProgressModal", visible: :hidden
    assert_not page.evaluate_script("window.__formSubmitted === true")
  end
end
