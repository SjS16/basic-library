class InviteLinksController < ApplicationController
  before_action :require_current_library_owner, only: [ :show, :regenerate ]

  # GET /invite_link.json — owner only: the token for this
  # library's shareable signup link (the React app builds the
  # full URL from it). Each library has its own link, and
  # joining through it lands in that library.
  def show
    render json: { token: InviteLink.for_library(current_library).token, library_name: current_library.name }
  end

  # POST /invite_link/regenerate.json — owner only. The old
  # link for this library stops working everywhere it was
  # shared; other libraries' links are untouched.
  def regenerate
    link = InviteLink.for_library(current_library)
    link.regenerate!
    render json: { token: link.token, library_name: current_library.name }
  end

  # POST /invite_link/accept.json — a signed-in account that
  # followed a library's link joins that library immediately.
  def accept
    library = InviteLink.library_for_token(params[:token])
    unless library
      return render json: { error: "That invite link is no longer valid. Ask the owner for a fresh one." }, status: :unprocessable_entity
    end

    current_user.activate_membership!(library: library, notify_owner: true)
    render json: { borrower_id: current_user.borrower_id }
  end
end
