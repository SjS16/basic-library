class AddUserToBorrowers < ActiveRecord::Migration[8.1]
  def up
    add_reference :borrowers, :user, foreign_key: true

    # Backfill from the account link: until now an account pointed
    # at its one member record (users.borrower_id), so that record
    # belongs to that account.
    execute <<~SQL.squish
      UPDATE borrowers
      SET user_id = (SELECT users.id FROM users WHERE users.borrower_id = borrowers.id)
      WHERE EXISTS (SELECT 1 FROM users WHERE users.borrower_id = borrowers.id)
    SQL

    # Membership is per library from here on: the same email may
    # hold a member record in another library, so an address is
    # only unique inside one library. The model validates that;
    # the index just speeds the lookup up.
    remove_index :borrowers, :email
    add_index :borrowers, :email
  end

  def down
    remove_index :borrowers, :email
    add_index :borrowers, :email, unique: true
    remove_reference :borrowers, :user, foreign_key: true
  end
end
