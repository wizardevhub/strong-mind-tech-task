require "test_helper"

class FanoutBudgetTest < ActiveSupport::TestCase
  test "allows requests up to limit then blocks" do
    budget = Github::FanoutBudget.new(2)
    assert budget.consume!
    assert budget.consume!
    assert_not budget.consume!
  end

  test "unlimited when nil limit" do
    budget = Github::FanoutBudget.new(nil)
    assert budget.unlimited?
    3.times { assert budget.consume! }
  end
end
