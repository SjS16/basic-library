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
      # The libraries this account can reach, and the one in
      # play, so the nav can offer the library switcher when
      # there is more than one.
      libraries: accessible_libraries.order(:name).map { |library| { id: library.id, name: library.name } },
      current_library_id: current_library.id,
      current_library_name: current_library.name
    }
  end
end
