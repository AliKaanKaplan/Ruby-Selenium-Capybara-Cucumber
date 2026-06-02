class CheckoutCompletePage < BasePage
  PATH = '/checkout-complete.html'.freeze

  COMPLETE_HEADER = '[data-test="complete-header"]'.freeze
  COMPLETE_TEXT   = '[data-test="complete-text"]'.freeze
  BACK_HOME       = '[data-test="back-to-products"]'.freeze

  SUCCESS_MESSAGE = 'Thank you for your order!'.freeze

  def page_loaded?
    has_current_path?(PATH, wait: ConfigLoader.default_wait) &&
      wait_for_text(SUCCESS_MESSAGE)
  end

  def success?
    element_visible?(COMPLETE_HEADER) &&
      find(COMPLETE_HEADER).text.strip == SUCCESS_MESSAGE
  end

  def back_home
    click_element(BACK_HOME)
  end
end
