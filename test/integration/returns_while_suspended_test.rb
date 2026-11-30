require "test_helper"

# The one exception to a suspension's freeze: returns. A
# suspended librarian can open her own library's book and
# member pages and record books coming back, so a book
# handed over during the suspension is never recorded late
# through no fault of the member. Everything else (edits,
# checkouts, due dates) stays frozen, and members still
# cannot see into the library at all.
class ReturnsWhileSuspendedTest < ActionDispatch::IntegrationTest
  setup do
    @librarian = users(:one)
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: @librarian)
    @book = Book.create!(title: "Out With Sam", author: "Some Author", in_library: true, available: true, book_library: @mayas)
    @member = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    @record = @member.activate_membership!(library: @mayas)
    @loan = @record.loans.create!(book: @book, checked_out_at: 1.week.ago, due_date: 1.week.from_now)
    @mayas.update!(suspended_at: Time.current)
  end

  test "the librarian can open the book page, with return rights but not ownership" do
    sign_in_as(@librarian)
    get book_url(@book), as: :json
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal false, payload["owned_by_current_user"]
    assert_equal true, payload["library_owned_by_current_user"]
    assert_equal true, payload["library_suspended"]
  end

  test "the librarian can open a member's page" do
    sign_in_as(@librarian)
    get borrower_url(@record), as: :json
    assert_response :success
  end

  test "the librarian can record a return while suspended" do
    sign_in_as(@librarian)
    post return_book_borrower_url(@record), params: { book_id: @book.id }, as: :json
    assert_response :success
    assert @loan.reload.returned_at.present?
    assert @book.reload.available?
  end

  test "everything else stays frozen for the librarian" do
    sign_in_as(@librarian)
    put book_url(@book), params: { book: { title: "A New Title" } }, as: :json
    assert_response :redirect
    assert_equal "Out With Sam", @book.reload.title

    post checkout_book_borrower_url(@record), params: { book_id: @book.id }, as: :json
    assert_response :redirect
  end

  test "a member still cannot open the suspended library's book page" do
    sign_in_as(@member)
    get book_url(@book), as: :json
    assert_response :not_found
  end

  test "unsuspension restores full ownership on the book page" do
    @mayas.update!(suspended_at: nil)
    sign_in_as(@librarian)
    get book_url(@book), as: :json
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal true, payload["owned_by_current_user"]
    assert_equal false, payload["library_suspended"]
  end
end
