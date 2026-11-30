require "test_helper"

# The book page carries the viewer's own request state in
# its payload. It used to read the requests list instead,
# whose owner-or-member split follows the home library: a
# member who also owns a different library (the app owner
# herself, say) never saw her request register, the button
# stayed live, and a second click met the duplicate error.
class BookPageRequestStateTest < ActionDispatch::IntegrationTest
  test "the book page names the viewer's live request even when they own another library" do
    owner = users(:two) # owns the fixture library
    mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    book = Book.create!(title: "Cross Library Read", author: "Some Author", in_library: true, available: true, book_library: mayas)
    record = owner.activate_membership!(library: mayas)
    request = record.borrow_requests.create!(book: book)

    sign_in_as(owner)
    get book_url(book), as: :json
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal request.id, payload.dig("my_request", "id")
    assert_equal "pending", payload.dig("my_request", "status")
  end

  test "the book page has no request state for a viewer who has not asked" do
    book = Book.create!(title: "Unrequested", author: "Some Author", in_library: true, available: true, book_library: book_libraries(:main))
    sign_in_as(users(:one))
    get book_url(book), as: :json
    assert_response :success
    assert_nil JSON.parse(response.body)["my_request"]
  end
end
