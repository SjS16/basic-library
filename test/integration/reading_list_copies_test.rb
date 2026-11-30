require "test_helper"

class ReadingListCopiesTest < ActionDispatch::IntegrationTest
  test "the member payload carries copies from every library the account can reach" do
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Book.create!(title: "Dune", author: "Frank Herbert", in_library: true, available: true, book_library: second)
    wish = Book.create!(title: "Dune", author: "Frank Herbert", in_library: false, available: false, book_library: book_libraries(:main))
    users(:one).update!(borrower: borrowers(:excellent_borrower))
    ReadingStatus.create!(borrower: borrowers(:excellent_borrower), book: wish, status: :want_to_read)

    sign_in_as(users(:one))
    get borrower_path(borrowers(:excellent_borrower), format: :json)
    assert_response :success
    statuses = JSON.parse(response.body)["reading_statuses"]
    entry = statuses.find { |s| s["book"]["title"] == "Dune" }
    assert_equal [ "Second Library" ], entry["accessible_copies"].map { |c| c["library_name"] }
    assert_equal [ true ], entry["accessible_copies"].map { |c| c["available"] }
  end
end
