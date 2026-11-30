class OwnerInvitesAndLibraryCaps < ActiveRecord::Migration[8.1]
  def change
    # Caps the app owner may set per library; nil means no limit.
    add_column :book_libraries, :max_books, :integer
    add_column :book_libraries, :max_members, :integer

    create_table :owner_invites do |t|
      t.references :user, null: false, foreign_key: true
      t.integer :status, null: false, default: 0

      t.timestamps
    end
  end
end
