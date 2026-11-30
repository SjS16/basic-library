require "test_helper"

class WishlistMatchingScopeTest < ActionDispatch::IntegrationTest
  test "adding a wish that only a foreign library owns creates a local wishlist record" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    foreign = Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: other)
    member = User.create!(email_address: "wisher@example.com", password: "password", name: "Wisher", borrower: borrowers(:good_borrower))
    sign_in_as(member)

    assert_difference "Book.count", 1 do
      post "/borrowers/#{borrowers(:good_borrower).id}/wishlist_books.json",
           params: { book: { title: "Dune", author: "Frank Herbert" } }, as: :json
    end
    assert_response :created

    status = borrowers(:good_borrower).reading_statuses.order(:id).last
    assert_not_equal foreign, status.book
    assert_not status.book.in_library?
    assert_equal book_libraries(:main), status.book.book_library
  end
end
