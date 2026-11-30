require "test_helper"

# The book page's two social sections. "Your friends who own
# this book" lists the other copies of a work across the
# libraries the viewer can reach, with each copy's live
# availability. The lending timeline tells this copy's story
# (requested, accepted, picked up, due, returned) to the two
# parties of each lend and to nobody else.
class BookPageSocialTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    jules = User.create!(name: "Jules", email_address: "jules@example.com", password: "password")
    @jules_library = BookLibrary.create!(name: "Jules's Library", owner: jules)

    @main_copy = Book.create!(title: "The Shared Book", author: "A Writer", isbn: "9780000000001", in_library: true, available: true, book_library: @main)
    @maya_copy = Book.create!(title: "The Shared Book", author: "A Writer", isbn: "9780000000001", in_library: true, available: true, book_library: @mayas)
    @jules_copy = Book.create!(title: "The Shared Book", author: "A Writer", in_library: true, available: true, book_library: @jules_library)

    @sam = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    @sam_main = @sam.activate_membership!(library: @main)
    @sam_maya = @sam.activate_membership!(library: @mayas)
    @sam_jules = @sam.activate_membership!(library: @jules_library)
  end

  test "a member sees friends who own the book, with each copy's availability" do
    @sam_maya.loans.create!(book: @maya_copy, checked_out_at: 2.days.ago, due_date: 12.days.from_now)
    sign_in_as(@sam)
    get book_url(@main_copy), as: :json
    assert_response :success
    copies = JSON.parse(response.body)["owner_copies"]
    by_library = copies.index_by { |copy| copy["library_name"] }
    assert_equal "borrowed", by_library["Maya's Library"]["status"]
    assert_equal "available", by_library["Jules's Library"]["status"]
    assert by_library[@main.name]["current_copy"]
  end

  test "a librarian does not see their own copy among the friends" do
    users(:two).activate_membership!(library: @mayas)
    sign_in_as(users(:two))
    get book_url(@main_copy), as: :json
    assert_response :success
    copies = JSON.parse(response.body)["owner_copies"]
    assert_not copies.any? { |copy| copy["book_id"] == @main_copy.id }
    assert copies.any? { |copy| copy["book_id"] == @maya_copy.id }
  end

  test "the timeline tells the lend's story to its librarian, and pickup completes it" do
    request = @sam_maya.borrow_requests.create!(book: @maya_copy)
    loan = @sam_maya.loans.create!(book: @maya_copy, borrow_request: request, checked_out_at: 1.day.ago, due_date: 13.days.from_now)
    request.update!(status: :approved)

    sign_in_as(users(:one))
    get book_url(@maya_copy), as: :json
    labels = JSON.parse(response.body)["lending_timeline"].map { |event| event["label"] }
    assert_includes labels, "Sam requested your book."
    assert_includes labels, "You accepted."
    assert_includes labels, "Expected return"
    assert_not labels.any? { |label| label.include?("picked it up") }

    post "/loans/#{loan.id}/pickup.json"
    assert_response :success
    assert loan.reload.picked_up_at.present?

    get book_url(@maya_copy), as: :json
    labels = JSON.parse(response.body)["lending_timeline"].map { |event| event["label"] }
    assert_includes labels, "Sam picked it up."
  end

  test "a direct loan marked picked up later shows the pickup in the timeline" do
    loan = @sam_maya.loans.create!(book: @maya_copy, checked_out_at: 5.days.ago, due_date: 9.days.from_now)
    sign_in_as(users(:one))
    post "/loans/#{loan.id}/pickup.json"
    assert_response :success
    get book_url(@maya_copy), as: :json
    labels = JSON.parse(response.body)["lending_timeline"].map { |event| event["label"] }
    assert_includes labels, "Sam checked this book out."
    assert_includes labels, "Sam picked it up."
  end

  test "a borrower sees their own timeline, and nobody else's" do
    priya = User.create!(name: "Priya", email_address: "priya@example.com", password: "password")
    priya_record = priya.activate_membership!(library: @mayas)
    priya_loan = priya_record.loans.create!(book: @maya_copy, checked_out_at: 20.days.ago, due_date: 6.days.ago)
    priya_loan.return_book!
    @sam_maya.loans.create!(book: @maya_copy, checked_out_at: 1.day.ago, due_date: 13.days.from_now)

    sign_in_as(@sam)
    get book_url(@maya_copy), as: :json
    labels = JSON.parse(response.body)["lending_timeline"].map { |event| event["label"] }
    assert labels.any? { |label| label.include?("You checked this book out.") }
    assert_not labels.any? { |label| label.include?("Priya") }
  end

  test "a fellow member with no part in a lend sees no timeline for it" do
    @sam_maya.loans.create!(book: @maya_copy, checked_out_at: 1.day.ago, due_date: 13.days.from_now)
    priya = User.create!(name: "Priya", email_address: "priya3@example.com", password: "password")
    priya.activate_membership!(library: @mayas)
    sign_in_as(priya)
    get book_url(@maya_copy), as: :json
    assert_response :success
    assert_equal [], JSON.parse(response.body)["lending_timeline"]
  end

  test "the borrower can mark their own loan picked up" do
    loan = @sam_maya.loans.create!(book: @maya_copy, checked_out_at: 1.day.ago, due_date: 13.days.from_now)
    sign_in_as(@sam)
    post "/loans/#{loan.id}/pickup.json"
    assert_response :success
    assert loan.reload.picked_up_at.present?
  end

  test "an uninvolved member cannot mark someone else's loan picked up" do
    loan = @sam_maya.loans.create!(book: @maya_copy, checked_out_at: 1.day.ago, due_date: 13.days.from_now)
    priya = User.create!(name: "Priya", email_address: "priya2@example.com", password: "password")
    priya.activate_membership!(library: @mayas)
    sign_in_as(priya)
    post "/loans/#{loan.id}/pickup.json"
    assert_response :forbidden
    assert loan.reload.picked_up_at.nil?
  end
end
