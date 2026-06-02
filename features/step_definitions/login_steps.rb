Given('the user is on the login page') do
  login_page.load
end

Given('the user is logged in as {string}') do |role|
  login_page.load
  credentials = ConfigLoader.user(role)
  login_page.login_as(
    username: credentials['username'],
    password: credentials['password']
  )
  expect(inventory_page.page_loaded?).to be(true),
    "Expected to land on the products page after logging in as #{role}"
end

When('the user logs in as {string}') do |role|
  credentials = ConfigLoader.user(role)
  login_page.login_as(
    username: credentials['username'],
    password: credentials['password']
  )
end

Then('the products page should be displayed') do
  expect(inventory_page.page_loaded?).to be(true)
end

Then('a login error containing {string} should be shown') do |fragment|
  expect(login_page.error_visible?).to be(true), 'Expected an error message but none was visible'
  expect(login_page.error_message).to include(fragment)
end
