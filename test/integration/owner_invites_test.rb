require "test_helper"

# Librarian invites: only the app owner sends them, only to
# existing accounts, and accepting one creates the invitee's
# own library. Becoming a librarian has no self-serve door.
class OwnerInvitesTest < ActionDispatch::IntegrationTest
  setup do
    @app_owner = users(:two)
    @app_owner.update!(owner: true)
    @invitee = User.create!(name: "New Librarian", email_address: "newlib@example.com", password: "password")
  end

  test "the app owner can invite an existing account to become a librarian" do
    sign_in_as(@app_owner)
    assert_difference "OwnerInvite.count", 1 do
      post owner_invites_url, params: { email: "newlib@example.com" }, as: :json
    end
    assert_response :created
    invite = OwnerInvite.last
    assert_equal @invitee, invite.user
    assert invite.pending?
  end

  test "a librarian who is not the app owner cannot send one" do
    BookLibrary.create!(name: "Second Library", owner: users(:one))
    sign_in_as(users(:one))
    assert_no_difference "OwnerInvite.count" do
      post owner_invites_url, params: { email: "newlib@example.com" }, as: :json
    end
    assert_response :redirect
  end

  test "inviting an email with no account is refused" do
    sign_in_as(@app_owner)
    assert_no_difference "OwnerInvite.count" do
      post owner_invites_url, params: { email: "ghost@example.com" }, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "a second pending invite to the same account is refused" do
    @invitee.owner_invites.create!
    sign_in_as(@app_owner)
    assert_no_difference "OwnerInvite.count" do
      post owner_invites_url, params: { email: "newlib@example.com" }, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "inviting someone who already runs a library is refused" do
    BookLibrary.create!(name: "Their Library", owner: @invitee)
    sign_in_as(@app_owner)
    assert_no_difference "OwnerInvite.count" do
      post owner_invites_url, params: { email: "newlib@example.com" }, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "accepting creates the invitee's own library" do
    invite = @invitee.owner_invites.create!
    sign_in_as(@invitee)
    assert_difference "BookLibrary.count", 1 do
      post accept_owner_invite_url(invite), as: :json
    end
    assert_response :success
    assert invite.reload.accepted?
    assert_equal "New Librarian's Library", @invitee.reload.owned_library.name
  end

  test "only the invitee can accept their invite" do
    invite = @invitee.owner_invites.create!
    sign_in_as(users(:one))
    post accept_owner_invite_url(invite), as: :json
    assert_response :not_found
    assert invite.reload.pending?
  end

  test "declining leaves the invitee without a library" do
    invite = @invitee.owner_invites.create!
    sign_in_as(@invitee)
    post decline_owner_invite_url(invite), as: :json
    assert_response :success
    assert invite.reload.declined?
    assert_nil @invitee.reload.owned_library
  end

  test "the app owner can revoke a pending invite" do
    invite = @invitee.owner_invites.create!
    sign_in_as(@app_owner)
    post revoke_owner_invite_url(invite), as: :json
    assert_response :success
    assert invite.reload.revoked?
  end

  test "a revoked invite cannot be accepted" do
    invite = @invitee.owner_invites.create!
    invite.update!(status: :revoked)
    sign_in_as(@invitee)
    assert_no_difference "BookLibrary.count" do
      post accept_owner_invite_url(invite), as: :json
    end
    assert_response :unprocessable_entity
  end
end
