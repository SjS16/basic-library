require "test_helper"

# Recommendations in a multi-library world. They used to be
# resolved through the account's primary record: the
# recipient pool came from the recommender's home library,
# and a recommendation addressed to a record in another
# library could never be accepted, because the decision
# gate compared primary records. Now a recommendation lives
# in its book's library, and every lookup spans the
# account's records.
class RecommendationsRepairTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    @maya_book = Book.create!(title: "Maya's Novel", author: "A Writer", in_library: true, available: true, book_library: @mayas)

    @sam = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    @sam_main = @sam.activate_membership!(library: @main)
    @sam_maya = @sam.activate_membership!(library: @mayas)

    @priya = User.create!(name: "Priya", email_address: "priya@example.com", password: "password")
    @priya_maya = @priya.activate_membership!(library: @mayas)
    @priya_main = @priya.activate_membership!(library: @main)

    @solo = User.create!(name: "Solo", email_address: "solo@example.com", password: "password")
    @solo.activate_membership!(library: @main)
  end

  test "the book-page recipient pool is the book's library, not the recommender's home library" do
    sign_in_as(@sam)
    get "/recommendations/recipients.json", params: { book_id: @maya_book.id }
    assert_response :success
    names = JSON.parse(response.body)["recipients"].map { |recipient| recipient["name"] }
    assert_includes names, "Priya"
    assert_not_includes names, "Solo"
    assert_not_includes names, "Sam"
  end

  test "recommending a book pairs the record in the book's library" do
    sign_in_as(@sam)
    post "/recommendations.json", params: { recommendation: { recipient_id: @priya_maya.id, note: "You will love it" }, book: { id: @maya_book.id } }
    assert_response :created
    recommendation = Recommendation.last
    assert_equal @sam_maya, recommendation.recommender
    assert_equal @priya_maya, recommendation.recipient
  end

  test "a recipient in a different library is refused" do
    sign_in_as(@sam)
    post "/recommendations.json", params: { recommendation: { recipient_id: @priya_main.id }, book: { id: @maya_book.id } }
    assert_response :unprocessable_entity
  end

  test "a recommendation addressed to a non-primary record can be decided by its account" do
    recommendation = Recommendation.create!(recommender: @priya_maya, recipient: @sam_maya, book: @maya_book, note: "Read it")
    sign_in_as(@sam)
    post "/recommendations/#{recommendation.id}/accept.json"
    assert_response :success
    assert recommendation.reload.accepted?
    assert @sam_maya.reading_statuses.exists?(book_id: @maya_book.id)
  end

  test "a stranger cannot decide someone else's recommendation" do
    recommendation = Recommendation.create!(recommender: @priya_maya, recipient: @sam_maya, book: @maya_book)
    sign_in_as(@priya)
    post "/recommendations/#{recommendation.id}/decline.json"
    assert_response :forbidden
    assert recommendation.reload.pending?
  end

  test "the inbox spans the account's records" do
    Recommendation.create!(recommender: @priya_maya, recipient: @sam_maya, book: @maya_book)
    sign_in_as(@sam)
    get "/recommendations.json"
    assert_response :success
    received = JSON.parse(response.body)["recommendations"]
    assert received.any? { |entry| entry["book"]["title"] == "Maya's Novel" }
  end

  test "the book page payload carries the viewer's live recommendations of the work" do
    Recommendation.create!(recommender: @sam_maya, recipient: @priya_maya, book: @maya_book)
    sign_in_as(@sam)
    get book_url(@maya_book), as: :json
    assert_response :success
    hints = JSON.parse(response.body)["my_recommendations"]
    assert hints.any? { |hint| hint["recipient_name"] == "Priya" && hint["status"] == "pending" }
  end
end
