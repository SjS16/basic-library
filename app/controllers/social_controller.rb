class SocialController < ApplicationController
  # GET /social — the app shell; React renders the page.
  # GET /social.json — the social page's whole payload: the
  # viewer's own reading statistics, what friends have added
  # and been reading, their reviews, and the want-to-borrow
  # lists on both sides of a lend. Everything is scoped to
  # the libraries the viewer can reach, and friend activity
  # only ever comes from member records inside those shared
  # libraries: reading habits are shared with the people you
  # share shelves with, and with nobody else.
  def index
    respond_to do |format|
      format.html { render "home/index" }
      format.json do
        return render json: { error: "Sign in first." }, status: :unauthorized unless current_user

        render json: {
          stats: stats_json,
          network: network_json,
          recently_added: recently_added_json,
          friend_activity: friend_activity_json,
          reviews: reviews_json,
          your_wants: your_wants_json,
          friends_wants: friends_wants_json,
          recommendations: recommendations_json
        }
      end
    end
  end

  private

  def usable_owned_library
    library = current_user.owned_library
    library unless library&.suspended?
  end

  # The viewer's own list entries, whichever record or
  # account link carries them.
  def my_statuses
    ReadingStatus.where(user_id: current_user.id)
                 .or(ReadingStatus.where(borrower_id: current_user.member_record_ids))
  end

  # Recommendations waiting on the viewer, whichever of
  # their records each one was addressed to. Deciding on
  # them happens on My Nightstand; here they are simply
  # part of the social picture.
  def recommendations_json
    Recommendation.where(recipient_id: current_user.member_record_ids).pending
                  .includes(:book, :recommender).recent_first.limit(10).map do |recommendation|
      book = recommendation.book
      {
        id: recommendation.id,
        note: recommendation.note,
        recommender_name: recommendation.recommender.name,
        book: { id: book.id, title: book.title, author: book.author, in_library: book.in_library?, cover_url: book.cover_url }
      }
    end
  end

  def stats_json
    loans = Loan.where(borrower_id: current_user.member_record_ids)
    returned = loans.where.not(returned_at: nil)
    ratings = my_statuses.where.not(rating: nil)
    stats = {
      read_count: my_statuses.read.count,
      currently_reading_count: my_statuses.currently_reading.count,
      want_to_read_count: my_statuses.want_to_read.count,
      borrowed_count: loans.count,
      currently_borrowed_count: loans.active.count,
      on_time_percentage: returned.count.zero? ? nil : (returned.where("returned_at <= due_date").count * 100.0 / returned.count).round,
      average_rating_given: ratings.average(:rating)&.to_f&.round(1),
      ratings_count: ratings.count
    }
    if (library = usable_owned_library)
      lent = Loan.joins(:book).where(books: { book_library_id: library.id })
      stats[:lent_count] = lent.count
      stats[:currently_lent_count] = lent.active.count
      stats[:books_added_this_year] = library.books.in_library.where("books.created_at >= ?", Time.current.beginning_of_year).count
      stats[:library_name] = library.name
    end
    stats
  end

  # The community dashboard: the shape of the viewer's whole
  # network, meaning every library they can reach. Shared
  # counts every lend that has ever happened on those
  # shelves, by anyone.
  def network_json
    library_ids = accessible_libraries.select(:id)
    books = Book.in_library.where(book_library_id: library_ids)
    {
      total_books: books.count,
      available_books: books.where(available: true).count,
      shared_loans: Loan.joins(:book).where(books: { book_library_id: library_ids }).count
    }
  end

  # Member records inside the viewer's shared libraries,
  # minus the viewer's own records: the friends.
  def friend_statuses
    shared_record_ids = Borrower.where(book_library_id: accessible_libraries.select(:id))
                                .where.not(id: current_user.member_record_ids)
                                .select(:id)
    ReadingStatus.where(borrower_id: shared_record_ids).includes(:borrower, book: :book_library)
  end

  def recently_added_json
    Book.in_library.where(book_library_id: accessible_libraries.select(:id))
        .includes(book_library: :owner).order(created_at: :desc).limit(20)
        .filter_map do |book|
          owner = book.book_library&.owner
          next if owner.nil? || owner.id == current_user.id

          {
            id: book.id, title: book.title, author: book.author, cover_url: book.cover_url,
            available: book.available, library_name: book.book_library&.name,
            owner_name: owner.name.presence || owner.email_address, created_at: book.created_at
          }
        end.first(10)
  end

  def friend_activity_json
    friend_statuses.where(status: %i[ currently_reading read ]).order(updated_at: :desc).limit(15).map do |status|
      {
        id: status.id,
        member_name: status.borrower.name,
        action: status.currently_reading? ? "started reading" : "finished",
        book: book_json(status.book),
        library_name: status.borrower.book_library&.name,
        at: status.updated_at
      }
    end
  end

  def reviews_json
    friend_statuses.where("rating IS NOT NULL OR (notes IS NOT NULL AND notes != '')")
                   .order(updated_at: :desc).limit(15).map do |status|
      {
        id: status.id,
        member_name: status.borrower.name,
        rating: status.rating,
        notes: status.notes,
        book: book_json(status.book),
        library_name: status.borrower.book_library&.name,
        at: status.updated_at
      }
    end
  end

  # The viewer's own wants that actually sit on a shelf
  # somewhere they can reach, with the best copy to ask for.
  def your_wants_json
    my_statuses.want_to_read.includes(:book).order(updated_at: :desc).limit(20).filter_map do |status|
      copy = status.accessible_copies.first
      next unless copy

      {
        status_id: status.id,
        title: status.book.title,
        author: status.book.author,
        cover_url: copy[:cover_url],
        copy_book_id: copy[:book_id],
        library_name: copy[:library_name],
        available: copy[:available]
      }
    end.first(15)
  end

  # Members of the viewer's own library who want a book the
  # viewer's shelves hold: lending opportunities, already
  # asked for.
  def friends_wants_json
    library = usable_owned_library
    return [] unless library

    member_ids = library.borrowers.where.not(id: current_user.member_record_ids).select(:id)
    ReadingStatus.want_to_read.where(borrower_id: member_ids)
                 .includes(:borrower, :book).order(updated_at: :desc).limit(20).filter_map do |status|
      copy = status.accessible_copies.find { |candidate| candidate[:library_id] == library.id }
      next unless copy

      {
        status_id: status.id,
        member_name: status.borrower.name,
        title: status.book.title,
        author: status.book.author,
        cover_url: copy[:cover_url],
        copy_book_id: copy[:book_id],
        available: copy[:available]
      }
    end.first(15)
  end

  def book_json(book)
    { id: book.id, title: book.title, author: book.author, cover_url: book.cover_url }
  end
end
