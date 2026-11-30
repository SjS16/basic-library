import React, { useState, useEffect } from "react";
import { Link } from "react-router-dom";
import Search from "./books/bookListHelpers/Search";
import BookFilter from "./books/bookListHelpers/BookFilter";
import BookSort from "./books/bookListHelpers/BookSort";
import Pagination from "./Pagination";
import { spineFor } from "../utils/bookSpine";
import BookCover from "./BookCover";
import MiniSpines from "./MiniSpines";
import { useCurrentUser } from "../hooks/useCurrentUser";

const BOOKS_PER_PAGE = 20;
const SPINES_PER_SHELF = 16;

// The same ordering the catalogue offers, so the two lists
// behave alike: title, author, year, rating, recently added.
function sortBooks(list, sortBy) {
  return [...list].sort((a, b) => {
    if (sortBy === "author") {
      return (a.author || "").localeCompare(b.author || "");
    } else if (sortBy === "published_year") {
      return (b.published_year || 0) - (a.published_year || 0);
    } else if (sortBy === "rating") {
      return (b.rating || 0) - (a.rating || 0);
    } else if (sortBy === "recently_added") {
      return new Date(b.created_at || 0) - new Date(a.created_at || 0);
    }
    return (a.title || "").localeCompare(b.title || "");
  });
}

