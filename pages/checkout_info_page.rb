class CheckoutInfoPage < BasePage
  PATH = '/checkout-step-one.html'.freeze

  FIRST_NAME_FIELD  = '[data-test="firstName"]'.freeze
  LAST_NAME_FIELD   = '[data-test="lastName"]'.freeze
  POSTAL_CODE_FIELD = '[data-test="postalCode"]'.freeze
  CONTINUE_BUTTON   = '[data-test="continue"]'.freeze
  CANCEL_BUTTON     = '[data-test="cancel"]'.freeze
  ERROR_MESSAGE     = '[data-test="error"]'.freeze

  def page_loaded?
    has_current_path?(PATH, wait: ConfigLoader.default_wait) &&
      wait_for_text('Checkout: Your Information')
  end

  def fill_shipping(first_name:, last_name:, postal_code:)
    # SauceDemo's checkout-step-one is flaky with Selenium's native send_keys
    # in headless Chrome — set() sometimes drops focus between fields and
    # leaves later inputs empty. fill_in resolves inputs by HTML `name`
    # attribute and handles the focus/typing more reliably here.
    fill_in('firstName',  with: first_name)
    fill_in('lastName',   with: last_name)
    fill_in('postalCode', with: postal_code)
  end

  def continue
    click_element(CONTINUE_BUTTON)
  end

  def cancel
    click_element(CANCEL_BUTTON)
  end

  def error_visible?
    element_visible?(ERROR_MESSAGE)
  end

  def error_message
    find(ERROR_MESSAGE).text
  end
end
