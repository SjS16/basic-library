require "test_helper"

# Managing a library requires owning THAT library. An account
# that owns one library and belongs to another is only a member
# in the second: it can visit and request there, but the manage
# actions (books, readers, lending, approvals) refuse.
class LibraryOwnershipTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    @second_book = Book.create!(title: "Second Book", author: "Some Author", in_library: true, available: true, book_library: @second)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))
  end

  test "a member cannot edit or delete books in a library they only belong to, but can in their own" do
    patch book_path(books(:available_book)), params: { book: { title: "Hijacked" } }
    assert_redirected_to root_path
    assert_equal "The Great Gatsby", books(:available_book).reload.title

    assert_no_difference "Book.count" do
      delete book_path(books(:available_book))
    end
    assert_redirected_to root_path

    patch book_path(@second_book), params: { book: { title: "Renamed" } }
    assert_redirected_to book_path(@second_book)
    assert_equal "Renamed", @second_book.reload.title
  end

  test "adding books and readers anchors to the library the account owns" do
    assert_difference "Book.count", 1 do
      post books_path, params: { book: { title: "Properly Added", author: "Some Author" } }
    end
    assert_equal @second, Book.find_by(title: "Properly Added").book_library
    assert_difference "Borrower.count", 1 do
      post borrowers_path, params: { borrower: { name: "Second Reader" } }
    end
    assert_equal @second, Borrower.find_by(name: "Second Reader").book_library
  end

  test "a member with no library of their own cannot add books or readers" do
    member_only = User.create!(name: "Member Only", email_address: "memberonly@example.com", password: "password")
    member_only.activate_membership!(library: @main)
    sign_in_as(member_only)

    assert_no_difference "Book.count" do
      post books_path, params: { book: { title: "Snuck In", author: "Some Author" } }
    end
    assert_redirected_to root_path
    assert_no_difference "Borrower.count" do
      post borrowers_path, params: { borrower: { name: "Snuck In" } }
    end
    assert_redirected_to root_path
  end

  test "a member cannot check out books in a library they only belong to" do
    assert_no_difference "Loan.count" do
      post checkout_book_borrower_path(borrowers(:good_borrower)), params: { book_id: books(:available_book).id }, as: :json
    end
    assert_response :redirect
  end

  test "borrow request approvals require owning the book's library, and the owner queue is scoped to the library in play" do
    request = BorrowRequest.create!(borrower: borrowers(:good_borrower), book: books(:another_available_book), status: "pending")

    post approve_borrow_request_path(request), as: :json
    assert_response :redirect
    assert request.reload.pending?

    get "/borrow_requests.json"
    assert_response :success
    assert_empty JSON.parse(response.body)["borrow_requests"]
  end

  test "membership approvals require owning the library the request names, and /me reports the home library" do
    hopeful = User.create!(name: "Hopeful", email_address: "hopeful@example.com", password: "password")
    join_main = MembershipRequest.create!(user: hopeful, book_library: @main)

    post approve_membership_request_path(join_main), as: :json
    assert_response :redirect
    assert join_main.reload.pending?

    get "/me.json"
    payload = JSON.parse(response.body)
    assert_equal true, payload["current_library_owner"]
    assert_equal @second.id, payload["current_library_id"]

    join_second = MembershipRequest.create!(user: hopeful, book_library: @second)
    post approve_membership_request_path(join_second), as: :json
    assert_response :success
    assert join_second.reload.approved?
    assert hopeful.member_of?(@second)
  end
end
