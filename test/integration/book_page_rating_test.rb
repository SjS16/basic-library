require "test_helper"

# Rating from the book page: the show payload carries the
# viewer's own reading status on the copy (and the member
# record a first rating should be filed under), and the
# reading-status endpoints the page calls accept it.
class BookPageRatingTest < ActionDispatch::IntegrationTest
  setup do
    @book = books(:available_book)
    @member = Borrower.create!(name: "Rater", email: "rater@example.com", standing: 100, book_library: book_libraries(:main), user: users(:one))
    sign_in_as(users(:one))
  end

  test "the payload offers a first rating when the viewer has no status yet" do
    get "/books/#{@book.id}.json"
    assert_response :success
    body = JSON.parse(response.body)
    assert_nil body["my_reading_status"]
    assert_equal @member.id, body["my_borrower_record_id"]
  end

  test "a first tap files the book as read with that rating" do
    assert_difference "ReadingStatus.count", 1 do
      post "/borrowers/#{@member.id}/reading_statuses.json", params: {
        reading_status: { book_id: @book.id, status: "read", rating: 5 }
      }
    end
    assert_response :created
    get "/books/#{@book.id}.json"
    body = JSON.parse(response.body)
    assert_equal "read", body.dig("my_reading_status", "status")
    assert_equal 5, body.dig("my_reading_status", "rating")
  end

  test "an existing rating can be changed from the page" do
    status = ReadingStatus.create!(borrower: @member, book: @book, status: :read, rating: 2)
    put "/borrowers/#{@member.id}/reading_statuses/#{status.id}.json", params: {
      reading_status: { rating: 4 }
    }
    assert_response :success
    assert_equal 4, status.reload.rating
  end

  test "someone else's status on the copy is not offered as mine" do
    other = Borrower.create!(name: "Other", email: "other@example.com", standing: 100, book_library: book_libraries(:main))
    ReadingStatus.create!(borrower: other, book: @book, status: :read, rating: 1)
    get "/books/#{@book.id}.json"
    body = JSON.parse(response.body)
    assert_nil body["my_reading_status"]
  end
end
