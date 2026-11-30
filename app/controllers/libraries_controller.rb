class LibrariesController < ApplicationController
  # POST /libraries/switch — remember which of the account's
  # libraries they are browsing. Only a library the account can
  # access may be chosen; anything else is ignored, so the
  # switcher can never become a door into someone else's library.
  def switch
    library = accessible_libraries.find_by(id: params[:library_id])
    if library
      session[:library_id] = library.id
      @current_library = library
    end

    respond_to do |format|
      format.html { redirect_back fallback_location: root_path }
      format.json { render json: { current_library_id: current_library.id, current_library_name: current_library.name } }
    end
  end
end
