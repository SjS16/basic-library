require "test_helper"

# The Social page: personal statistics, friends' additions
# and reading activity inside shared libraries only, their
# reviews, and the want-to-borrow lists on both sides of a
# lend. Nothing here may cross into a library the viewer
# does not belong to.
class SocialTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    jules = User.create!(name: "Jules", email_address: "jules@example.com", password: "password")
    @jules_library = BookLibrary.create!(name: "Jules's Library", owner: jules)

    @maya_book = Book.create!(title: "Maya's Novel", author: "A Writer", in_library: true, available: true, book_library: @mayas)
    @wanted_title = Book.create!(title: "The Wanted Book", author: "A Writer", in_library: true, available: true, book_library: @mayas)

    @sam = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    @sam_main = @sam.activate_membership!(library: @main)
    @sam_maya = @sam.activate_membership!(library: @mayas)

    @priya = User.create!(name: "Priya", email_address: "priya@example.com", password: "password")
    @priya_maya = @priya.activate_membership!(library: @mayas)
  end

  test "recently added shows friends' books, not the viewer's own library's" do
    sign_in_as(@sam)
    get "/social.json"
    assert_response :success
    titles = JSON.parse(response.body)["recently_added"].map { |book| book["title"] }
    assert_includes titles, "Maya's Novel"
  end

  test "friend activity and reviews come from shared libraries" do
    ReadingStatus.create!(borrower: @priya_maya, book: @maya_book, status: :read, rating: 5, notes: "Loved the ending.")
    sign_in_as(@sam)
    get "/social.json"
    body = JSON.parse(response.body)
    activity = body["friend_activity"]
    assert activity.any? { |item| item["member_name"] == "Priya" && item["action"] == "finished" }
    review = body["reviews"].find { |item| item["member_name"] == "Priya" }
    assert_equal 5, review["rating"]
    assert_equal "Loved the ending.", review["notes"]
  end

  test "activity from a library the viewer is not in never appears" do
    jules_record = Borrower.create!(name: "Jules Reader", email: "reader@example.com", standing: 100, book_library: @jules_library)
    jules_book = Book.create!(title: "Jules's Novel", author: "A Writer", in_library: true, available: true, book_library: @jules_library)
    ReadingStatus.create!(borrower: jules_record, book: jules_book, status: :read, rating: 4)
    sign_in_as(@sam)
    get "/social.json"
    body = JSON.parse(response.body)
    assert_not body["friend_activity"].any? { |item| item["member_name"] == "Jules Reader" }
    assert_not body["reviews"].any? { |item| item["member_name"] == "Jules Reader" }
    assert_not body["recently_added"].any? { |book| book["title"] == "Jules's Novel" }
  end

  test "the viewer's own activity is not friend activity" do
    ReadingStatus.create!(borrower: @sam_maya, book: @maya_book, status: :read, rating: 3)
    sign_in_as(@sam)
    get "/social.json"
    body = JSON.parse(response.body)
    assert_not body["friend_activity"].any? { |item| item["member_name"] == "Sam" }
    assert_not body["reviews"].any? { |item| item["member_name"] == "Sam" }
  end

  test "statistics count the viewer's reading and borrowing across their records" do
    other_book = Book.create!(title: "Another Novel", author: "A Writer", in_library: true, available: true, book_library: @main)
    ReadingStatus.create!(borrower: @sam_maya, book: @maya_book, status: :read, rating: 4)
    ReadingStatus.create!(borrower: @sam_main, book: other_book, status: :read, rating: 5)
    ReadingStatus.create!(borrower: @sam_maya, book: @wanted_title, status: :currently_reading)
    returned = @sam_maya.loans.create!(book: @maya_book, checked_out_at: 10.days.ago, due_date: 3.days.ago)
    returned.return_book!
    @sam_main.loans.create!(book: other_book, checked_out_at: 1.day.ago, due_date: 13.days.from_now)

    sign_in_as(@sam)
    get "/social.json"
    stats = JSON.parse(response.body)["stats"]
    assert_equal 2, stats["read_count"]
    assert_equal 1, stats["currently_reading_count"]
    assert_equal 2, stats["borrowed_count"]
    assert_equal 1, stats["currently_borrowed_count"]
    assert_equal 0, stats["on_time_percentage"]
    assert_equal 4.5, stats["average_rating_given"]
  end

  test "your wants gather the copies sitting on friends' shelves" do
    wish = Book.create!(title: "The Wanted Book", author: "A Writer", in_library: false, available: false, book_library: @main)
    ReadingStatus.create!(borrower: @sam_main, book: wish, status: :want_to_read)
    sign_in_as(@sam)
    get "/social.json"
    wants = JSON.parse(response.body)["your_wants"]
    want = wants.find { |item| item["title"] == "The Wanted Book" }
    assert want
    assert_equal "Maya's Library", want["library_name"]
    assert_equal @wanted_title.id, want["copy_book_id"]
  end

  test "a librarian sees which of her books her members want" do
    # Priya wants a book her own library holds, so her want
    # sits on the copy itself. (A second record with the
    # same title and author in the same library is exactly
    # what the duplicate guard exists to refuse.)
    ReadingStatus.create!(borrower: @priya_maya, book: @wanted_title, status: :want_to_read)
    @sam_maya.loans.create!(book: @maya_book, checked_out_at: 1.day.ago, due_date: 13.days.from_now)
    sign_in_as(users(:one))
    get "/social.json"
    body = JSON.parse(response.body)
    want = body["friends_wants"].find { |item| item["title"] == "The Wanted Book" }
    assert want
    assert_equal "Priya", want["member_name"]
    assert_equal 1, body["stats"]["lent_count"]
  end

  test "network counts cover the viewer's libraries and no others" do
    Book.create!(title: "Jules's Novel", author: "A Writer", in_library: true, available: true, book_library: @jules_library)
    sign_in_as(@sam)
    get "/social.json"
    network = JSON.parse(response.body)["network"]
    # Main's three fixture books plus Maya's two; Jules's
    # library is not Sam's, so its book stays out.
    assert_equal 5, network["total_books"]
    # 1984 is out; the other four are on their shelves.
    assert_equal 4, network["available_books"]
    # The three fixture loans, all in Main.
    assert_equal 3, network["shared_loans"]
  end
end
