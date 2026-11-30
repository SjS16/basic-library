require "application_system_test_case"

class BooksTest < ApplicationSystemTestCase
  setup do
    @book = books(:available_book)
    # The catalogue only shows books from libraries the
    # account belongs to, and the fixture account holds no
    # member record anywhere. Link one, or the shelves are
    # legitimately empty for this user.
    borrowers(:excellent_borrower).update!(user: users(:one))
    sign_in_via_form(users(:one))
  end

  test "visiting the books index" do
    visit books_path
    # Wait for React to mount
    assert_selector "#react-root", wait: 10
    # The actual content is rendered by React based on JSON data
    assert_text @book.title
  end

  test "viewing a book" do
    visit books_path
    assert_selector "#react-root", wait: 10
    # Check that book data is displayed
    within "#react-root" do
      assert_text @book.title
      assert_text @book.author
    end
  end

  private

  # System tests drive a real browser, so the cookie-based
  # sign_in_as helper (integration tests only) cannot help here.
  # Go through the sign-in form like a person would. Landing on a
  # page with the React shell proves the sign-in worked, since the
  # sign-in page itself deliberately has no #react-root.
  def sign_in_via_form(user)
    # Two attempts from a fresh visit each time. Run alone,
    # each test signs in cleanly; run together, the form
    # fill intermittently lands half-done (the failure
    # screenshot showed the email filled, the password box
    # empty, and the browser still on the sign-in page when
    # the wait ran out). A fresh second attempt cannot carry
    # a half-filled form over, and if sign-in is genuinely
    # broken the final assert still fails the test.
    2.times do
      visit new_session_path
      fill_in "Email address", with: user.email_address
      fill_in "Password", with: "password"
      click_on "Sign in"
      return if page.has_selector?("#react-root", wait: 10)
    end
    assert_selector "#react-root"
  end
end
