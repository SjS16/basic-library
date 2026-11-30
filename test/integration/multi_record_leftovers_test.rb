require "test_helper"

# Leftovers from the one-record era, found by auditing after
# the nightstand bug: places that resolved a person, a
# recipient, or a member record through the account's
# primary record or the app-owner flag, in a world where an
# account holds one record per library and every library
# has its own librarian.
class MultiRecordLeftoversTest < ActionDispatch::IntegrationTest
  setup do
    @app_owner = users(:two)
    @app_owner.update!(owner: true)
    @main = book_libraries(:main) # owned by the app owner
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    @maya_book = Book.create!(title: "Maya's Copy", author: "Some Author", in_library: true, available: true, book_library: @mayas)
    @member = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    @home_record = @member.activate_membership!(library: @main)
    @maya_record = @member.activate_membership!(library: @mayas)
  end

  test "a borrow request notifies the book's librarian, not the app owner" do
    sign_in_as(@member)
    post borrow_requests_url, params: { borrow_request: { book_id: @maya_book.id } }, as: :json
    assert_response :created
    assert Notification.exists?(user: users(:one), kind: "borrow_request_received", borrower: @maya_record)
    assert_not Notification.exists?(user: @app_owner, kind: "borrow_request_received", borrower: @maya_record)
  end

  test "the borrow request email goes to the book's librarian" do
    request = @maya_record.borrow_requests.create!(book: @maya_book)
    mail = LibraryMailer.borrow_request_received(request)
    assert_equal [ users(:one).email_address ], mail.to
  end

  test "an approval notifies a member whose record is not their primary one" do
    request = @maya_record.borrow_requests.create!(book: @maya_book)
    sign_in_as(users(:one))
    post approve_borrow_request_url(request), as: :json
    assert_response :success
    assert Notification.exists?(user: @member, kind: "borrow_request_approved", borrower: @maya_record)
  end

  test "a title request for another library's book stands on the record in that library" do
    sign_in_as(@member)
    post "/borrowers/#{@home_record.id}/title_requests.json", params: { book: { title: "Maya's Copy", author: "Some Author" } }
    assert_response :created
    assert_equal "requested", JSON.parse(response.body)["outcome"]
    assert_equal @maya_record, BorrowRequest.last.borrower
  end

  test "a member can change their reading list on a non-primary record" do
    sign_in_as(@member)
    post borrower_reading_statuses_url(@maya_record), params: { reading_status: { book_id: @maya_book.id, status: "want_to_read" } }, as: :json
    assert_response :created
  end

  test "a member can add a wish on a non-primary record" do
    sign_in_as(@member)
    post "/borrowers/#{@maya_record.id}/wishlist_books.json", params: { book: { title: "A Future Wish", author: "Some Author" } }
    assert_response :created
  end

  test "a stranger still cannot touch someone else's list" do
    stranger = User.create!(name: "Stranger", email_address: "stranger@example.com", password: "password")
    sign_in_as(stranger)
    post borrower_reading_statuses_url(@maya_record), params: { reading_status: { book_id: @maya_book.id, status: "want_to_read" } }, as: :json
    assert_response :forbidden
  end
end
