When('the user adds {string} to the cart') do |product_name|
  inventory_page.add_to_cart(product_name)
end

When('the user adds the following products to the cart:') do |table|
  table.raw.flatten.each { |product| inventory_page.add_to_cart(product) }
end

When('the user opens the cart') do
  inventory_page.open_cart
  expect(cart_page.page_loaded?).to be(true)
end

Then('the cart should contain {int} items') do |expected_count|
  expect(cart_page.items_count).to eq(expected_count)
end

Then('the cart should include {string}') do |product_name|
  expect(cart_page.has_item?(product_name)).to be(true),
    "Expected cart to include '#{product_name}', got: #{cart_page.item_names.inspect}"
end

When('the user proceeds to checkout') do
  cart_page.proceed_to_checkout
  expect(checkout_info_page.page_loaded?).to be(true)
end

When('the user submits shipping details for {string}') do |role|
  user = ConfigLoader.user(role)
  checkout_info_page.fill_shipping(
    first_name:  user['first_name'],
    last_name:   user['last_name'],
    postal_code: user['postal_code']
  )
  checkout_info_page.continue
  expect(checkout_overview_page.page_loaded?).to be(true)
end

Then('the order overview should list {int} items') do |expected_count|
  expect(checkout_overview_page.items_count).to eq(expected_count)
end

When('the user finishes the order') do
  checkout_overview_page.finish
end

Then('the order confirmation should be displayed') do
  expect(checkout_complete_page.page_loaded?).to be(true)
  expect(checkout_complete_page.success?).to be(true)
end
