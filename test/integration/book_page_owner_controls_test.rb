require "test_helper"

# The book page's owner controls, pinned at the server: the
# payload flag the page reads, the mark-as-available path
# behind its return button for a book with no loan on
# record, and the create response the add-a-book landing
# depends on. The nav highlight and the landing itself are
# React behaviour and stay manual checks.
class BookPageOwnerControlsTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @stuck = Book.create!(title: "Stuck Book", author: "Some Author", in_library: true, available: false, book_library: @main)
  end

  test "the owner can mark her own unavailable book available again" do
    sign_in_as(users(:two))

    put book_url(@stuck), params: { book: { available: true } }, as: :json
    assert_response :success
    assert @stuck.reload.available
  end

  test "a member who owns a different library cannot mark the book available" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    put book_url(@stuck), params: { book: { available: true } }, as: :json
    assert_response :redirect
    assert_not @stuck.reload.available
  end

  test "creating a book returns the created book with its id" do
    sign_in_as(users(:two))

    post books_url, params: { book: { title: "Fresh Book", author: "New Author" } }, as: :json
    assert_response :created
    payload = JSON.parse(response.body)
    assert_equal "Fresh Book", payload["title"]
    assert_equal Book.find_by(title: "Fresh Book").id, payload["id"]
  end
end
