class MembershipInvitesController < ApplicationController
  before_action :set_invite, only: [ :accept, :decline ]
  before_action :require_current_library_owner, only: [ :create ]

  # GET /membership_invites — HTML loads the React app; JSON feeds it.
  # The owner sees the invites they have sent; an account sees the
  # invites addressed to it.
  def index
    respond_to do |format|
      format.html { render template: "home/index" }
      format.json do
        invites = if current_library_owner?
                    owner_scope.includes(:user).recent_first
        else
                    current_user.membership_invites.recent_first
        end
        render json: { membership_invites: invites.map { |invite| invite_json(invite) } }
      end
    end
  end

  # POST /membership_invites.json — owner only. Invites an existing
  # account, found by email. People without an account need the
  # invite link instead.
  def create
    email = params[:email].to_s.strip.downcase
    user = User.find_by(email_address: email)

    if user.nil?
      return render json: { error: "No account uses that email yet. Send them the invite link instead; they will be added when they sign up." }, status: :unprocessable_entity
    end
    if user.member_of?(current_library)
      return render json: { error: "#{email} is already a member of this library." }, status: :unprocessable_entity
    end

    invite = user.membership_invites.build(book_library: current_library)

    if invite.save
      render json: invite_json(invite), status: :created
    else
      render json: { error: invite.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # POST /membership_invites/:id/accept — the invitee joins the library.
  def accept
    return render json: { error: "This invite belongs to another account." }, status: :forbidden unless @invite.user == current_user
    return render json: { error: "This invite is no longer open." }, status: :unprocessable_entity unless @invite.pending?

    current_user.activate_membership!(library: @invite.book_library, notify_owner: true)
    @invite.update!(status: :accepted)
    render json: invite_json(@invite)
  end

  # POST /membership_invites/:id/decline — the invitee passes.
  def decline
    return render json: { error: "This invite belongs to another account." }, status: :forbidden unless @invite.user == current_user
    return render json: { error: "This invite is no longer open." }, status: :unprocessable_entity unless @invite.pending?

    @invite.update!(status: :declined)
    render json: invite_json(@invite)
  end

  private

  # The owner's list: invites naming a library they own.
  # Invites written before invites carried a library (a nil
  # library) were about the original library, so its owner
  # still sees them.
  def owner_scope
    owned = current_user.owned_library
    scope = MembershipInvite.where(book_library: owned)
    scope = scope.or(MembershipInvite.where(book_library: nil)) if owned == BookLibrary.default_library
    scope
  end

  def set_invite
    @invite = MembershipInvite.find(params[:id])
  end

  def invite_json(invite)
    invite.as_json(include: { user: { only: [ :id, :name, :email_address ] } })
  end
end
