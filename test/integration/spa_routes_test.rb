require "test_helper"

class SpaRoutesTest < ActionDispatch::IntegrationTest
  test "the client-side pages serve the app shell on a hard load" do
    sign_in_as(users(:one))

    get "/my-books"
    assert_response :success

    get "/requests"
    assert_response :success

    get "/shelves"
    assert_response :success

    get "/manage"
    assert_response :success
  end
end
