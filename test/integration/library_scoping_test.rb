require "test_helper"

class LibraryScopingTest < ActionDispatch::IntegrationTest
  test "the books list shows only the current library's books" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    Book.create!(title: "Not In This Library", author: "Outsider", in_library: true, available: true, book_library: other)

    sign_in_as(users(:one))
    get books_path(format: :json)
    assert_response :success
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "The Great Gatsby"
    assert_not_includes titles, "Not In This Library"
  end

  test "the members list shows only the current library's members" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    Borrower.create!(name: "Not Our Member", book_library: other)

    owner = users(:two)
    owner.update!(owner: true)
    sign_in_as(owner)
    get borrowers_path(format: :json)
    assert_response :success
    names = JSON.parse(response.body).map { |b| b["name"] }
    assert_includes names, "Jane Smith"
    assert_not_includes names, "Not Our Member"
  end

  test "a member cannot open a book page from another library" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    foreign = Book.create!(title: "Not In This Library", author: "Outsider", in_library: true, available: true, book_library: other)

    users(:one).update!(borrower: borrowers(:excellent_borrower))
    sign_in_as(users(:one))

    get book_path(foreign, format: :json)
    assert_response :not_found

    get book_path(books(:available_book), format: :json)
    assert_response :success
  end

  test "an owner of a second library resolves to their own library" do
    other = BookLibrary.create!(name: "Second Library", owner: users(:one))
    own_book = Book.create!(title: "Second Library Book", author: "Insider", in_library: true, available: true, book_library: other)

    sign_in_as(users(:one))
    get books_path(format: :json)
    assert_response :success
    titles = JSON.parse(response.body).map { |b| b["title"] }
    assert_includes titles, "Second Library Book"
    assert_not_includes titles, "The Great Gatsby"

    get book_path(own_book, format: :json)
    assert_response :success
  end

  test "a signed-in non-member can still open a book page in the one catalogue" do
    sign_in_as(users(:one))
    get book_path(books(:available_book), format: :json)
    assert_response :success
  end

  test "the owner cannot edit a book from another library" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    foreign = Book.create!(title: "Not In This Library", author: "Outsider", in_library: true, available: true, book_library: other)

    owner = users(:two)
    owner.update!(owner: true)
    sign_in_as(owner)
    get edit_book_path(foreign)
    assert_response :not_found
  end
end
