class ReadingStatus < ApplicationRecord
  belongs_to :borrower
  belongs_to :book
  # The personal side of the list (multi-library phase 2): an
  # entry also belongs to the member's account, so the list can
  # live with the person rather than only with one library's
  # member record. Stamped from the member record's account when
  # the entry is created; the phase 2 migration claimed the
  # existing entries the same way.
  belongs_to :user, optional: true

  before_validation :assign_user_from_borrower, on: :create

  # Status enum: want_to_read, currently_reading, read
  enum :status, {
    want_to_read: 0,
    currently_reading: 1,
    read: 2
  }

  validates :status, presence: true
  validates :rating, numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 5, allow_nil: true }
  validates :borrower_id, uniqueness: { scope: :book_id, message: "has already marked this book" }

  # A to-be-read list is an intention queue, not an archive, so it is
  # capped. The read list is deliberately unlimited: it is the member's
  # history, ratings and notes included.
  TBR_LIMIT = 20
  validate :tbr_list_not_full, if: :want_to_read?

  # Scopes
  scope :want_to_read, -> { where(status: :want_to_read) }
  scope :currently_reading, -> { where(status: :currently_reading) }
  scope :read, -> { where(status: :read) }

  # Provenance: if this entry is on the list because someone
  # recommended the book and the member accepted, name them, and
  # keep their note attached to the entry.
  def accepted_recommendation
    Recommendation.where(recipient: borrower, book: book, status: :accepted).order(created_at: :desc).first
  end

  def recommended_by_name
    accepted_recommendation&.recommender&.name
  end

  def recommendation_note
    accepted_recommendation&.note
  end

  # Copies of this entry's title that sit on real shelves in the
  # libraries the entry's account can access, best first (an
  # available copy beats a checked-out one). Matching is ISBN
  # first, then title + author, the same rule the rest of the
  # app uses. An entry whose member has no account yet resolves
  # against its own library only, which is exactly what the list
  # showed before personal-side lists existed. The list page
  # renders the first copy as the entry's chip: "In Maya's
  # library · Available".
  def accessible_copies
    libraries = user ? user.accessible_libraries : BookLibrary.where(id: book.book_library_id)
    Book.in_library.where(book_library_id: libraries.select(:id)).includes(:book_library)
        .select { |copy| same_book?(copy) }
        .sort_by { |copy| [ copy.available? ? 0 : 1, copy.book_library.name.to_s.downcase ] }
        .map { |copy| { book_id: copy.id, library_id: copy.book_library_id, library_name: copy.book_library.name, available: copy.available, cover_url: copy.cover_url, title: copy.title, author: copy.author } }
  end

  # Helper to get status badge info
  def status_color
    case status.to_sym
    when :want_to_read then "blue"
    when :currently_reading then "yellow"
    when :read then "green"
    end
  end

  private

  def assign_user_from_borrower
    # The member record's account, by either link: the record
    # carries user_id, and the account's primary-record link
    # (users.borrower_id, read as borrower.account) names the
    # same account for records that predate the move.
    self.user ||= borrower&.user || borrower&.account
  end

  # The same book, for list-matching purposes: a shared ISBN is
  # decisive; otherwise the title and author must match, casing
  # aside. A different edition still counts as a copy of the
  # title, which is what a reading list cares about.
  def same_book?(copy)
    return true if book.isbn.present? && copy.isbn.present? && book.isbn == copy.isbn

    copy.title.to_s.strip.downcase == book.title.to_s.strip.downcase &&
      copy.author.to_s.strip.downcase == book.author.to_s.strip.downcase
  end

  def tbr_list_not_full
    return unless borrower

    # The cap guards the person's list, so it counts the
    # account's entries when the entry carries an account.
    others = (user ? user.reading_statuses : borrower.reading_statuses).where(status: :want_to_read)
    others = others.where.not(id: id) if persisted?
    if others.count >= TBR_LIMIT
      errors.add(:base, "The to-be-read list is full (max #{TBR_LIMIT}). Move a book to Read or remove one to add another.")
    end
  end
end
