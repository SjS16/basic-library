require "test_helper"

# The book page carries its pending borrow requests for the
# owner, so a request can be approved or declined in place
# instead of only from the Requests page. Nobody else sees
# the list: who is waiting on a book is the owner's business.
class BookPagePendingRequestsTest < ActionDispatch::IntegrationTest
  test "the owner sees pending requests for their book in the page payload" do
    book = books(:available_book)
    request = borrowers(:excellent_borrower).borrow_requests.create!(book: book)

    sign_in_as(users(:two)) # owns the fixture library
    get book_url(book), as: :json
    assert_response :success
    pending = JSON.parse(response.body)["pending_requests"]
    assert_equal [ request.id ], pending.map { |entry| entry["id"] }
    assert_equal "John Doe", pending.first.dig("borrower", "name")
  end

  test "handled requests and requests for other books do not appear" do
    book = books(:available_book)
    borrowers(:excellent_borrower).borrow_requests.create!(book: book, status: :declined)
    borrowers(:good_borrower).borrow_requests.create!(book: books(:another_available_book))

    sign_in_as(users(:two))
    get book_url(book), as: :json
    assert_response :success
    assert_equal [], JSON.parse(response.body)["pending_requests"]
  end

  test "a member who does not own the library sees no pending requests" do
    book = books(:available_book)
    borrowers(:excellent_borrower).borrow_requests.create!(book: book)
    borrowers(:good_borrower).update!(user: users(:one))

    sign_in_as(users(:one))
    get book_url(book), as: :json
    assert_response :success
    assert_equal [], JSON.parse(response.body)["pending_requests"]
  end
end