// My Shelves: the unified catalogue. Every book in every
// library this account can reach, available or out, each
// tagged with its library. Borrowing happens on the book's
// own page, inside its own library.
function Shelves() {
  const currentUser = useCurrentUser();
  const isOwner = !!currentUser?.current_library_owner;
  const [books, setBooks] = useState([]);
  const [libraries, setLibraries] = useState([]);
  const [libraryFilter, setLibraryFilter] = useState(() => {
    try {
      return sessionStorage.getItem("shelvesLibraryFilter") || "all";
    } catch {
      return "all";
    }
  });
  const [pickerOpen, setPickerOpen] = useState(false);
  const [libraryQuery, setLibraryQuery] = useState("");
  const [genreFilter, setGenreFilter] = useState("all");
  const [statusFilter, setStatusFilter] = useState("all");
  const [sortBy, setSortBy] = useState("title");
  const [searchQuery, setSearchQuery] = useState("");
  const [viewMode, setViewMode] = useState("rows");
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

  const genres = [...new Set(books.map((book) => book.genre).filter(Boolean))].sort((a, b) =>
    a.localeCompare(b)
  );

  // The library picked on an earlier visit may have gone
  // away since; fall back to all rather than an empty page.
  const activeLibraryFilter =
    libraryFilter !== "all" && libraries.some((library) => String(library.id) === libraryFilter)
      ? libraryFilter
      : "all";

  // Your own library first, then friends' A to Z, so the
  // list stays scannable however many libraries join.
  const sortedLibraries = [...libraries].sort((a, b) => {
    if (a.id === currentUser?.owned_library_id) return -1;
    if (b.id === currentUser?.owned_library_id) return 1;
    return (a.name || "").localeCompare(b.name || "");
  });
  const libraryCount = (id) => books.filter((book) => book.library_id === id).length;
  const pickerLibraries = sortedLibraries.filter((library) =>
    (library.name || "").toLowerCase().includes(libraryQuery.trim().toLowerCase())
  );
  const pickerRowClasses = (active) =>
    `block w-full text-left px-3 py-2 text-sm truncate ${active ? "bg-amber-50 font-semibold text-amber-950" : "hover:bg-gray-50 text-gray-700"}`;

  const filtered = books.filter((book) => {
    if (activeLibraryFilter !== "all" && book.library_id !== Number(activeLibraryFilter)) return false;
    if (genreFilter !== "all" && book.genre !== genreFilter) return false;
    if (statusFilter === "available" && !book.available) return false;
    if (statusFilter === "unavailable" && book.available) return false;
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
  const visible = sortBooks(filtered, sortBy);

  const shelfGroups = [];
  for (let i = 0; i < visible.length; i += SPINES_PER_SHELF) {
    shelfGroups.push(visible.slice(i, i + SPINES_PER_SHELF));
  }

  const totalPages = Math.ceil(visible.length / BOOKS_PER_PAGE);
  const currentPage = Math.min(page, Math.max(totalPages, 1));
  const pageBooks = visible.slice((currentPage - 1) * BOOKS_PER_PAGE, currentPage * BOOKS_PER_PAGE);

  const pickLibrary = (value) => {
    setLibraryFilter(value);
    setPage(1);
    setPickerOpen(false);
    setLibraryQuery("");
    try {
      sessionStorage.setItem("shelvesLibraryFilter", value);
    } catch {
      // Remembering is a nicety, not a requirement.
    }
  };

  const pickGenre = (value) => {
    setGenreFilter(value);
    setPage(1);
  };

  const pickStatus = (value) => {
    setStatusFilter(value);
    setPage(1);
  };

  const pickSort = (value) => {
    setSortBy(value);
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
            Every book across every library you belong to, available or out.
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
              {libraries.length > 4 ? (
                <div className="relative">
                  <button
                    type="button"
                    onClick={() => setPickerOpen(!pickerOpen)}
                    className="w-full sm:w-64 flex items-center justify-between px-3 py-2 text-sm sm:text-base border border-gray-300 rounded-lg bg-white"
                    aria-haspopup="listbox"
                    aria-expanded={pickerOpen}
                  >
                    <span className="truncate">
                      {activeLibraryFilter === "all"
                        ? `All libraries (${libraries.length})`
                        : libraries.find((library) => String(library.id) === activeLibraryFilter)?.name}
                    </span>
                    <span className="ml-2 text-gray-400">▾</span>
                  </button>
                  {pickerOpen && (
                    <>
                      <div className="fixed inset-0 z-10" onClick={() => setPickerOpen(false)} />
                      <div className="absolute z-20 mt-1 w-full sm:w-64 bg-white border border-gray-200 rounded-lg shadow-lg overflow-hidden">
                        <input
                          type="text"
                          value={libraryQuery}
                          onChange={(e) => setLibraryQuery(e.target.value)}
                          placeholder="Find a library…"
                          className="w-full px-3 py-2 text-sm border-b border-gray-100 focus:outline-none"
                          autoFocus
                        />
                        <ul className="max-h-60 overflow-y-auto py-1" role="listbox">
                          <li>
                            <button type="button" onClick={() => pickLibrary("all")} className={pickerRowClasses(activeLibraryFilter === "all")}>
                              All libraries
                              <span className="text-gray-400 text-xs ml-1">· {books.length} books</span>
                            </button>
                          </li>
                          {pickerLibraries.map((library) => (
                            <li key={library.id}>
                              <button type="button" onClick={() => pickLibrary(String(library.id))} className={pickerRowClasses(activeLibraryFilter === String(library.id))}>
                                {library.name}
                                {library.id === currentUser?.owned_library_id && (
                                  <span className="text-amber-700 text-xs ml-1">(yours)</span>
                                )}
                                <span className="text-gray-400 text-xs ml-1">· {libraryCount(library.id)}</span>
                              </button>
                            </li>
                          ))}
                          {pickerLibraries.length === 0 && (
                            <li className="px-3 py-2 text-sm text-gray-500">No library matches that.</li>
                          )}
                        </ul>
                      </div>
                    </>
                  )}
                </div>
              ) : (
                <div className="flex flex-wrap gap-2">
                  <button onClick={() => pickLibrary("all")} className={chipClasses(activeLibraryFilter === "all")}>
                    All libraries
                  </button>
                  {sortedLibraries.map((library) => (
                    <button
                      key={library.id}
                      onClick={() => pickLibrary(String(library.id))}
                      className={chipClasses(activeLibraryFilter === String(library.id))}
                    >
                      {library.name}
                    </button>
                  ))}
                </div>
              )}
            </div>
          )}
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 sm:gap-4 mt-3 sm:mt-4">
          <div>
            <label className="block text-xs sm:text-sm font-medium text-gray-700 mb-2">Genre</label>
            <select
              value={genreFilter}
              onChange={(e) => pickGenre(e.target.value)}
              className="w-full px-4 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-amber-600 focus:border-transparent bg-white"
            >
              <option value="all">All genres</option>
              {genres.map((genre) => (
                <option key={genre} value={genre}>
                  {genre}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-xs sm:text-sm font-medium text-gray-700 mb-2">Status</label>
            <BookFilter onFilter={pickStatus} value={statusFilter} />
          </div>
          <div>
            <label className="block text-xs sm:text-sm font-medium text-gray-700 mb-2">Order by</label>
            <BookSort onSort={pickSort} value={sortBy} />
          </div>
        </div>
      </div>

      <div className="flex items-center justify-end mb-3">
        <div className="inline-flex bg-white border border-gray-200 rounded-lg p-1 shadow-sm" role="group" aria-label="List style">
          <button
            onClick={() => setViewMode("rows")}
            className={`px-3 py-1.5 text-sm rounded-md transition-colors ${viewMode === "rows" ? "bg-amber-800 text-amber-50" : "text-gray-600 hover:bg-gray-50"}`}
          >
            Rows
          </button>
          <button
            onClick={() => setViewMode("shelf")}
            className={`px-3 py-1.5 text-sm rounded-md transition-colors ${viewMode === "shelf" ? "bg-amber-800 text-amber-50" : "text-gray-600 hover:bg-gray-50"}`}
          >
            Shelf
          </button>
        </div>
      </div>

      {!loaded ? (
        <p className="text-gray-600">Loading…</p>
      ) : books.length === 0 ? (
        <div className="bg-white rounded-lg shadow p-12 text-center">
          <MiniSpines />
          <h3 className="text-xl font-semibold text-gray-900 mb-2">Nothing on the shelves yet</h3>
          <p className="text-gray-600">When a library you belong to has books, they show up here.</p>
        </div>
      ) : visible.length === 0 ? (
        <div className="bg-white rounded-lg shadow p-12 text-center">
          <MiniSpines />
          <h3 className="text-xl font-semibold text-gray-900 mb-2">No books match</h3>
          <p className="text-gray-600">Try a different search, or another library.</p>
        </div>
      ) : viewMode === "shelf" ? (
        <ShelfView groups={shelfGroups} />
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

// The bookshelf view: the same filtered, ordered books as
// the rows, standing as spines on boards. A spine's colour
// and size come from the book itself (see spineFor), a
// checked-out book stays on the shelf, faded and wearing an
// OUT band like a library sticker, and every spine opens
// its book page.
function ShelfView({ groups }) {
  return (
    <div>
      <div className="space-y-6">
        {groups.map((group, groupIndex) => (
          <div
            key={groupIndex}
            className="bg-gradient-to-b from-amber-50/70 to-white rounded-lg shadow px-3 sm:px-4 pt-4 border-b-[10px] border-[#8a6b45]"
          >
            <div className="flex items-end gap-[3px]">
              {group.map((book) => {
                const spine = spineFor(book);
                return (
                  <Link
                    key={book.id}
                    to={`/books/${book.id}`}
                    title={`${book.title} — ${book.author} · ${book.library_name}${book.available ? "" : " · Checked out"}`}
                    className={`relative overflow-hidden rounded-t flex justify-center pt-2 shadow ${book.available ? "" : "opacity-70 saturate-[.35]"}`}
                    style={{ backgroundColor: spine.color, height: spine.height, flexGrow: spine.width, flexShrink: 1, flexBasis: spine.width, minWidth: 18, maxWidth: spine.width * 2.5 }}
                  >
                    <span
                      className="text-amber-50 font-serif text-[10px] tracking-wide whitespace-nowrap overflow-hidden"
                      style={{ writingMode: "vertical-rl", maxHeight: spine.height - 14 }}
                    >
                      {book.title}
                    </span>
                    {!book.available && (
                      <span className="absolute top-8 left-0 right-0 bg-amber-50/95 text-gray-900 text-[8px] font-bold text-center tracking-[0.2em] py-0.5 shadow">
                        OUT
                      </span>
                    )}
                  </Link>
                );
              })}
            </div>
          </div>
        ))}
      </div>
      <p className="text-xs text-gray-500 mt-3">Spines with an OUT band are checked out. Every spine opens its book page.</p>
    </div>
  );
}

function ShelfRow({ book }) {
  return (
    <div className="bg-white rounded-lg shadow hover:shadow-lg transition-shadow duration-200 overflow-hidden border border-gray-100">
      <div className="flex flex-col sm:flex-row gap-3 sm:gap-4 p-4 sm:p-5">
        <div className="flex-shrink-0 mx-auto sm:mx-0">
          <BookCover book={book} className="w-20 h-28 sm:w-24 sm:h-32" />
        </div>
        <div className="flex-1 min-w-0">
          <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-2">
            <div className="flex-1 min-w-0">
              <Link
                to={`/books/${book.id}`}
                className="text-lg sm:text-xl font-bold text-gray-900 hover:text-amber-800 transition-colors block mb-1"
              >
                {book.title}
              </Link>
              <p className="text-gray-600 text-xs sm:text-sm mb-2">
                by {book.author}{book.edition ? ` · ${book.edition}` : ""}
              </p>
              <div className="flex flex-wrap gap-2">
                {book.genre && (
                  <span className="px-2 py-1 bg-amber-100 text-amber-900 rounded text-xs font-medium border border-amber-900">
                    {book.genre}
                  </span>
                )}
                <span className={book.available
                  ? "px-2 py-1 bg-green-100 text-green-900 rounded text-xs font-medium border border-green-900"
                  : "px-2 py-1 bg-red-100 text-red-900 rounded text-xs font-medium border border-red-900"}>
                  {book.available ? "Available" : "Checked out"}
                </span>
              </div>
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
