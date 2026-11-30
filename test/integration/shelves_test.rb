require "test_helper"

# My Shelves: the unified catalogue. It shows every book,
# available or out, only from libraries the signed-in
# account can reach, each tagged with its library.
class ShelvesTest < ActionDispatch::IntegrationTest
  test "the shelves union books across the account's libraries, tagged by library" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: second)
    Book.create!(title: "Dune Messiah", author: "Frank Herbert", in_library: true, available: false, book_library: second)
    foreign = BookLibrary.create!(name: "Foreign Library")
    Book.create!(title: "Foreign Book", author: "Outsider", in_library: true, available: true, book_library: foreign)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get "/shelves.json"
    assert_response :success
    payload = JSON.parse(response.body)
    titles = payload["books"].map { |b| b["title"] }
    assert_includes titles, "The Great Gatsby"
    assert_includes titles, "Dune"
    assert_includes titles, "1984", "checked-out books are on the shelves, flagged as out"
    assert_includes titles, "Dune Messiah", "checked-out books are on the shelves, flagged as out"
    assert_not_includes titles, "Foreign Book", "another library's books never leak in"
    dune = payload["books"].find { |b| b["title"] == "Dune" }
    assert_equal "Second Library", dune["library_name"]
    assert_equal true, dune["available"]
    messiah = payload["books"].find { |b| b["title"] == "Dune Messiah" }
    assert_equal false, messiah["available"]
    assert_equal [ "Second Library", "Steph's Library" ], payload["libraries"].map { |l| l["name"] }.sort
  end

  test "an account with no libraries sees empty shelves" do
    sign_in_as(users(:one))

    get "/shelves.json"
    assert_response :success
    assert_empty JSON.parse(response.body)["books"]
  end
end
