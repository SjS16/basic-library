class AddUserToReadingStatuses < ActiveRecord::Migration[8.1]
  def up
    add_reference :reading_statuses, :user, foreign_key: true

    # Personal-side lists (multi-library phase 2): every existing
    # list entry belongs to the account linked to its member
    # record, where one exists. Entries whose member has no
    # account yet stay unclaimed; the model stamps the account
    # on new entries from here on.
    execute <<~SQL
      UPDATE reading_statuses
      SET user_id = (SELECT id FROM users WHERE users.borrower_id = reading_statuses.borrower_id)
      WHERE EXISTS (SELECT 1 FROM users WHERE users.borrower_id = reading_statuses.borrower_id)
    SQL
  end

  def down
    remove_reference :reading_statuses, :user, foreign_key: true
  end
end
