class AddLibraryToMembershipRequestsAndInvites < ActiveRecord::Migration[8.1]
  def up
    add_reference :membership_requests, :book_library, foreign_key: true
    add_reference :membership_invites, :book_library, foreign_key: true

    # Asks and invites written before this change were all about
    # the one library that existed at the time.
    execute <<~SQL.squish
      UPDATE membership_requests
      SET book_library_id = (SELECT id FROM book_libraries ORDER BY id LIMIT 1)
      WHERE book_library_id IS NULL
    SQL
    execute <<~SQL.squish
      UPDATE membership_invites
      SET book_library_id = (SELECT id FROM book_libraries ORDER BY id LIMIT 1)
      WHERE book_library_id IS NULL
    SQL
  end

  def down
    remove_reference :membership_requests, :book_library, foreign_key: true
    remove_reference :membership_invites, :book_library, foreign_key: true
  end
end
