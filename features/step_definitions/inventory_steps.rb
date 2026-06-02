Then('the inventory should display {int} products') do |expected_count|
  expect(inventory_page.products_count).to eq(expected_count)
end

When('the user sorts products by {string}') do |label|
  inventory_page.sort_by(label)
end

Then('product prices should be in ascending order') do
  prices = inventory_page.product_prices
  expect(prices).to eq(prices.sort),
    "Expected prices in ascending order, got: #{prices.inspect}"
end
