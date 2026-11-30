class ShelvesController < ApplicationController
  # GET /shelves — the app shell; React Router renders the page.
  # GET /shelves.json — My Shelves: every available book across
  # the libraries the signed-in account can reach (ones it owns
  # or belongs to), each tagged with the library it lives in.
  # Discovery only: borrowing still happens on the book's own
  # page, inside its own library, so nothing here lends.
  def index
    respond_to do |format|
      format.html { render "home/index" }
      format.json do
        books = Book.where(book_library_id: accessible_libraries.select(:id))
                    .in_library.where(available: true)
                    .includes(:book_library).order(:title)
        render json: {
          books: books.map { |book|
            book.as_json.merge(
              "library_id" => book.book_library_id,
              "library_name" => book.book_library.name
            )
          },
          libraries: accessible_libraries.order(:name).map { |library|
            { id: library.id, name: library.name }
          }
        }
      end
    end
  end
end
