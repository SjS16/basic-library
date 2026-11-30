require "test_helper"

# A library is born with two members: its librarian, so
# they can keep lists and ratings on their own shelves,
# and the app owner, so the new library joins the network
# from day one. Both birthplaces (the promote action and
# owner-invite acceptance) seed the same way, and the
# founding records are ordinary ones: they never move
# anyone's primary record.
class LibraryFoundingMembersTest < ActionDispatch::IntegrationTest
  setup do
    @app_owner = users(:two)
    @app_owner.update!(owner: true)
    @main = book_libraries(:main)
  end

  test "promoting a member seeds their library with them and the app owner" do
    account = User.create!(name: "Rising Star", email_address: "rising@example.com", password: "password")
    record = Borrower.create!(name: "Rising Star", email: "rising@example.com", standing: 100, book_library: @main, user: account)
    sign_in_as(@app_owner)
    post promote_borrower_url(record), as: :json
    assert_response :created

    library = account.reload.owned_library
    assert account.member_of?(library), "the librarian is a member of their own library"
    assert @app_owner.member_of?(library), "the app owner joins the new library at birth"
    assert_equal 2, library.borrowers.count
  end

  test "accepting an owner invite seeds the new library the same way" do
    invitee = User.create!(name: "New Librarian", email_address: "newlib@example.com", password: "password")
    invite = invitee.owner_invites.create!
    sign_in_as(invitee)
    post accept_owner_invite_url(invite), as: :json
    assert_response :success

    library = invitee.reload.owned_library
    assert invitee.member_of?(library)
    assert @app_owner.member_of?(library)
    assert_equal 2, library.borrowers.count
  end

  test "seeding claims an unclaimed record with the account's email instead of duplicating it" do
    account = User.create!(name: "Rising Star", email_address: "rising@example.com", password: "password")
    library = BookLibrary.create!(name: "Rising Star's Library", owner: account)
    unclaimed = Borrower.create!(name: "Steph", email: @app_owner.email_address, standing: 90, book_library: library)
    library.seed_founding_members
    assert_equal @app_owner, unclaimed.reload.user
    assert_equal 2, library.borrowers.count
    assert account.member_of?(library)
  end

  test "founding records never move the app owner's primary record" do
    @app_owner.update!(borrower: borrowers(:excellent_borrower))
    account = User.create!(name: "Rising Star", email_address: "rising@example.com", password: "password")
    record = Borrower.create!(name: "Rising Star", email: "rising@example.com", standing: 100, book_library: @main, user: account)
    sign_in_as(@app_owner)
    post promote_borrower_url(record), as: :json
    assert_response :created
    assert_equal borrowers(:excellent_borrower), @app_owner.reload.borrower
  end
end
