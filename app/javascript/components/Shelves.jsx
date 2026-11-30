import React, { useState, useEffect } from "react";
import { Link } from "react-router-dom";
import Search from "./books/bookListHelpers/Search";
import Pagination from "./Pagination";
import { useCurrentUser } from "../hooks/useCurrentUser";

const BOOKS_PER_PAGE = 20;

// My Shelves: every book currently available in every library
// this account can reach, each tagged with its library. A
// discovery page only; borrowing happens on the book's own
// page, inside its own library.
function Shelves() {
  const currentUser = useCurrentUser();
  const isOwner = !!currentUser?.current_library_owner;
  const [books, setBooks] = useState([]);
  const [libraries, setLibraries] = useState([]);
  const [libraryFilter, setLibraryFilter] = useState("all");
  const [searchQuery, setSearchQuery] = useState("");
  const [page, setPage] = useState(1);
  const [loaded, setLoaded] = useState(false);

  useEffect(() => {
    fetch("/shelves.json")
      .then((res) => (res.ok ? res.json() : { books: [], libraries: [] }))
      .then((data) => {
        setBooks(data.books || []);
        setLibraries(data.libraries || []);
        setLoaded(true);
      })
      .catch(() => setLoaded(true));
  }, []);

  const visible = books.filter((book) => {
    if (libraryFilter !== "all" && book.library_id !== Number(libraryFilter)) return false;
    if (searchQuery && searchQuery.length >= 2) {
      const q = searchQuery.toLowerCase();
      return (
        book.title?.toLowerCase().includes(q) ||
        book.author?.toLowerCase().includes(q) ||
        book.genre?.toLowerCase().includes(q)
      );
    }
    return true;
  });

  const totalPages = Math.ceil(visible.length / BOOKS_PER_PAGE);
  const currentPage = Math.min(page, Math.max(totalPages, 1));
  const pageBooks = visible.slice((currentPage - 1) * BOOKS_PER_PAGE, currentPage * BOOKS_PER_PAGE);

  const pickLibrary = (value) => {
    setLibraryFilter(value);
    setPage(1);
  };

  const chipClasses = (active) =>
    active
      ? "px-3 py-1.5 rounded-full text-xs sm:text-sm font-semibold bg-amber-800 text-amber-50 border border-amber-900"
      : "px-3 py-1.5 rounded-full text-xs sm:text-sm font-semibold bg-white text-gray-700 border border-gray-300 hover:bg-amber-50";

  return (
    <div className="max-w-7xl mx-auto px-4 sm:px-6">
      <div className="mb-6 sm:mb-8 flex flex-col sm:flex-row sm:justify-between sm:items-start gap-4">
        <div>
          <h1 className="text-2xl sm:text-3xl lg:text-4xl font-bold text-gray-900 mb-2">My Shelves</h1>
          <p className="text-sm sm:text-base text-gray-600">
            Everything available right now, across every library you belong to.
            Open a book to visit its page; borrowing happens in its own library.
          </p>
        </div>
        {isOwner && (
          <div className="flex flex-col sm:flex-row gap-2">
            <Link
              to="/manage"
              className="px-4 sm:px-6 py-2 sm:py-3 bg-white border-2 border-amber-900 text-amber-900 rounded-lg hover:bg-amber-100 shadow transition-all duration-200 flex items-center justify-center gap-2 text-sm sm:text-base whitespace-nowrap font-medium"
            >
              Manage my Library
            </Link>
          </div>
        )}
      </div>

      <div className="bg-white rounded-lg shadow p-4 sm:p-6 mb-6">
        <div className="flex flex-col lg:flex-row lg:items-end gap-3 sm:gap-4">
          <div className="flex-1">
            <label className="block text-xs sm:text-sm font-medium text-gray-700 mb-2">Search</label>
            <Search onSearch={(q) => { setSearchQuery(q); setPage(1); }} value={searchQuery} />
          </div>
          {libraries.length > 1 && (
            <div>
              <label className="block text-xs sm:text-sm font-medium text-gray-700 mb-2">Library</label>
              <div className="flex flex-wrap gap-2">
                <button onClick={() => pickLibrary("all")} className={chipClasses(libraryFilter === "all")}>
                  All libraries
                </button>
                {libraries.map((library) => (
                  <button
                    key={library.id}
                    onClick={() => pickLibrary(String(library.id))}
                    className={chipClasses(libraryFilter === String(library.id))}
                  >
                    {library.name}
                  </button>
                ))}
              </div>
            </div>
          )}
        </div>
      </div>

      {!loaded ? (
        <p className="text-gray-600">Loading…</p>
      ) : books.length === 0 ? (
        <div className="bg-white rounded-lg shadow p-12 text-center">
          <h3 className="text-xl font-semibold text-gray-900 mb-2">Nothing on the shelves yet</h3>
          <p className="text-gray-600">When a library you belong to has books available, they show up here.</p>
        </div>
      ) : visible.length === 0 ? (
        <div className="bg-white rounded-lg shadow p-12 text-center">
          <h3 className="text-xl font-semibold text-gray-900 mb-2">No books match</h3>
          <p className="text-gray-600">Try a different search, or another library.</p>
        </div>
      ) : (
        <>
          <div className="space-y-3">
            {pageBooks.map((book) => (
              <ShelfRow key={book.id} book={book} />
            ))}
          </div>
          {totalPages > 1 && (
            <p className="text-center text-sm text-gray-500 mt-6">
              Showing {(currentPage - 1) * BOOKS_PER_PAGE + 1}–{Math.min(currentPage * BOOKS_PER_PAGE, visible.length)} of {visible.length} books
            </p>
          )}
          <Pagination currentPage={currentPage} totalPages={totalPages} onPageChange={setPage} />
        </>
      )}
    </div>
  );
}

function ShelfRow({ book }) {
  return (
    <div className="bg-white rounded-lg shadow-md hover:shadow-xl transition-shadow duration-200 overflow-hidden border border-gray-100">
      <div className="flex flex-col sm:flex-row gap-3 sm:gap-4 p-4 sm:p-5">
        <div className="flex-shrink-0 mx-auto sm:mx-0">
          {book.cover_url ? (
            <img
              src={book.cover_url}
              alt={book.title}
              className="w-20 h-28 sm:w-24 sm:h-32 object-cover rounded shadow-sm"
            />
          ) : (
            <div className="w-20 h-28 sm:w-24 sm:h-32 bg-gradient-to-br from-gray-200 to-gray-300 rounded shadow-sm flex items-center justify-center">
              <svg className="w-10 h-10 sm:w-12 sm:h-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253" />
              </svg>
            </div>
          )}
        </div>
        <div className="flex-1 min-w-0">
          <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-2">
            <div className="flex-1 min-w-0">
              <Link
                to={`/books/${book.id}`}
                className="text-lg sm:text-xl font-bold text-gray-900 hover:text-blue-600 transition-colors block mb-1"
              >
                {book.title}
              </Link>
              <p className="text-gray-600 text-xs sm:text-sm mb-2">
                by {book.author}{book.edition ? ` · ${book.edition}` : ""}
              </p>
              {book.genre && (
                <span className="px-2 py-1 bg-amber-100 text-amber-900 rounded text-xs font-medium border border-amber-900">
                  {book.genre}
                </span>
              )}
            </div>
            <div className="sm:ml-4 self-start">
              <span className="inline-flex items-center px-2 sm:px-3 py-1 sm:py-1.5 rounded-full text-xs sm:text-sm font-semibold bg-gray-100 text-gray-700 border border-gray-400 whitespace-nowrap">
                📚 {book.library_name}
              </span>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

export default Shelves;
