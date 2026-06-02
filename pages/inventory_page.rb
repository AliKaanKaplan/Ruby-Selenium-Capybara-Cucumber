class InventoryPage < BasePage
  PATH = '/inventory.html'.freeze

  PAGE_TITLE       = '[data-test="title"]'.freeze
  INVENTORY_ITEM   = '.inventory_item'.freeze
  ITEM_NAME        = '.inventory_item_name'.freeze
  ITEM_PRICE       = '.inventory_item_price'.freeze
  SORT_DROPDOWN    = '[data-test="product-sort-container"]'.freeze
  CART_LINK        = '.shopping_cart_link'.freeze
  CART_BADGE       = '.shopping_cart_badge'.freeze

  def page_loaded?
    has_current_path?(PATH, wait: ConfigLoader.default_wait) &&
      wait_for_text('Products')
  end

  def products_count
    all(INVENTORY_ITEM).size
  end

  def product_names
    all(ITEM_NAME).map(&:text)
  end

  def product_prices
    all(ITEM_PRICE).map { |node| node.text.delete('$').to_f }
  end

  def add_to_cart(product_name)
    click_element(add_button_for(product_name))
  end

  def remove_from_cart(product_name)
    click_element(remove_button_for(product_name))
  end

  def cart_badge_count
    return 0 unless has_css?(CART_BADGE, wait: 0)
    find(CART_BADGE).text.to_i
  end

  def open_cart
    click_element(CART_LINK)
  end

  def sort_by(label)
    find(SORT_DROPDOWN).find(:option, label).select_option
  end

  private

  def add_button_for(product_name)
    "[data-test='add-to-cart-#{slug(product_name)}']"
  end

  def remove_button_for(product_name)
    "[data-test='remove-#{slug(product_name)}']"
  end

  def slug(product_name)
    product_name.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/^-|-$/, '')
  end
end
