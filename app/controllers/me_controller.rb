class MeController < ApplicationController
  # GET /me.json: who is signed in, so the React app can show the right
  # menus and buttons (owner tools, the viewer's own reading list).
  def show
    render json: {
      name: current_user.name,
      email_address: current_user.email_address,
      owner: current_user.owner?,
      current_library_owner: current_library_owner?,
      borrower_id: current_user.borrower_id,
      # The libraries this account can reach, and its home
      # library (the one it owns, or belongs to).
      libraries: accessible_libraries.order(:name).map { |library| { id: library.id, name: library.name } },
      current_library_id: current_library.id,
      current_library_name: current_library.name,
      # The library this account runs, named even while it is
      # suspended (when it appears in no list): member pages
      # use it to offer return recording, the one power a
      # suspended librarian keeps.
      owned_library_id: current_user.owned_library&.id,
      owned_library_suspended: current_user.owned_library&.suspended? || false,
      # Every member record this account holds, one per
      # library it belongs to. Personal pages span them all:
      # a loan in any library is the account's loan.
      member_records: member_records_json
    }
  end

  private

  def member_records_json
    Borrower.where(id: current_user.member_record_ids).includes(:book_library).order(:id).map do |record|
      { id: record.id, library_id: record.book_library_id, library_name: record.book_library&.name }
    end
  end
end
