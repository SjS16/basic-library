require "test_helper"

class RecommendationsTest < ActionDispatch::IntegrationTest
  setup do
    @recommender_user = users(:one)
    @recommender_user.update!(borrower: borrowers(:good_borrower))
    @recipient_user = User.create!(name: "John Doe", email_address: "john-recipient@example.com", password: "password")
    @recipient_user.update!(borrower: borrowers(:excellent_borrower))
    @recipient = borrowers(:excellent_borrower)
  end

  test "recommending a book nobody owns creates a pending recommendation, a wishlist record, and a notification" do
    sign_in_as(@recommender_user)
    assert_difference "Recommendation.count", 1 do
      assert_difference -> { Notification.where(user: @recipient_user, kind: "book_recommended").count }, 1 do
        post recommendations_path(format: :json),
             params: { recommendation: { recipient_id: @recipient.id, note: "You would love this." },
                       book: { title: "A Faraway Book", author: "Distant Author", isbn: "9780000000001" } }, as: :json
      end
    end
    assert_response :created

    recommendation = Recommendation.last
    assert recommendation.pending?
    assert_equal borrowers(:good_borrower), recommendation.recommender
    assert_equal "You would love this.", recommendation.note
    assert_not recommendation.book.in_library?
  end

  test "recommending a book already in the library points at the real copy" do
    book = Book.create!(title: "On The Shelves", author: "Some Author", in_library: true, available: true)

    sign_in_as(@recommender_user)
    assert_no_difference "Book.count" do
      post recommendations_path(format: :json),
           params: { recommendation: { recipient_id: @recipient.id }, book: { id: book.id } }, as: :json
    end
    assert_response :created
    assert_equal book, Recommendation.last.book
  end

  test "a book cannot be recommended to its library's owner, who also leaves the book-page recipient list" do
    owner_borrower = Borrower.create!(name: "Owner Steph", email: "owner-steph@example.com", book_library: book_libraries(:main))
    users(:two).update!(borrower: owner_borrower)
    sign_in_as(@recommender_user)

    assert_no_difference "Recommendation.count" do
      post recommendations_path(format: :json),
           params: { recommendation: { recipient_id: owner_borrower.id }, book: { id: books(:available_book).id } }, as: :json
    end
    assert_response :unprocessable_entity
    assert_includes response.body, "owns this book"

    get recipients_recommendations_path(format: :json), params: { book_id: books(:available_book).id }
    assert_response :success
    names = JSON.parse(response.body)["recipients"].map { |r| r["name"] }
    assert_not_includes names, "Owner Steph"

    get recipients_recommendations_path(format: :json)
    assert_response :success
    names = JSON.parse(response.body)["recipients"].map { |r| r["name"] }
    assert_includes names, "Owner Steph"
  end

  test "the same pending recommendation cannot be sent twice" do
    sign_in_as(@recommender_user)
    payload = { recommendation: { recipient_id: @recipient.id },
                book: { title: "Twice Is Too Much", author: "Some Author" } }
    post recommendations_path(format: :json), params: payload, as: :json
    assert_response :created

    assert_no_difference "Recommendation.count" do
      post recommendations_path(format: :json), params: payload, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "accepting a recommendation puts the book on the recipient's to-be-read list" do
    recommendation = Recommendation.create!(
      recommender: borrowers(:good_borrower), recipient: @recipient,
      book: Book.create!(title: "Accept Me", author: "Some Author", in_library: false, available: false)
    )

    sign_in_as(@recipient_user)
    assert_difference -> { @recipient.reading_statuses.where(status: :want_to_read).count }, 1 do
      post accept_recommendation_path(recommendation, format: :json), as: :json
    end
    assert_response :success
    assert recommendation.reload.accepted?
  end

  test "accepting is refused politely when the to-be-read list is full" do
    existing = @recipient.reading_statuses.where(status: :want_to_read).count
    (ReadingStatus::TBR_LIMIT - existing).times do |i|
      book = Book.create!(title: "Filler #{i}", author: "Some Author", in_library: false, available: false)
      ReadingStatus.create!(borrower: @recipient, book: book, status: :want_to_read)
    end
    recommendation = Recommendation.create!(
      recommender: borrowers(:good_borrower), recipient: @recipient,
      book: Book.create!(title: "One Too Many", author: "Some Author", in_library: false, available: false)
    )

    sign_in_as(@recipient_user)
    assert_no_difference "ReadingStatus.count" do
      post accept_recommendation_path(recommendation, format: :json), as: :json
    end
    assert_response :unprocessable_entity
    assert_includes response.body, "full"
    assert recommendation.reload.pending?
  end

  test "declining a recommendation adds nothing, and only the recipient can decide" do
    recommendation = Recommendation.create!(
      recommender: borrowers(:good_borrower), recipient: @recipient,
      book: Book.create!(title: "Decline Me", author: "Some Author", in_library: false, available: false)
    )

    sign_in_as(@recommender_user)
    post decline_recommendation_path(recommendation, format: :json), as: :json
    assert_response :forbidden
    assert recommendation.reload.pending?

    sign_in_as(@recipient_user)
    assert_no_difference "ReadingStatus.count" do
      post decline_recommendation_path(recommendation, format: :json), as: :json
    end
    assert_response :success
    assert recommendation.reload.declined?
  end

  test "accepting notifies the recommender, and the sent list shows the outcome" do
    recommendation = Recommendation.create!(
      recommender: borrowers(:good_borrower), recipient: @recipient,
      book: Book.create!(title: "Good News Travels", author: "Some Author", in_library: false, available: false)
    )

    sign_in_as(@recipient_user)
    assert_difference -> { Notification.where(user: @recommender_user, kind: "recommendation_accepted").count }, 1 do
      post accept_recommendation_path(recommendation, format: :json), as: :json
    end
    assert_response :success

    sign_in_as(@recommender_user)
    get recommendations_path(format: :json), as: :json
    assert_response :success
    sent = JSON.parse(response.body)["sent"]
    mine = sent.find { |row| row["id"] == recommendation.id }
    assert_equal "accepted", mine["status"]
    assert_equal @recipient.name, mine["recipient"]["name"]
  end

  test "the recipients list only offers fellow members of the same library" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    Borrower.create!(name: "Foreign Member", email: "foreign@example.com", book_library: other)

    sign_in_as(@recommender_user)
    get recipients_recommendations_path(format: :json), as: :json
    assert_response :success
    names = JSON.parse(response.body)["recipients"].map { |r| r["name"] }
    assert_includes names, "John Doe"
    assert_not_includes names, "Foreign Member"
  end

  test "recommending to a member of another library is refused" do
    other = BookLibrary.create!(name: "Someone Else's Library")
    foreigner = Borrower.create!(name: "Foreign Member", email: "foreign@example.com", book_library: other)

    sign_in_as(@recommender_user)
    assert_no_difference "Recommendation.count" do
      post recommendations_path(format: :json),
           params: { recommendation: { recipient_id: foreigner.id },
                     book: { title: "Dune", author: "Frank Herbert" } }, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "passing on a recommendation does not notify the recommender" do
    recommendation = Recommendation.create!(
      recommender: borrowers(:good_borrower), recipient: @recipient,
      book: Book.create!(title: "Quiet No", author: "Some Author", in_library: false, available: false)
    )

    sign_in_as(@recipient_user)
    assert_no_difference -> { Notification.where(user: @recommender_user).count } do
      post decline_recommendation_path(recommendation, format: :json), as: :json
    end
    assert_response :success
  end
end
