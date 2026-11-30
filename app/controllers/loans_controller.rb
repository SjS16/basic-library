class LoansController < ApplicationController
  before_action :require_current_library_owner, only: [ :overdue ]
  before_action :set_loan, only: [ :bother, :update ]
  before_action :require_loan_library_owner, only: [ :bother, :update ]

  # GET /loans/overdue.json — every book currently overdue, oldest
  # due date first, for the owner's home page list.
  def overdue
    loans = Loan.overdue.joins(:book).where(books: { book_library_id: current_library.id }).includes(:book, :borrower).order(:due_date)
    render json: loans.map { |loan|
      {
        id: loan.id,
        due_date: loan.due_date,
        days_overdue: loan.days_overdue,
        book: { id: loan.book.id, title: loan.book.title, author: loan.book.author },
        borrower: { id: loan.borrower.id, name: loan.borrower.name, email: member_email_for(loan.borrower) }
      }
    }
  end

  # POST /loans/:id/bother.json — owner only. Sends the member a
  # friendly nudge about an overdue book, by email.
  def bother
    email = member_email_for(@loan.borrower)
    unless email
      return render json: { error: "No email on file for #{@loan.borrower.name}, so there is nowhere to send a nudge." }, status: :unprocessable_entity
    end

    LibraryMailer.overdue_nudge(@loan).deliver_now
    render json: { ok: true }
  rescue StandardError => e
    Rails.logger.error("Bother email failed: #{e.class}: #{e.message}")
    render json: { error: "The email could not be sent. Mail may not be configured yet." }, status: :unprocessable_entity
  end

  # POST /loans/:id/pickup.json — the book has physically
  # changed hands. Approving a request checks it out on paper;
  # this records the handover. Either side of the lend can
  # mark it: the librarian handing it over, or the borrower
  # who collected it. The due date does not move; it was set
  # at approval, and the owner can still adjust it.
  def pickup
    loan = Loan.find(params[:id])
    allowed = current_user &&
              (current_user.owns_library?(loan.book.book_library) ||
               current_user.member_record_ids.include?(loan.borrower_id))
    unless allowed
      return render json: { error: "Only the librarian or the borrower can mark a book as picked up." }, status: :forbidden
    end
    if loan.returned_at.present?
      return render json: { error: "This book has already been returned." }, status: :unprocessable_entity
    end
    if loan.picked_up_at.present?
      return render json: { error: "This book has already been picked up." }, status: :unprocessable_entity
    end

    loan.mark_picked_up!
    render json: { id: loan.id, picked_up_at: loan.picked_up_at, due_date: loan.due_date }
  end

  # PATCH /loans/:id.json — owner only. Moves a loan's due date (a
  # renewal, a favour, a correction). Changing the date clears the
  # reminder stamps, so the day-before and day-due emails are
  # worked out fresh against the new date.
  def update
    new_due = params.dig(:loan, :due_date)
    if new_due.blank?
      return render json: { error: "A due date is required." }, status: :unprocessable_entity
    end

    if @loan.update(due_date: new_due, due_soon_reminder_sent_at: nil, due_today_reminder_sent_at: nil)
      render json: { id: @loan.id, due_date: @loan.due_date }
    else
      render json: { error: loan.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  private

  def set_loan
    @loan = Loan.find(params[:id])
  end

  # Nudging a reader or moving their due date requires owning
  # the library the loaned book belongs to.
  def require_loan_library_owner
    require_owner_of(@loan.book.book_library)
  end

  def member_email_for(borrower)
    borrower.user&.email_address.presence || borrower.account&.email_address.presence || borrower.email.presence
  end
end
