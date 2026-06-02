class CheckoutOverviewPage < BasePage
  PATH = '/checkout-step-two.html'.freeze

  CART_ITEM      = '.cart_item'.freeze
  ITEM_NAME      = '.inventory_item_name'.freeze
  TOTAL_LABEL    = '.summary_total_label'.freeze
  FINISH_BUTTON  = '[data-test="finish"]'.freeze
  CANCEL_BUTTON  = '[data-test="cancel"]'.freeze

  def page_loaded?
    has_current_path?(PATH, wait: ConfigLoader.default_wait) &&
      wait_for_text('Checkout: Overview')
  end

  def items_count
    all(CART_ITEM).size
  end

  def item_names
    all(CART_ITEM).map { |row| row.find(ITEM_NAME).text }
  end

  def total_text
    find(TOTAL_LABEL).text
  end

  def finish
    click_element(FINISH_BUTTON)
  end

  def cancel
    click_element(CANCEL_BUTTON)
  end
end
