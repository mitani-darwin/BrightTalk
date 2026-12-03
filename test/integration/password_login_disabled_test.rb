require "test_helper"

# ログインはパスキーのみ。メールアドレス＋パスワードでのログイン・再設定・変更は廃止している。
class PasswordLoginDisabledTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:test_user)
    @user.update!(password: "password123", password_confirmation: "password123")
  end

  test "ログイン画面にパスワード欄が無いこと" do
    get new_user_session_path

    assert_response :success
    assert_select "#passkey-login-btn"
    assert_select "input[type=password]", count: 0
    assert_select "form[action='#{new_user_session_path}'][method=post]", count: 0
  end

  test "正しいパスワードを送ってもログインできないこと" do
    post "/users/sign_in", params: { user: { email: @user.email, password: "password123" } }

    assert_response :not_found
    get account_user_path(@user)
    assert_redirected_to new_user_session_path
  end

  test "パスワード再設定・変更の画面が無いこと" do
    assert_not User.devise_modules.include?(:recoverable)

    get "/users/password/new"
    assert_response :not_found
  end
end
