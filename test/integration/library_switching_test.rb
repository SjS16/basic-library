require "test_helper"

# Phase 3 retired the library switcher: an account's home
# library is resolved from what it owns, then what it belongs
# to, and browsing spans every library it can reach. These
# tests pin the resolution that replaced switching.
class LibraryResolutionTest < ActionDispatch::IntegrationTest
  test "the home library is the owned one when the account also belongs to another" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Second Library Book", author: "Insider", in_library: true, available: true, book_library: second)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get books_path(format: :json)
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "Second Library Book"
    assert_not_includes titles, "The Great Gatsby"
  end

  test "the switch endpoint is gone" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    post "/libraries/switch", params: { library_id: book_libraries(:main).id }
    assert_response :not_found
  end

  test "the me payload lists the account's libraries and its home library" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get "/me.json"
    assert_response :success
    payload = JSON.parse(response.body)
    names = payload["libraries"].map { |l| l["name"] }
    assert_includes names, "Steph's Library"
    assert_includes names, "Second Library"
    assert_equal second.id, payload["current_library_id"]
  end

  test "the me payload for a plain member lists just their library" do
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get "/me.json"
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal [ "Steph's Library" ], payload["libraries"].map { |l| l["name"] }
    assert_equal book_libraries(:main).id, payload["current_library_id"]
  end
end
