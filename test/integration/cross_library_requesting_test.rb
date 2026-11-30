require "test_helper"

# Phase 3, slice 2: requesting across libraries. A borrow
# request stands behind the member record in the book's own
# library, join requests and invites name their library, and a
# member's request list spans every library they belong to.
class CrossLibraryRequestingTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @maya = User.create!(name: "Maya", email_address: "maya@example.com", password: "password")
    @second = BookLibrary.create!(name: "Maya's Library", owner: @maya)
    @second_book = Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: @second)

    @sam = User.create!(name: "Sam Member", email_address: "sam@example.com", password: "password")
    @sam.activate_membership!(library: @main)
    @sam.activate_membership!(library: @second)
  end

  test "a request for a book in another library stands behind the record in that library" do
    sign_in_as(@sam)
    post borrow_requests_url, params: { borrow_request: { book_id: @second_book.id } }, as: :json
    assert_response :created

    request = BorrowRequest.last
    assert_equal @second_book, request.book
    assert_equal @sam.borrower_for(@second), request.borrower
    assert_not_equal @sam.borrower, request.borrower
  end

  test "a request for a book in a library the account does not belong to is refused" do
    outsider = User.create!(name: "Only Main", email_address: "onlymain@example.com", password: "password")
    outsider.activate_membership!(library: @main)

    sign_in_as(outsider)
    assert_no_difference "BorrowRequest.count" do
      post borrow_requests_url, params: { borrow_request: { book_id: @second_book.id } }, as: :json
    end
    assert_response :forbidden
  end

  test "a borrow request cannot pair a member record with a book from another library" do
    request = BorrowRequest.new(borrower: @sam.borrower_for(@main), book: @second_book, status: :pending)
    assert_not request.valid?
    assert request.errors[:base].present?
  end

  test "the member's request list spans every library they belong to" do
    @sam.borrower_for(@main).borrow_requests.create!(book: books(:available_book))
    @sam.borrower_for(@second).borrow_requests.create!(book: @second_book)

    sign_in_as(@sam)
    get borrow_requests_url, as: :json
    assert_response :success
    book_ids = JSON.parse(response.body)["borrow_requests"].map { |r| r["book"]["id"] }
    assert_includes book_ids, books(:available_book).id
    assert_includes book_ids, @second_book.id
  end

  test "approving a join request joins the account to the library the request names" do
    jo = User.create!(name: "Jo", email_address: "jo@example.com", password: "password")
    request = jo.membership_requests.create!(book_library: @second)

    sign_in_as(@maya)
    post approve_membership_request_url(request), as: :json
    assert_response :success

    assert jo.member_of?(@second)
    assert_not jo.member_of?(@main)
    assert_equal jo.borrower_for(@second), jo.reload.borrower
  end

  test "accepting an invite joins the account to the invited library" do
    jo = User.create!(name: "Jo", email_address: "jo@example.com", password: "password")
    invite = jo.membership_invites.create!(book_library: @second)

    sign_in_as(jo)
    post accept_membership_invite_url(invite), as: :json
    assert_response :success

    assert jo.member_of?(@second)
    assert_not jo.member_of?(@main)
  end
end
