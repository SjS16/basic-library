class AddConditionToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :condition, :string
    add_column :books, :condition_note, :string
  end
end
