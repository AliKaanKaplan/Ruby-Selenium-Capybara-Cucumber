class LoginPage < BasePage
  PATH = '/'.freeze

  USERNAME_FIELD = '[data-test="username"]'.freeze
  PASSWORD_FIELD = '[data-test="password"]'.freeze
  LOGIN_BUTTON   = '[data-test="login-button"]'.freeze
  ERROR_MESSAGE  = '[data-test="error"]'.freeze

  def load
    visit_path(PATH)
  end

  def login_as(username:, password:)
    fill_field(USERNAME_FIELD, username)
    fill_field(PASSWORD_FIELD, password)
    click_element(LOGIN_BUTTON)
  end

  def error_visible?
    element_visible?(ERROR_MESSAGE)
  end

  def error_message
    find(ERROR_MESSAGE).text
  end
end
