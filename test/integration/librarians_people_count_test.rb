require "test_helper"

# The Librarians header counts people and memberships as
# the different things they are: one person in two
# libraries is one person and two memberships, never a
# duplicate.
class LibrariansPeopleCountTest < ActionDispatch::IntegrationTest
  test "the librarians feed counts people separately from memberships" do
    app_owner = users(:two)
    app_owner.update!(owner: true)
    sign_in_as(app_owner)

    get "/librarians.json"
    assert_response :success
    body = JSON.parse(response.body)
    # Three fixture members in the main library, none of
    # them claimed by an account yet: three people, three
    # memberships.
    assert_equal 3, body["people_count"]
    assert_equal 3, body["libraries"].sum { |l| l["members_count"] }

    # The same account holding records in two libraries
    # adds a membership, not a person.
    second = BookLibrary.create!(name: "Second Library", owner: users(:one))
    Borrower.create!(name: "Two", email: "two@example.com", standing: 100, book_library: second, user: app_owner)
    borrowers(:excellent_borrower).update!(user: app_owner)

    get "/librarians.json"
    body = JSON.parse(response.body)
    assert_equal 3, body["people_count"]
    assert_equal 4, body["libraries"].sum { |l| l["members_count"] }
  end
end
