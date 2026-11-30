class OwnerInvitesController < ApplicationController
  before_action :require_owner, only: %i[ create revoke ]
  before_action :set_invite, only: %i[ accept decline ]
  before_action :set_sent_invite, only: %i[ revoke ]

  # GET /owner_invites.json — the app owner sees every invite
  # she has sent; anyone else sees only their own.
  def index
    respond_to do |format|
      format.html { render template: "home/index" }
      format.json do
        invites = if owner?
                    OwnerInvite.includes(:user).recent_first
        else
                    current_user.owner_invites.recent_first
        end
        render json: { owner_invites: invites.map { |invite| invite_json(invite) } }
      end
    end
  end

  # POST /owner_invites.json — app owner only: invite an
  # existing account, found by email, to become a librarian.
  def create
    email = params[:email].to_s.strip.downcase
    user = User.find_by(email_address: email)

    unless user
      return render json: { error: "No account uses that email yet. Librarian invites go to existing accounts." }, status: :unprocessable_entity
    end

    invite = user.owner_invites.build
    if invite.save
      render json: invite_json(invite), status: :created
    else
      render json: { error: invite.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # POST /owner_invites/:id/accept.json — the invitee only.
  # Creates their library and makes them its librarian.
  def accept
    unless @invite.pending?
      return render json: { error: "This invite is no longer waiting." }, status: :unprocessable_entity
    end

    if current_user.owned_library.present?
      return render json: { error: "You already run a library." }, status: :unprocessable_entity
    end

    library = BookLibrary.create!(name: default_library_name, owner: current_user)
    library.seed_founding_members
    @invite.update!(status: :accepted)
    render json: invite_json(@invite).merge("library_id" => library.id, "library_name" => library.name)
  end

  # POST /owner_invites/:id/decline.json — the invitee only.
  def decline
    unless @invite.pending?
      return render json: { error: "This invite is no longer waiting." }, status: :unprocessable_entity
    end

    @invite.update!(status: :declined)
    render json: invite_json(@invite)
  end

  # POST /owner_invites/:id/revoke.json — app owner only: a
  # pending invite stops working.
  def revoke
    unless @invite.pending?
      return render json: { error: "This invite is no longer waiting." }, status: :unprocessable_entity
    end

    @invite.update!(status: :revoked)
    render json: invite_json(@invite)
  end

  private

  def set_invite
    @invite = current_user.owner_invites.find(params[:id])
  end

  def set_sent_invite
    @invite = OwnerInvite.find(params[:id])
  end

  def default_library_name
    base = current_user.name.presence || current_user.email_address.split("@").first
    "#{base}'s Library"
  end

  def invite_json(invite)
    invite.as_json(include: { user: { only: [ :id, :name, :email_address ] } })
  end
end
