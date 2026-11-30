require "test_helper"

# The optional condition field: one word from a short list
# plus one short note, describing the physical copy.
class BookConditionTest < ActionDispatch::IntegrationTest
  test "a book saves with a condition and note, and rejects an unknown condition" do
    book = Book.new(title: "Worn Copy", author: "Someone", in_library: true, available: true,
                    book_library: book_libraries(:main), condition: "Well loved", condition_note: "loose spine")
    assert book.valid?
    book.condition = "Minty"
    assert_not book.valid?
  end

  test "the book page payload carries the condition" do
    book = Book.create!(title: "Fragile One", author: "Someone", in_library: true, available: true,
                        book_library: book_libraries(:main), condition: "Fragile")
    sign_in_as(users(:two))
    get book_url(book), as: :json
    assert_response :success
    assert_equal "Fragile", JSON.parse(response.body)["condition"]
  end
end
