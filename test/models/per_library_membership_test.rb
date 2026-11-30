require "test_helper"

# Phase 3, slice 1: membership is per library. One account can
# hold a member record in each library it belongs to, with its
# own standing and loans in each; the account's primary record
# (users.borrower_id) stays the first one it ever held.
class PerLibraryMembershipTest < ActiveSupport::TestCase
  setup do
    @main = book_libraries(:main)
    @other = BookLibrary.create!(name: "Maya's Library", owner: users(:one))
    @user = User.create!(name: "Sam Member", email_address: "sam@example.com", password: "password")
  end

  test "the same email can hold a member record in two libraries" do
    first = Borrower.create!(name: "Sam", email: "sam@example.com", book_library: @main)
    second = Borrower.new(name: "Sam", email: "sam@example.com", book_library: @other)
    assert second.valid?
    second.save!
    assert_not_equal first, second
  end

  test "the same email twice in one library is not allowed" do
    Borrower.create!(name: "Sam", email: "sam@example.com", book_library: @main)
    dupe = Borrower.new(name: "Sam Again", email: "sam@example.com", book_library: @main)
    assert_not dupe.valid?
    assert dupe.errors[:email].present?
  end

  test "activate_membership! joins the named library and leaves other memberships alone" do
    main_record = @user.activate_membership!(library: @main)
    other_record = @user.activate_membership!(library: @other)

    assert_not_equal main_record, other_record
    assert_equal @main, main_record.book_library
    assert_equal @other, other_record.book_library
    assert_equal main_record, @user.borrower_for(@main)
    assert_equal other_record, @user.borrower_for(@other)
    assert_equal main_record, @user.reload.borrower
  end

  test "accessible_libraries spans every library the account belongs to" do
    @user.activate_membership!(library: @main)
    @user.activate_membership!(library: @other)

    assert_equal [ @main.id, @other.id ].sort, @user.accessible_libraries.map(&:id).sort
    assert @user.member_of?(@main)
    assert @user.member_of?(@other)
  end

  test "activate_membership! in a library already joined is a no-op" do
    @user.activate_membership!(library: @other)
    assert_no_difference "Borrower.count" do
      @user.activate_membership!(library: @other)
    end
  end

  test "joining a library claims the record the owner pre-added there" do
    pre_added = Borrower.create!(name: "Sam Member", email: "sam@example.com", book_library: @other)
    record = @user.activate_membership!(library: @other)
    assert_equal pre_added, record
    assert_equal @user, record.reload.user
  end
end
