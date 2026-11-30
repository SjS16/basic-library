class AddSuspendedAtToBookLibraries < ActiveRecord::Migration[8.1]
  def change
    # Revoking a librarian suspends their library: set by the
    # app owner, cleared when she brings the library back.
    # Nothing is ever deleted.
    add_column :book_libraries, :suspended_at, :datetime
  end
end
