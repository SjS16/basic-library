class LibrariansController < ApplicationController
  before_action :require_owner

  # GET /librarians — the app shell; React renders the page.
  # GET /librarians.json — every library in the app with its
  # librarian and its size: how many books it holds and how
  # many members it has. Only the app owner (the account flag,
  # not any one library's owner) may look across libraries.
  def index
    respond_to do |format|
      format.html { render template: "home/index" }
      format.json do
        libraries = BookLibrary.includes(:owner).order(:name)
        render json: { libraries: libraries.map { |library| library_json(library) } }
      end
    end
  end

  # PUT /librarians/:id.json — set a library's caps: the most
  # books it may hold and the most members it may have. A
  # blank cap means no limit.
  def update
    library = BookLibrary.find(params[:id])
    if library.update(library_params)
      render json: { library: library_json(library) }
    else
      render json: { error: library.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # POST /librarians/:id/suspend.json — revoking a librarian:
  # their library vanishes from its members' shelves and
  # lists and its librarian can no longer manage it, but
  # nothing is deleted.
  def suspend
    library = BookLibrary.find(params[:id])
    if library.owner_id == current_user.id
      return render json: { error: "You can't suspend your own library." }, status: :unprocessable_entity
    end

    library.update!(suspended_at: Time.current)
    render json: { library: library_json(library) }
  end

  # POST /librarians/:id/unsuspend.json — the library and its
  # librarian come back exactly as they were.
  def unsuspend
    library = BookLibrary.find(params[:id])
    library.update!(suspended_at: nil)
    render json: { library: library_json(library) }
  end

  private

  def library_params
    params.require(:book_library).permit(:max_books, :max_members)
  end

  def library_json(library)
    {
      id: library.id,
      name: library.name,
      owner_name: library.owner&.name,
      owner_email: library.owner&.email_address,
      books_count: library.books.in_library.count,
      available_count: library.books.in_library.where(available: true).count,
      members_count: library.borrowers.count,
      max_books: library.max_books,
      max_members: library.max_members,
      suspended: library.suspended?,
      created_at: library.created_at
    }
  end
end
