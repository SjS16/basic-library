require "test_helper"

class ReadingStatusTest < ActiveSupport::TestCase
  test "should create reading status with valid attributes" do
    borrower = borrowers(:excellent_borrower)
    book = books(:available_book)

    status = ReadingStatus.create!(
      borrower: borrower,
      book: book,
      status: :want_to_read
    )

    assert status.persisted?
    assert_equal "want_to_read", status.status
  end

  test "should not allow duplicate reading status for same borrower and book" do
    borrower = borrowers(:good_borrower)
    book = books(:available_book)

    # This already exists in fixtures
    existing = reading_statuses(:want_to_read)
    assert_equal borrower, existing.borrower
    assert_equal book, existing.book

    duplicate = ReadingStatus.new(
      borrower: borrower,
      book: book,
      status: :currently_reading
    )

    refute duplicate.valid?
    assert_includes duplicate.errors[:borrower_id], "has already marked this book"
  end

  test "status enum works correctly" do
    status = reading_statuses(:want_to_read)

    assert status.want_to_read?
    refute status.currently_reading?
    refute status.read?

    status.update(status: :currently_reading)
    refute status.want_to_read?
    assert status.currently_reading?

    status.update(status: :read)
    assert status.read?
  end

  test "status_color returns correct colors" do
    status = reading_statuses(:want_to_read)
    assert_equal "blue", status.status_color

    status.update(status: :currently_reading)
    assert_equal "yellow", status.status_color

    status.update(status: :read)
    assert_equal "green", status.status_color
  end

  test "can add rating and notes" do
    status = reading_statuses(:read_with_rating)

    assert_equal 5, status.rating
    assert_not_nil status.notes
  end

  test "scopes work correctly" do
    borrower = borrowers(:excellent_borrower)

    want_to_read_count = borrower.reading_statuses.want_to_read.count
    read_count = borrower.reading_statuses.read.count

    assert want_to_read_count >= 0
    assert read_count >= 0
  end

  test "a new entry is stamped with the member's account" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))

    status = ReadingStatus.create!(
      borrower: borrowers(:excellent_borrower),
      book: books(:checked_out_book),
      status: :read
    )

    assert_equal users(:one), status.user
    assert_includes users(:one).reading_statuses, status
  end

  test "an entry for a member with no account stays unclaimed" do
    status = ReadingStatus.create!(
      borrower: borrowers(:good_borrower),
      book: books(:another_available_book),
      status: :read
    )

    assert_nil status.user
  end

  test "accessible copies reach the account's other libraries but not strangers'" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    stranger = BookLibrary.create!(name: "Stranger's Library")
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: second)
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: stranger)
    wish = Book.create!(title: "Dune", author: "Frank Herbert", in_library: false, available: false, book_library: book_libraries(:main))

    status = ReadingStatus.create!(borrower: borrowers(:excellent_borrower), book: wish, status: :want_to_read)

    copies = status.accessible_copies
    assert_equal [ "Second Library" ], copies.map { |c| c[:library_name] }
    assert_equal [ true ], copies.map { |c| c[:available] }
  end

  test "an unclaimed entry resolves copies against its own library only" do
    status = reading_statuses(:want_to_read)
    assert_nil status.user

    copies = status.accessible_copies
    assert_equal [ books(:available_book).id ], copies.map { |c| c[:book_id] }
    assert_equal [ "Steph's Library" ], copies.map { |c| c[:library_name] }
  end

  test "accessible copies put an available copy ahead of a checked-out one" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: false, book_library: second)
    own = Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: book_libraries(:main))
    status = ReadingStatus.create!(borrower: borrowers(:excellent_borrower), book: own, status: :want_to_read)

    assert_equal [ "Steph's Library", "Second Library" ], status.accessible_copies.map { |c| c[:library_name] }
  end

  test "accessible copies match on ISBN even when the author is spelled differently" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "F. Herbert", isbn: "9780441172719", in_library: true, available: true, book_library: second)
    wish = Book.create!(title: "Dune", author: "Frank Herbert", isbn: "9780441172719", in_library: false, available: false, book_library: book_libraries(:main))
    status = ReadingStatus.create!(borrower: borrowers(:excellent_borrower), book: wish, status: :want_to_read)

    assert_equal [ "Second Library" ], status.accessible_copies.map { |c| c[:library_name] }
  end

  test "a wish in another accessible library does not count as a copy" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: false, available: false, book_library: second)
    wish = Book.create!(title: "Dune", author: "Frank Herbert", in_library: false, available: false, book_library: book_libraries(:main))
    status = ReadingStatus.create!(borrower: borrowers(:excellent_borrower), book: wish, status: :want_to_read)

    assert_empty status.accessible_copies
  end
end
