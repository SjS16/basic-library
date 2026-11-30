require "test_helper"

# The Requests page feeds: an account that owns a library
# AND belongs to friends' libraries gets both sides — the
# queue for their own library and, separately, their own
# requests as a member.
class RequestsPageFeedsTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @owner = users(:two)
    @maya = User.create!(name: "Maya", email_address: "maya@example.com", password: "password")
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: @maya)
    @my_maya_record = Borrower.create!(name: "Steph", email: "steph@example.com", standing: 100, book_library: @mayas, user: @owner)
    @maya_book = Book.create!(title: "Dune", author: "Frank Herbert", book_library: @mayas, in_library: true, available: true)
    @my_request = BorrowRequest.create!(borrower: @my_maya_record, book: @maya_book)
  end

  test "an owner's feed carries their own member requests beside the queue" do
    sign_in_as(@owner)
    get "/borrow_requests.json"
    assert_response :success
    body = JSON.parse(response.body)
    assert_includes body["my_borrow_requests"].map { |r| r["id"] }, @my_request.id
    assert_not_includes body["borrow_requests"].map { |r| r["id"] }, @my_request.id
    mine = body["my_borrow_requests"].find { |r| r["id"] == @my_request.id }
    assert_equal "Maya's Library", mine.dig("book", "book_library", "name")
  end

  test "requests aimed at the owner's own library stay out of their own list" do
    own_record = Borrower.create!(name: "Steph", email: "steph@example.com", standing: 100, book_library: @main, user: @owner)
    own_book = Book.create!(title: "Own Shelf Book", author: "A Writer", book_library: @main, in_library: true, available: true)
    own_request = BorrowRequest.create!(borrower: own_record, book: own_book)
    sign_in_as(@owner)
    get "/borrow_requests.json"
    body = JSON.parse(response.body)
    assert_not_includes body["my_borrow_requests"].map { |r| r["id"] }, own_request.id
    assert_includes body["borrow_requests"].map { |r| r["id"] }, own_request.id
  end

  test "an owner's own join requests ride along with the queue" do
    jules_library = BookLibrary.create!(name: "Jules's Library", owner: users(:one))
    join = MembershipRequest.create!(user: @owner, book_library: jules_library, status: :pending)
    sign_in_as(@owner)
    get "/membership_requests.json"
    assert_response :success
    body = JSON.parse(response.body)
    assert_includes body["my_membership_requests"].map { |r| r["id"] }, join.id
    assert_not_includes body["membership_requests"].map { |r| r["id"] }, join.id
    mine = body["my_membership_requests"].find { |r| r["id"] == join.id }
    assert_equal "Jules's Library", mine.dig("book_library", "name")
  end

  test "a plain member's own requests appear in both lists" do
    sam = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    sam_record = Borrower.create!(name: "Sam", email: "sam@example.com", standing: 100, book_library: @mayas, user: sam)
    sams_request = BorrowRequest.create!(borrower: sam_record, book: @maya_book)
    sign_in_as(sam)
    get "/borrow_requests.json"
    body = JSON.parse(response.body)
    assert_includes body["borrow_requests"].map { |r| r["id"] }, sams_request.id
    assert_includes body["my_borrow_requests"].map { |r| r["id"] }, sams_request.id
  end

  test "the feed carries each approved request's loan outcome" do
    request = BorrowRequest.create!(borrower: borrowers(:excellent_borrower), book: books(:another_available_book))
    sign_in_as(@owner)
    post "/borrow_requests/#{request.id}/approve"
    assert_response :success
    get "/borrow_requests.json"
    entry = JSON.parse(response.body)["borrow_requests"].find { |r| r["id"] == request.id }
    assert entry["loan"], "an approved request should carry its loan"
    assert_nil entry["loan"]["returned_at"]

    Loan.find_by!(borrow_request_id: request.id).update!(returned_at: Time.current)
    get "/borrow_requests.json"
    entry = JSON.parse(response.body)["borrow_requests"].find { |r| r["id"] == request.id }
    assert entry["loan"]["returned_at"].present?
  end
end
