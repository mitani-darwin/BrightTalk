
require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  include Devise::Test::IntegrationHelpers

  # 環境変数でヘッドレスモードを制御
  if ENV["HEADLESS"] == "true" || ENV["CI"]
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
  else
    driven_by :selenium, using: :chrome, screen_size: [ 1400, 1400 ]
  end

  # 以下同じ...
  def after_teardown
    super
    if respond_to?(:take_screenshot) && !passed?
      take_screenshot
    end
  rescue => e
    puts "Could not take screenshot: #{e.message}"
  end

  # 画面のフォームからメールアドレスとパスワードでログインする。
  # Devise の sign_in が内部で呼ぶ Warden の login_as(user, opts) と衝突しないよう別名にしている。
  def login_through_form(user, password: "password123")
    user.update!(password: password, password_confirmation: password)

    visit new_user_session_path
    # パスキーが既定のため、メール・パスワードの欄は「その他の方法でログイン」の中にある
    find("summary", text: "その他の方法でログイン").click
    fill_in "user[email]", with: user.email
    fill_in "user[password]", with: password
    click_button "メールとパスワードでログイン"

    assert_no_current_path new_user_session_path, wait: 10
  end

  # 投稿フォームの内容欄（CodeMirror）の初期化を待つ
  def wait_for_content_editor
    assert_selector "[data-controller~='code-editor'][data-codemirror-ready='true']", wait: 10
  end

  # 内容欄の本文を置き換え、カーソルを cursor の位置（省略時は末尾）に置く。
  # CodeMirror は送信時に自分の内容で textarea を上書きするため、textarea ではなくエディタに入力する。
  def set_content_editor_value(text, cursor: nil)
    wait_for_content_editor
    page.execute_script(<<~JS, text, cursor)
      const host = document.querySelector("[data-controller~='code-editor']");
      const view = window.codeEditorInstances.get(host);
      const text = arguments[0];
      const pos = arguments[1] === null ? text.length : arguments[1];
      view.dispatch({ changes: { from: 0, to: view.state.doc.length, insert: text }, selection: { anchor: pos } });
      view.focus();
    JS
  end

  # 投稿フォームの必須項目をすべて埋める
  def fill_in_post_form(title:, content:, category: categories(:general), post_type: post_types(:tutorial))
    fill_in "post[title]", with: title
    fill_in "post[purpose]", with: "システムテスト目的"
    fill_in "post[target_audience]", with: "システムテストユーザー"
    select post_type.display_name, from: "post[post_type_id]"
    select category.full_name, from: "post[category_id]"
    set_content_editor_value(content)
  end

  # 実際のページ遷移を止め、送信が呼ばれたかだけを記録する（進捗モーダルを観察するため）
  def stub_native_form_submit
    page.execute_script("HTMLFormElement.prototype.submit = function () { window.__formSubmitted = true; };")
  end

  # 内容欄の現在の本文（エディタから textarea へ同期された値）
  def content_editor_value
    page.evaluate_script("document.getElementById('contentTextarea')?.value || ''").to_s
  end

  # 内容欄が regex に一致するまで待つ
  def assert_content_editor_matches(regex, wait: Capybara.default_max_wait_time)
    deadline = Time.current + wait
    sleep 0.1 until regex.match?(content_editor_value) || Time.current > deadline
    assert_match regex, content_editor_value
  end

  def logout
    logout_texts = [ "ログアウト", "Log out", "Sign out" ]
    logout_texts.each do |text|
      if page.has_link?(text)
        click_link text
        break
      end
    end
  end
end
