require "test_helper"

# Promote and revoke, the app owner's two levers over
# librarians. Promoting a member creates their library on
# the spot. Revoking a librarian suspends their library: it
# vanishes from its members' shelves and its librarian can
# no longer manage it, but nothing is deleted, and the app
# owner can bring it back.
class PromoteAndSuspendTest < ActionDispatch::IntegrationTest
  setup do
    @app_owner = users(:two)
    @app_owner.update!(owner: true)
    @main = book_libraries(:main)
  end

  test "the app owner promotes a member with an account, creating their library" do
    account = User.create!(name: "Rising Star", email_address: "rising@example.com", password: "password")
    record = Borrower.create!(name: "Rising Star", email: "rising@example.com", standing: 100, book_library: @main, user: account)
    sign_in_as(@app_owner)
    assert_difference "BookLibrary.count", 1 do
      post promote_borrower_url(record), as: :json
    end
    assert_response :created
    assert_equal "Rising Star's Library", account.reload.owned_library.name
    assert account.member_of?(@main), "promoting keeps the member's place in this library"
  end

  test "promoting a member with no account is refused" do
    record = borrowers(:excellent_borrower)
    assert_nil record.user
    sign_in_as(@app_owner)
    assert_no_difference "BookLibrary.count" do
      post promote_borrower_url(record), as: :json
    end
    assert_response :unprocessable_entity
  end

  test "promoting someone who already runs a library is refused" do
    account = User.create!(name: "Already There", email_address: "already@example.com", password: "password")
    BookLibrary.create!(name: "Their Library", owner: account)
    record = Borrower.create!(name: "Already There", email: "already@example.com", standing: 100, book_library: @main, user: account)
    sign_in_as(@app_owner)
    assert_no_difference "BookLibrary.count" do
      post promote_borrower_url(record), as: :json
    end
    assert_response :unprocessable_entity
  end

  test "a librarian who is not the app owner cannot promote" do
    BookLibrary.create!(name: "Second Library", owner: users(:one))
    record = borrowers(:excellent_borrower)
    sign_in_as(users(:one))
    assert_no_difference "BookLibrary.count" do
      post promote_borrower_url(record), as: :json
    end
    assert_response :redirect
  end

  test "suspending a library hides it from its librarian and its members, and deletes nothing" do
    mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    book = Book.create!(title: "Shelved There", author: "Some Author", in_library: true, book_library: mayas)
    member = User.create!(name: "Member", email_address: "member@example.com", password: "password")
    member.activate_membership!(library: mayas)
    assert_includes User.find(users(:one).id).accessible_libraries, mayas
    assert_includes User.find(member.id).accessible_libraries, mayas

    sign_in_as(@app_owner)
    post suspend_librarian_url(mayas), as: :json
    assert_response :success

    assert mayas.reload.suspended?
    assert_not_includes User.find(users(:one).id).accessible_libraries, mayas
    assert_not_includes User.find(member.id).accessible_libraries, mayas
    assert_not User.find(users(:one).id).owns?(mayas)
    assert Book.exists?(book.id), "suspension deletes nothing"
    assert_equal 1, mayas.borrowers.count, "the member records survive too"
  end

  test "unsuspending brings the library back exactly as it was" do
    mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one), suspended_at: Time.current)
    sign_in_as(@app_owner)
    post unsuspend_librarian_url(mayas), as: :json
    assert_response :success
    assert_not mayas.reload.suspended?
    assert_includes User.find(users(:one).id).accessible_libraries, mayas
  end

  test "the app owner cannot suspend her own library" do
    hers = BookLibrary.create!(name: "Hers", owner: @app_owner)
    sign_in_as(@app_owner)
    post suspend_librarian_url(hers), as: :json
    assert_response :unprocessable_entity
    assert_not hers.reload.suspended?
  end

  test "a librarian who is not the app owner cannot suspend" do
    BookLibrary.create!(name: "Second Library", owner: users(:one))
    sign_in_as(users(:one))
    post suspend_librarian_url(@main), as: :json
    assert_response :redirect
    assert_not @main.reload.suspended?
  end
end
