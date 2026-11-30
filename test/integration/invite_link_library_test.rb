require "test_helper"

# Invite links are per library: joining through a library's
# link makes you a member of that library, not of whichever
# library happens to be the default.
class InviteLinkLibraryTest < ActionDispatch::IntegrationTest
  setup do
    @main = book_libraries(:main)
    @mayas = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    @maya_link = InviteLink.for_library(@mayas)
  end

  test "signing up through a library's link joins that library" do
    assert_difference "Borrower.count", 1 do
      post registration_path, params: {
        user: { name: "New Person", email_address: "new@example.com", password: "password", password_confirmation: "password" },
        invite_token: @maya_link.token
      }
    end
    user = User.find_by(email_address: "new@example.com")
    assert user
    record = user.borrower_for(@mayas)
    assert record
    assert_equal record, user.borrower
    assert_nil user.borrower_for(@main)
  end

  test "signing up with a stale token joins nothing" do
    assert_no_difference "Borrower.count" do
      post registration_path, params: {
        user: { name: "New Person", email_address: "new@example.com", password: "password", password_confirmation: "password" },
        invite_token: "not-a-real-token"
      }
    end
  end

  test "a signed-in account accepting a link joins that library" do
    user = User.create!(name: "Joiner", email_address: "joiner@example.com", password: "password")
    sign_in_as(user)
    post "/invite_link/accept.json", params: { token: @maya_link.token }
    assert_response :success
    assert user.reload.borrower_for(@mayas)
  end

  test "accepting a stale token is refused" do
    user = User.create!(name: "Joiner", email_address: "joiner@example.com", password: "password")
    sign_in_as(user)
    post "/invite_link/accept.json", params: { token: "not-a-real-token" }
    assert_response :unprocessable_entity
    assert_nil user.reload.borrower
  end

  test "each library's owner sees their own library's token" do
    sign_in_as(users(:two))
    get "/invite_link.json"
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal InviteLink.for_library(@main).token, body["token"]
    assert_equal @main.name, body["library_name"]
  end

  test "regenerating one library's link leaves the other's working" do
    main_link = InviteLink.for_library(@main)
    old_main_token = main_link.token
    sign_in_as(users(:two))
    post "/invite_link/regenerate.json"
    assert_response :success
    assert_not_equal old_main_token, main_link.reload.token
    assert_nil InviteLink.library_for_token(old_main_token)
    assert_equal @mayas, InviteLink.library_for_token(@maya_link.token)
  end
end
