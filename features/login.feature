Feature: Login
  As a SauceDemo user
  I want to authenticate against the site
  So that I can browse and purchase products

  Background:
    Given the user is on the login page

  @smoke @login
  Scenario: Standard user logs in successfully
    When the user logs in as "standard_user"
    Then the products page should be displayed

  @login @negative
  Scenario: Locked out user is rejected with a clear error
    When the user logs in as "locked_out_user"
    Then a login error containing "locked out" should be shown

  @login @negative
  Scenario: Invalid credentials are rejected
    When the user logs in as "invalid_user"
    Then a login error containing "Username and password do not match" should be shown
