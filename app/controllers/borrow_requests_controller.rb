class BorrowRequestsController < ApplicationController
  before_action :set_borrow_request, only: [ :approve, :decline, :cancel ]
  before_action :require_request_library_owner, only: [ :approve, :decline ]

  # GET /borrow_requests — HTML loads the React app; JSON feeds it.
  # The owner of the library in play sees its requests (this is
  # their notification queue); a member sees their own requests
  # across every library they belong to. An account that is
  # both gets the queue AND their own requests, under
  # my_borrow_requests, so the Requests page can show both
  # sides of their life.
  def index
    respond_to do |format|
      format.html { render template: "home/index" }
      format.json do
        requests = if current_library_owner?
                     BorrowRequest.joins(:book).where(books: { book_library_id: current_library.id }).includes(:borrower, :book, :loan).recent_first
        elsif current_user
                     BorrowRequest.where(borrower_id: current_user.member_record_ids).includes(:book, :loan).recent_first
        else
                     BorrowRequest.none
        end
        render json: {
          borrow_requests: requests.map { |request| request_json(request) },
          my_borrow_requests: my_requests.map { |request| request_json(request) }
        }
      end
    end
  end

  # POST /borrow_requests.json — a member asks to borrow a book.
  # The request stands behind the member record in the book's
  # own library, so standing and the loan land in that library.
  def create
    book = Book.find_by(id: borrow_request_params[:book_id])
    borrower = book && current_user&.borrower_for(book.book_library)
    unless borrower
      return render json: { error: "You are not a member of that book's library yet." }, status: :forbidden
    end

    @borrow_request = borrower.borrow_requests.build(borrow_request_params)

    if @borrow_request.save
      deliver_safely LibraryMailer.borrow_request_received(@borrow_request)
      Notification.borrow_request_received!(@borrow_request)
      render json: request_json(@borrow_request), status: :created
    else
      render json: { error: @borrow_request.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # POST /borrow_requests/:id/approve — owner only. Lends the book:
  # approving creates the loan, with all the usual loan rules.
  def approve
    unless @borrow_request.pending?
      return render json: { error: "This request is no longer pending." }, status: :unprocessable_entity
    end

    loan = @borrow_request.borrower.loans.build(
      book: @borrow_request.book,
      borrow_request: @borrow_request,
      checked_out_at: Time.current,
      due_date: 2.weeks.from_now
    )

    if loan.save
      @borrow_request.update!(status: :approved)
      Notification.borrow_request_decided!(@borrow_request)
      render json: request_json(@borrow_request)
    else
      render json: { error: loan.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # POST /borrow_requests/:id/decline — owner only.
  def decline
    unless @borrow_request.pending?
      return render json: { error: "This request is no longer pending." }, status: :unprocessable_entity
    end

    @borrow_request.update!(status: :declined)
    Notification.borrow_request_decided!(@borrow_request)
    render json: request_json(@borrow_request)
  end

  # POST /borrow_requests/:id/cancel — the requesting member (or owner).
  def cancel
    unless current_user&.owns?(@borrow_request.book.book_library) || current_user&.member_record_ids&.include?(@borrow_request.borrower_id)
      return render json: { error: "You can only cancel your own requests." }, status: :forbidden
    end
    unless @borrow_request.pending?
      return render json: { error: "This request is no longer pending." }, status: :unprocessable_entity
    end

    @borrow_request.update!(status: :cancelled)
    render json: request_json(@borrow_request)
  end

  private

  def set_borrow_request
    @borrow_request = BorrowRequest.find(params[:id])
  end

  # Approving or declining lends someone else's property, so
  # it requires owning the library the requested book
  # belongs to.
  def require_request_library_owner
    require_owner_of(@borrow_request.book.book_library)
  end

  def borrow_request_params
    params.require(:borrow_request).permit(:book_id)
  end

  # The signed-in account's own requests, across every member
  # record they hold, minus any aimed at a library they own
  # themselves (those are the queue's business, not theirs).
  def my_requests
    return BorrowRequest.none unless current_user

    scope = BorrowRequest.where(borrower_id: current_user.member_record_ids).includes(:book, :loan).recent_first
    if (owned = current_user.owned_library)
      scope = scope.joins(:book).where.not(books: { book_library_id: owned.id })
    end
    scope
  end

  def request_json(request)
    request.as_json(include: {
      borrower: { only: [ :id, :name ], methods: [ :overdue_books_count ] },
      book: { only: [ :id, :title, :author, :available, :in_library ],
              include: { book_library: { only: [ :id, :name ] } } },
      loan: { only: [ :id, :due_date, :returned_at ] }
    })
  end
end
