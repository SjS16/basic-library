class AddPickupAndRequestLinkToLoans < ActiveRecord::Migration[8.1]
  def change
    # Approving a request checks a book out, but the borrower
    # may collect it days later. The pickup moment is its own
    # fact, and the lending timeline reads it.
    add_column :loans, :picked_up_at, :datetime
    # Which request a loan came from, when it came from one.
    # Direct lends by the owner have none. The timeline pairs
    # requested and accepted with the loan through this link.
    add_reference :loans, :borrow_request, foreign_key: true
  end
end
