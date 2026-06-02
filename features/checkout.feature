Feature: Checkout
  As a logged-in user
  I want to add products to the cart and complete checkout
  So that I can purchase items end-to-end

  Background:
    Given the user is logged in as "standard_user"

  @smoke @checkout
  Scenario: Complete a purchase with two items
    When the user adds the following products to the cart:
      | Sauce Labs Backpack |
      | Sauce Labs Bike Light |
    And the user opens the cart
    Then the cart should contain 2 items
    And the cart should include "Sauce Labs Backpack"
    And the cart should include "Sauce Labs Bike Light"
    When the user proceeds to checkout
    And the user submits shipping details for "standard_user"
    Then the order overview should list 2 items
    When the user finishes the order
    Then the order confirmation should be displayed
