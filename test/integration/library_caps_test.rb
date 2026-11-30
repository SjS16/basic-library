require "test_helper"

# Per-library caps: the app owner sets the most books a
# library may hold and the most members it may have. A blank
# cap means no limit. The caps bite where books and member
# records are created, whichever door they come through.
class LibraryCapsTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
  end

  test "the app owner sets caps from the librarians endpoint" do
    users(:two).update!(owner: true)
    sign_in_as(users(:two))
    put librarian_url(@main), params: { book_library: { max_books: 10, max_members: 4 } }, as: :json
    assert_response :success
    assert_equal 10, @main.reload.max_books
    assert_equal 4, @main.reload.max_members
  end

  test "a librarian who is not the app owner cannot set caps" do
    BookLibrary.create!(name: "Second Library", owner: users(:one))
    sign_in_as(users(:one))
    put librarian_url(@main), params: { book_library: { max_books: 10 } }, as: :json
    assert_response :redirect
    assert_nil @main.reload.max_books
  end

  test "a library at its book cap refuses another book, but not a wishlist record" do
    @main.update!(max_books: 3) # the fixtures already hold three
    book = Book.create(title: "One Too Many", author: "Some Author", in_library: true, book_library: @main)
    assert_not book.persisted?
    assert book.errors[:base].present?

    wish = Book.new(title: "Only a Wish", author: "Some Author", in_library: false, book_library: @main)
    assert wish.valid?
  end

  test "raising the book cap lets the book in" do
    @main.update!(max_books: 4)
    assert_difference "Book.count", 1 do
      Book.create!(title: "Room For One", author: "Some Author", in_library: true, book_library: @main)
    end
  end

  test "a library at its member cap refuses another member record" do
    @main.update!(max_members: 3) # the fixtures already hold three readers
    borrower = Borrower.new(name: "One Too Many", book_library: @main, standing: 100)
    assert_not borrower.valid?
    assert borrower.errors[:base].present?
  end

  test "joining a full library fails and creates nothing" do
    @main.update!(max_members: 3)
    hopeful = User.create!(name: "Hopeful", email_address: "hopeful@example.com", password: "password")
    assert_no_difference "Borrower.count" do
      assert_raises(ActiveRecord::RecordInvalid) { hopeful.activate_membership!(library: @main) }
    end
    assert_not hopeful.member_of?(@main)
  end

  test "an uncapped library takes books and members as before" do
    assert_difference "Book.count", 1 do
      Book.create!(title: "No Cap Here", author: "Some Author", in_library: true, book_library: @main)
    end
    assert_difference "Borrower.count", 1 do
      Borrower.create!(name: "Welcome", book_library: @main, standing: 100)
    end
  end
end
