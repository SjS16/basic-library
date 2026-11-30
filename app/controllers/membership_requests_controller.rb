class MembershipRequestsController < ApplicationController
  before_action :set_membership_request, only: [ :approve, :decline ]
  before_action :require_current_library_owner, only: [ :approve, :decline ]
  before_action :require_request_library_owner, only: [ :approve, :decline ]

  # GET /membership_requests — HTML loads the React app; JSON feeds it.
  # The owner sees everyone's join requests; an account sees its own.
  # An owner who has also asked to join other libraries gets
  # their own requests too, under my_membership_requests.
  def index
    respond_to do |format|
      format.html { render template: "home/index" }
      format.json do
        requests = if current_library_owner?
                     owner_scope.includes(:user).recent_first
        else
                     current_user.membership_requests.recent_first
        end
        mine = current_user ? current_user.membership_requests.recent_first : MembershipRequest.none
        render json: {
          membership_requests: requests.map { |request| request_json(request) },
          my_membership_requests: mine.map { |request| request_json(request) }
        }
      end
    end
  end

  # POST /membership_requests.json — a signed-in account asks to
  # join the library in play.
  def create
    @membership_request = current_user.membership_requests.build(book_library: current_library)

    if @membership_request.save
      deliver_safely LibraryMailer.membership_request_received(@membership_request)
      render json: request_json(@membership_request), status: :created
    else
      render json: { error: @membership_request.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # POST /membership_requests/:id/approve — owner only. Grants
  # membership: creates/links the member record for that account.
  def approve
    unless @membership_request.pending?
      return render json: { error: "This request is no longer pending." }, status: :unprocessable_entity
    end

    @membership_request.user.activate_membership!(library: @membership_request.book_library || current_library)
    @membership_request.update!(status: :approved)
    render json: request_json(@membership_request)
  end

  # POST /membership_requests/:id/decline — owner only.
  def decline
    unless @membership_request.pending?
      return render json: { error: "This request is no longer pending." }, status: :unprocessable_entity
    end

    @membership_request.update!(status: :declined)
    render json: request_json(@membership_request)
  end

  private

  # The owner's queue: requests naming a library they own.
  # Requests written before requests carried a library (a nil
  # library) were about the original library, so its owner
  # still sees them.
  def owner_scope
    owned = current_user.owned_library
    scope = MembershipRequest.where(book_library: owned)
    scope = scope.or(MembershipRequest.where(book_library: nil)) if owned == BookLibrary.default_library
    scope
  end

  # Approving or declining a request that names a library
  # requires owning that library: the queue never shows a
  # foreign request, and the endpoint refuses one too. A
  # request that names none belongs to the home library,
  # which the gate above already covers.
  def require_request_library_owner
    require_owner_of(@membership_request.book_library || current_library)
  end

  def set_membership_request
    @membership_request = MembershipRequest.find(params[:id])
  end

  def request_json(request)
    request.as_json(include: {
      user: { only: [ :id, :name, :email_address ] },
      book_library: { only: [ :id, :name ] }
    })
  end
end
