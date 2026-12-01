class BooksController < ApplicationController
  before_action :set_book, only: %i[ show edit update destroy ]
  before_action :require_current_library_owner, only: %i[ new create export ]
  before_action :require_book_owner, only: %i[ edit update destroy ]

  # GET /books or /books.json
  def index
    @books = current_library.books.in_library
    respond_to do |format|
      format.html # normal Rails HTML
      format.json { render json: @books } # JSON endpoint
    end
  end

  # GET /books/export.csv — owner only. The whole collection as a
  # spreadsheet file, so the catalogue exists somewhere besides
  # this database. Includes wishlist records, flagged as such.
  def export
    require "csv"
    csv = CSV.generate do |rows|
      rows << [ "Title", "Author", "Edition", "Genre", "Published Year", "ISBN", "Rating", "Available", "In Library", "Added" ]
      current_library.books.order(:author, :title).find_each do |book|
        rows << [ book.title, book.author, book.edition, book.genre, book.published_year, book.isbn, book.rating,
                  book.available ? "Yes" : "No", book.in_library ? "Yes" : "No", book.created_at.to_date ]
      end
    end
    send_data csv, filename: "library-catalogue-#{Date.current}.csv", type: "text/csv"
  end

  # GET /books/1 or /books/1.json
  def show
    @book = Book.find(params[:id])
    respond_to do |format|
      format.html
      format.json {
        # Include who currently has the book, so its page can link
        # to that member.
        loan = @book.current_loan
        loan_json = loan&.as_json(
          only: [ :id, :due_date, :checked_out_at ],
          include: { borrower: { only: [ :id, :name ] } }
        )
        if loan_json
          loan_json["picked_up_at"] = loan.picked_up_at
          can_mark = current_user && loan.picked_up_at.nil? &&
                     (current_user.owns_library?(@book.book_library) ||
                      current_user.member_record_ids.include?(loan.borrower_id))
          loan_json["can_mark_pickup"] = !!can_mark
        end
        ratings = @book.reading_statuses.read.where.not(rating: nil)
        render json: @book.as_json.merge(
          # Whether the signed-in account owns the library THIS
          # book belongs to. The book page gates its edit, lend
          # and return controls on this, never on the account's
          # home library: owning one library confers nothing in
          # another.
          "owned_by_current_user" => current_user&.owns?(@book.book_library) || false,
          # Raw ownership and suspension, so the page can offer
          # return recording (which stays open) without the
          # management controls (which do not) while the
          # library is suspended.
          "library_owned_by_current_user" => current_user&.owns_library?(@book.book_library) || false,
          "library_suspended" => @book.book_library&.suspended? || false,
          "my_request" => my_request_json(@book),
          "pending_requests" => pending_requests_json(@book),
          "my_reading_status" => my_reading_status_json(@book),
          "my_borrower_record_id" => current_user&.borrower_for(@book.book_library)&.id,
          "owner_copies" => owner_copies_json(@book),
          "lending_timeline" => lending_timeline_json(@book),
          "my_recommendations" => my_recommendations_json(@book),
          "current_loan" => loan_json,
          # What members who finished it thought of it, so readers
          # can choose their next book by it.
          "member_rating" => {
            "average" => ratings.average(:rating)&.to_f&.round(1),
            "count" => ratings.count
          }
        )
      }
    end
  end

  # GET /books/new
  def new
    @book = Book.new
    respond_to do |format|
      format.html
      format.json { render json: @book }
    end
  end

  # GET /books/1/edit
  def edit
    @book = Book.find(params[:id])
    respond_to do |format|
      format.html
      format.json { render json: @book }
    end
  end

  # POST /books or /books.json
  def create
    # If a member previously wished for this book, its record exists
    # flagged as not in the library. Adding it for real claims that
    # record, so members' lists now point at the owner's copy.
    # An ISBN from Open Library is the strongest match; title +
    # author is the fallback.
    existing = nil
    if book_params[:isbn].present?
      existing = current_library.books.where(isbn: book_params[:isbn].to_s.strip).first
    end
    existing ||= current_library.books.where("lower(title) = :title AND lower(author) = :author",
                            title: book_params[:title].to_s.strip.downcase,
                            author: book_params[:author].to_s.strip.downcase).first
    @book = (existing && !existing.in_library?) ? existing : Book.new(book_params)
    # A new book belongs to the library in play, the one its
    # owner is managing right now.
    @book.book_library = current_library if @book.new_record?

    saved = if @book.new_record?
              @book.save
    else
              @book.update(book_params.merge(in_library: true, available: true))
    end

    respond_to do |format|
      if saved
        format.html { redirect_to @book, notice: "Book was successfully created." }
        format.json { render :show, status: :created, location: @book }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @book.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /books/1 or /books/1.json
  def update
    respond_to do |format|
      if @book.update(book_params)
        format.html { redirect_to @book, notice: "Book was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @book }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @book.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /books/1 or /books/1.json
  def destroy
    @book.destroy!

    respond_to do |format|
      format.html { redirect_to books_path, notice: "Book was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    # A book page only opens inside a library the account can reach:
    # one it owns or belongs to, or the library currently in play
    # (which is what lets a signed-in non-member browse the one
    # public catalogue, exactly as before). A book from someone
    # else's library answers 404, as if it were not there.
    def set_book
      allowed_ids = accessible_libraries.ids | [ current_library.id ]
      # A suspended library's librarian can still open its book
      # pages, to record returns and nothing else.
      owned = current_user&.owned_library
      allowed_ids |= [ owned.id ] if owned&.suspended?
      @book = Book.where(book_library_id: allowed_ids).find(params[:id])
    end

    # Editing a book requires owning the library the book
    # belongs to, not just any library.
    def require_book_owner
      require_owner_of(@book.book_library)
    end

    # The signed-in account's live request for this book, if
    # any, whichever of its member records made it. The book
    # page reads this rather than the requests list, whose
    # owner-or-member split cannot see a member who also owns
    # a different library.
    def my_request_json(book)
      return nil unless current_user

      request = BorrowRequest.where(borrower_id: current_user.member_record_ids, book_id: book.id)
                             .where(status: %i[ pending approved ])
                             .recent_first.first
      request&.as_json(only: [ :id, :status ])
    end

    # Pending borrow requests for this book, for its owner's
    # eyes only: the book page offers approve and decline in
    # place, so a request can be decided where it is read
    # about instead of only from the Requests page.
    def pending_requests_json(book)
      return [] unless current_user&.owns?(book.book_library)

      BorrowRequest.where(book_id: book.id).pending.recent_first.includes(:borrower).map do |request|
        {
          "id" => request.id,
          "created_at" => request.created_at,
          "borrower" => {
            "id" => request.borrower.id,
            "name" => request.borrower.name,
            "overdue_books_count" => request.borrower.overdue_books_count
          }
        }
      end
    end

    # The signed-in account's own reading status on this exact
    # copy, whichever of its member records holds it, so the
    # book page can show their rating and let them change it
    # right there instead of sending them to the Nightstand.
    def my_reading_status_json(book)
      return nil unless current_user

      status = ReadingStatus.where(borrower_id: current_user.member_record_ids, book_id: book.id).first
      return nil unless status

      { "id" => status.id, "borrower_id" => status.borrower_id,
        "status" => status.status, "rating" => status.rating }
    end

    # Friends who own this book: every other copy of the same
    # work held by a different librarian in a library the
    # signed-in account can reach. A work matches by ISBN when
    # both copies carry one, and by title and author otherwise
    # (and title and author also catch a second edition with a
    # different ISBN). The viewer's own copies are not friends.
    def owner_copies_json(book)
      return [] unless current_user

      scope = Book.in_library.where(book_library_id: accessible_libraries.select(:id))
                  .includes(book_library: :owner)
      title_match = scope.where("LOWER(title) = ? AND LOWER(COALESCE(author, '')) = ?",
                                book.title.to_s.strip.downcase, book.author.to_s.strip.downcase)
      copies = book.isbn.present? ? scope.where(isbn: book.isbn).or(title_match) : title_match

      copies.filter_map do |copy|
        owner = copy.book_library&.owner
        next if owner.nil? || owner.id == current_user.id

        loan = copy.current_loan
        status = if loan
          "borrowed"
        elsif copy.available
          "available"
        else
          "checked_out"
        end
        {
          "book_id" => copy.id,
          "owner_id" => owner.id,
          "owner_name" => owner.name.presence || owner.email_address,
          "library_id" => copy.book_library_id,
          "library_name" => copy.book_library&.name,
          "available" => status == "available",
          "status" => status,
          "status_label" => { "available" => "Available", "borrowed" => "Borrowed", "checked_out" => "Checked out" }[status],
          "current_copy" => copy.id == book.id
        }
      end.sort_by { |entry| [ entry["available"] ? 0 : 1, entry["owner_name"].downcase ] }
    end

    # The lending story of this copy, oldest first: requests,
    # decisions, pickups, due dates and returns, told in words
    # relative to the viewer ("You accepted", "Sam picked it
    # up"). Only the librarian who owns the copy and the
    # borrower in each episode can see it; anyone else gets
    # nothing, so a book page never tells tales about members
    # to other members.
    def lending_timeline_json(book)
      return [] unless current_user

      viewer_owner = current_user.owns_library?(book.book_library)
      my_record_ids = current_user.member_record_ids
      requests = book.borrow_requests.includes(:borrower).order(:created_at).to_a
      loans = book.loans.includes(:borrower, :borrow_request).order(:checked_out_at).to_a

      paired_ids = loans.map(&:borrow_request_id).compact
      episodes = loans.map do |loan|
        request = loan.borrow_request
        if request.nil?
          # Loans approved before loans carried their request
          # pair by borrower and the approval moment instead.
          request = requests.find do |candidate|
            candidate.approved? && candidate.borrower_id == loan.borrower_id &&
              !paired_ids.include?(candidate.id) &&
              (loan.created_at - candidate.updated_at).abs <= 2.minutes
          end
          paired_ids << request.id if request
        end
        { loan: loan, request: request }
      end
      requests.each do |request|
        episodes << { loan: nil, request: request } unless paired_ids.include?(request.id)
      end

      events = []
      episodes.each do |episode|
        loan = episode[:loan]
        request = episode[:request]
        borrower = (loan || request).borrower
        next unless viewer_owner || my_record_ids.include?(borrower.id)

        mine = my_record_ids.include?(borrower.id)
        name = borrower.name
        if request
          events << timeline_event("requested", request.created_at,
                                   mine ? "You requested this book." : "#{name} requested #{viewer_owner ? 'your' : 'this'} book.")
          case request.status
          when "approved"
            events << timeline_event("accepted", request.updated_at,
                                     viewer_owner ? "You accepted." : (mine ? "Your request was accepted." : "Request accepted."))
          when "declined"
            events << timeline_event("declined", request.updated_at,
                                     viewer_owner ? "You declined the request." : (mine ? "Your request was declined." : "Request declined."))
          when "cancelled"
            events << timeline_event("cancelled", request.updated_at,
                                     mine ? "You cancelled the request." : "#{name} cancelled the request.")
          end
        end
        next unless loan

        if request
          if loan.picked_up_at
            events << timeline_event("picked_up", loan.picked_up_at,
                                     mine ? "You picked it up." : "#{name} picked it up.")
          end
        else
          events << timeline_event("checked_out", loan.checked_out_at,
                                   mine ? "You checked this book out." : "#{name} checked this book out.")
          # A direct lend is normally handed over on the spot,
          # so its pickup is the checkout and stays unlisted.
          # But a loan recorded earlier and only marked picked
          # up later (a seeded loan, say) has a real second
          # moment, and the timeline must show it: the pickup
          # was recorded either way, and a timeline that hides
          # it reads as if the button did nothing.
          if loan.picked_up_at && loan.picked_up_at > loan.checked_out_at + 1.minute
            events << timeline_event("picked_up", loan.picked_up_at,
                                     mine ? "You picked it up." : "#{name} picked it up.")
          end
        end
        events << timeline_event("due", loan.due_date, "Expected return")
        if loan.returned_at
          events << timeline_event("returned", loan.returned_at,
                                   mine ? "You returned it." : "#{name} returned it.")
        end
      end
      events.sort_by { |event| event["at"] }
    end

    def timeline_event(kind, at, label)
      { "kind" => kind, "at" => at, "label" => label }
    end

    # The viewer's own live recommendations of this work, so
    # the book page can say "you already recommended this to
    # Sam" instead of keeping a sent history. A work matches
    # the way copies do: same record, same ISBN, or same
    # title and author. Declined recommendations fall away:
    # a pass frees the book to be pressed on them again.
    def my_recommendations_json(book)
      return [] unless current_user

      Recommendation.where(recommender_id: current_user.member_record_ids, status: %i[ pending accepted ])
                    .includes(:book, :recipient).recent_first.limit(20).filter_map do |recommendation|
        other = recommendation.book
        same_work = other.id == book.id ||
                    (other.isbn.present? && book.isbn.present? && other.isbn == book.isbn) ||
                    (other.title.to_s.strip.downcase == book.title.to_s.strip.downcase &&
                     other.author.to_s.strip.downcase == book.author.to_s.strip.downcase)
        next unless same_work

        { "id" => recommendation.id, "recipient_name" => recommendation.recipient.name, "status" => recommendation.status }
      end
    end

    # Only allow a list of trusted parameters through.
    def book_params
      params.require(:book).permit(:title, :author, :description, :published_year, :available, :genre, :rating, :cover_url, :isbn, :edition, :condition, :condition_note)
    end
end
