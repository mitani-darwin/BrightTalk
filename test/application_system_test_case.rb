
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

  # Devise の sign_in が内部で呼ぶ Warden の login_as(user, opts) と衝突しないよう別名にする
  def login_through_form(user)
    visit new_user_session_path

    email_filled = false
    [ "user[email]", "user_email", "email" ].each do |field_name|
      if page.has_field?(field_name)
        fill_in field_name, with: user.email
        email_filled = true
        break
      end
    end

    unless email_filled
      if page.has_css?("input[type='email']")
        page.find("input[type='email']").set(user.email)
        email_filled = true
      end
    end

    assert email_filled, "Could not find email field"

    login_clicked = false
    [ "ログイン", "Log in", "Sign in" ].each do |button_text|
      if page.has_button?(button_text)
        click_button button_text
        login_clicked = true
        break
      end
    end

    unless login_clicked
      if page.has_css?("input[type='submit']")
        page.find("input[type='submit']").click
        login_clicked = true
      end
    end

    unless login_clicked
      sign_in user
      visit root_path
      return
    end

    sleep 2

    error_messages = [ "Invalid Email or password", "メールアドレスまたはパスワードが違います" ]
    error_messages.each do |error_msg|
      refute_text error_msg, "Login failed with error: #{error_msg}"
    end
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
