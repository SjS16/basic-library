class AddBookLibraryToInviteLinks < ActiveRecord::Migration[8.1]
  def change
    add_reference :invite_links, :book_library, foreign_key: true

    reversible do |dir|
      dir.up do
        # The one existing link belonged to the whole app;
        # it becomes the first library's link, so every URL
        # already shared keeps working, for that library.
        default_library = BookLibrary.order(:id).first
        if default_library
          InviteLink.where(book_library_id: nil).update_all(book_library_id: default_library.id)
        end
      end
    end
  end
end
