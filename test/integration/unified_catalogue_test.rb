require "test_helper"

# Phase 3, slice 3: one catalogue, no switcher. My Shelves
# spans every library the account can reach and includes
# books that are out; each owner's join queue shows only
# their own library's requests; and the app owner's
# Librarians view looks across all libraries.
class UnifiedCatalogueTest < ActionDispatch::IntegrationTest
  test "shelves span the account's libraries and include checked-out books" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: second)
    stranger = BookLibrary.create!(name: "Stranger's Library")
    Book.create!(title: "Stranger Book", author: "Outsider", in_library: true, available: true, book_library: stranger)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get shelves_url, as: :json
    assert_response :success
    books = JSON.parse(response.body)["books"]
    titles = books.map { |b| b["title"] }
    assert_includes titles, "Dune"
    assert_includes titles, "1984"
    assert_not_includes titles, "Stranger Book"
    assert_equal false, books.find { |b| b["title"] == "1984" }["available"]
    assert_equal true, books.find { |b| b["title"] == "Dune" }["available"]
  end

  test "an owner's join queue shows only their own library's requests" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    jo = User.create!(name: "Jo", email_address: "jo@example.com", password: "password")
    amy = User.create!(name: "Amy", email_address: "amy@example.com", password: "password")
    jo.membership_requests.create!(book_library: book_libraries(:main))
    amys = amy.membership_requests.create!(book_library: second)

    sign_in_as(users(:one))
    get membership_requests_url, as: :json
    assert_response :success
    ids = JSON.parse(response.body)["membership_requests"].map { |r| r["id"] }
    assert_equal [ amys.id ], ids
  end

  test "the original library's owner still sees its join requests" do
    jo = User.create!(name: "Jo", email_address: "jo@example.com", password: "password")
    jos = jo.membership_requests.create!(book_library: book_libraries(:main))

    sign_in_as(users(:two))
    get membership_requests_url, as: :json
    assert_response :success
    ids = JSON.parse(response.body)["membership_requests"].map { |r| r["id"] }
    assert_includes ids, jos.id
  end

  test "the app owner sees every library with its book and member counts" do
    users(:two).update!(owner: true)
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: second)
    sign_in_as(users(:two))

    get librarians_url, as: :json
    assert_response :success
    libraries = JSON.parse(response.body)["libraries"]
    main = libraries.find { |l| l["name"] == "Steph's Library" }
    other = libraries.find { |l| l["name"] == "Second Library" }
    assert_equal 3, main["books_count"]
    assert_equal 3, main["members_count"]
    assert_equal users(:two).email_address, main["owner_email"]
    assert_equal 1, other["books_count"]
    assert_equal 1, other["available_count"]
    assert_equal 0, other["members_count"]
    assert_equal users(:one).email_address, other["owner_email"]
  end

  test "a library owner who is not the app owner cannot see the librarians view" do
    BookLibrary.create!(name: "Second Library", owner: users(:one))
    sign_in_as(users(:one))

    get librarians_url, as: :json
    assert_response :redirect
  end

  test "a book page payload says whether the reader owns the book's library" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    second_book = Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: second)
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get book_url(second_book), as: :json
    assert_response :success
    assert_equal true, JSON.parse(response.body)["owned_by_current_user"]

    get book_url(books(:available_book)), as: :json
    assert_response :success
    assert_equal false, JSON.parse(response.body)["owned_by_current_user"]
  end
end
