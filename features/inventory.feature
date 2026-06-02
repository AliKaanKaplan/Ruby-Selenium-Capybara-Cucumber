Feature: Inventory
  As a logged-in user
  I want to see and sort the product catalogue
  So that I can find what I want to buy

  Background:
    Given the user is logged in as "standard_user"

  @smoke @inventory
  Scenario: Inventory lists the full product catalogue
    Then the inventory should display 6 products

  @inventory
  Scenario: Products can be sorted by price low to high
    When the user sorts products by "Price (low to high)"
    Then product prices should be in ascending order
