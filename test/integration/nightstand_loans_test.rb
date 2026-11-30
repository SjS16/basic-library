require "test_helper"

# My Nightstand spans every library the account belongs to.
# It used to read only the primary member record, so a book
# approved in another library was checked out in truth and
# invisible at home. The record pages have the matching fix:
# a member can open the page of any record their account
# holds, not just the primary one.
class NightstandLoansTest < ActionDispatch::IntegrationTest
  setup do
    @member = User.create!(name: "Sam", email_address: "sam@example.com", password: "password")
    @main = book_libraries(:main)
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    @home_record = @member.activate_membership!(library: @main)
    @maya_record = @member.activate_membership!(library: @mayas)
  end

  test "the me payload lists every member record with its library" do
    sign_in_as(@member)
    get me_url, as: :json
    assert_response :success
    records = JSON.parse(response.body)["member_records"]
    assert_equal [ @home_record.id, @maya_record.id ].sort, records.map { |r| r["id"] }.sort
    assert_includes records.map { |r| r["library_name"] }, "Maya's Library"
  end

  test "a member can open the page of their record in another library" do
    sign_in_as(@member)
    get borrower_url(@maya_record), as: :json
    assert_response :success
  end

  test "a stranger still cannot open someone else's record page" do
    stranger = User.create!(name: "Stranger", email_address: "stranger@example.com", password: "password")
    sign_in_as(stranger)
    get borrower_url(@maya_record), as: :json
    assert_response :redirect
  end

  test "a loan in another library shows in that record's current loans" do
    book = Book.create!(title: "Maya's Copy", author: "Some Author", in_library: true, available: true, book_library: @mayas)
    @maya_record.loans.create!(book: book, checked_out_at: Time.current, due_date: 2.weeks.from_now)
    sign_in_as(@member)
    get borrower_url(@maya_record), as: :json
    assert_response :success
    titles = JSON.parse(response.body)["current_loans"].map { |loan| loan.dig("book", "title") }
    assert_includes titles, "Maya's Copy"
  end
end
