class CartPage < BasePage
  PATH = '/cart.html'.freeze

  PAGE_TITLE        = '[data-test="title"]'.freeze
  CART_ITEM         = '.cart_item'.freeze
  ITEM_NAME         = '.inventory_item_name'.freeze
  CHECKOUT_BUTTON   = '[data-test="checkout"]'.freeze
  CONTINUE_SHOPPING = '[data-test="continue-shopping"]'.freeze

  def page_loaded?
    has_current_path?(PATH, wait: ConfigLoader.default_wait) &&
      wait_for_text('Your Cart')
  end

  def items_count
    all(CART_ITEM).size
  end

  def item_names
    all(CART_ITEM).map { |row| row.find(ITEM_NAME).text }
  end

  def has_item?(name)
    item_names.include?(name)
  end

  def proceed_to_checkout
    click_element(CHECKOUT_BUTTON)
  end

  def continue_shopping
    click_element(CONTINUE_SHOPPING)
  end

  def remove_item(product_name)
    slug = product_name.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/^-|-$/, '')
    click_element("[data-test='remove-#{slug}']")
  end
end
