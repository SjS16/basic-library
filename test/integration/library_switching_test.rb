require "test_helper"

class LibrarySwitchingTest < ActionDispatch::IntegrationTest
  test "an account with two libraries can switch between them" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Second Library Book", author: "Insider", in_library: true, available: true, book_library: second)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    # The owned library wins by default.
    get books_path(format: :json)
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "Second Library Book"
    assert_not_includes titles, "The Great Gatsby"

    # Switch to the library they belong to as a member.
    post "/libraries/switch", params: { library_id: book_libraries(:main).id }
    assert_response :redirect
    get books_path(format: :json)
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "The Great Gatsby"
    assert_not_includes titles, "Second Library Book"
  end

  test "switching to a library the account cannot reach is ignored" do
    stranger = BookLibrary.create!(name: "Stranger's Library")
    Book.create!(title: "Stranger Book", author: "Outsider", in_library: true, available: true, book_library: stranger)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    post "/libraries/switch", params: { library_id: stranger.id }
    get books_path(format: :json)
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "The Great Gatsby"
    assert_not_includes titles, "Stranger Book"
  end

  test "the me payload lists the account's libraries and the one in play" do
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

  test "switching back restores the first library" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Second Library Book", author: "Insider", in_library: true, available: true, book_library: second)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    post "/libraries/switch", params: { library_id: book_libraries(:main).id }
    post "/libraries/switch", params: { library_id: second.id }
    get books_path(format: :json)
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "Second Library Book"
    assert_not_includes titles, "The Great Gatsby"
  end

  test "a choice whose library has gone away falls back gracefully" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    post "/libraries/switch", params: { library_id: second.id }
    second.destroy
    get books_path(format: :json)
    assert_response :success
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "The Great Gatsby"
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
