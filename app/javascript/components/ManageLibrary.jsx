import React, { useState, useEffect } from "react";
import { Link } from "react-router-dom";
import { useCurrentUser } from "../hooks/useCurrentUser";

const cardClasses =
  "block bg-white rounded-lg shadow p-4 sm:p-6 hover:shadow-xl transition-shadow duration-200 border border-gray-100";

function ManageCard({ to, title, text }) {
  return (
    <Link to={to} className={cardClasses}>
      <h3 className="text-lg font-bold text-gray-900 mb-1">{title}</h3>
      <p className="text-sm text-gray-600">{text}</p>
    </Link>
  );
}

function AttentionCard({ to, count, label }) {
  return (
    <Link
      to={to}
      className="block bg-white rounded-lg shadow p-4 sm:p-5 border-l-4 border-red-600 hover:shadow-xl transition-shadow duration-200"
    >
      <p className="text-2xl sm:text-3xl font-bold text-red-700">{count}</p>
      <p className="text-xs sm:text-sm text-gray-600 mt-1">{label}</p>
    </Link>
  );
}

function StatTile({ value, label, accent }) {
  return (
    <div className={`bg-white rounded-lg shadow p-4 sm:p-5 border-l-4 ${accent}`}>
      <p className="text-2xl sm:text-3xl font-bold text-gray-900">{value}</p>
      <p className="text-xs sm:text-sm text-gray-600 mt-1">{label}</p>
    </div>
  );
}

// Manage my Library: the owner's dashboard and workbench. The
// top of the page is live: what needs attention, how the
// readers are doing, and the state of this library. The tools
// that change things sit below, as cards.
function ManageLibrary() {
  const currentUser = useCurrentUser();
  const libraryName = currentUser?.current_library_name || "My Library";
  const [borrowRequests, setBorrowRequests] = useState([]);
  const [membershipRequests, setMembershipRequests] = useState([]);
  const [readers, setReaders] = useState([]);
  const [books, setBooks] = useState([]);
  const [loaded, setLoaded] = useState(false);

  useEffect(() => {
    Promise.all([
      fetch("/borrow_requests.json").then((r) => (r.ok ? r.json() : { borrow_requests: [] })).catch(() => ({ borrow_requests: [] })),
      fetch("/membership_requests.json").then((r) => (r.ok ? r.json() : { membership_requests: [] })).catch(() => ({ membership_requests: [] })),
      fetch("/borrowers.json").then((r) => (r.ok ? r.json() : [])).catch(() => []),
      fetch("/books.json").then((r) => (r.ok ? r.json() : [])).catch(() => []),
    ]).then(([borrowData, joinData, borrowerData, bookData]) => {
      setBorrowRequests(borrowData.borrow_requests || []);
      setMembershipRequests(joinData.membership_requests || []);
      setReaders(Array.isArray(borrowerData) ? borrowerData : []);
      setBooks(Array.isArray(bookData) ? bookData : []);
      setLoaded(true);
    });
  }, []);

  const waitingBorrows = borrowRequests.filter((r) => r.status === "pending").length;
  const waitingJoins = membershipRequests.filter((r) => r.status === "pending").length;
  const overdueReaders = readers
    .filter((b) => (b.overdue_books_count || 0) > 0)
    .sort((a, b) => (b.overdue_books_count || 0) - (a.overdue_books_count || 0));
  const overdueTotal = overdueReaders.reduce((sum, b) => sum + (b.overdue_books_count || 0), 0);
  const restricted = readers.filter((b) => b.standing < 50).length;
  const availableCount = books.filter((b) => b.available).length;
  const allCaughtUp = waitingBorrows === 0 && waitingJoins === 0 && overdueTotal === 0;

  return (
    <div className="max-w-7xl mx-auto px-4 sm:px-6">
      <div className="mb-6 sm:mb-8">
        <h1 className="text-2xl sm:text-3xl lg:text-4xl font-bold text-gray-900 mb-2">Manage my Library</h1>
        <p className="text-sm sm:text-base text-gray-600">
          You are managing <span className="font-semibold text-gray-900">{libraryName}</span>.
          Adding and importing put books into this library.
        </p>
      </div>

      {!loaded ? (
        <p className="text-gray-600 mb-6 sm:mb-8">Loading…</p>
      ) : (
        <>
          <h2 className="text-xl sm:text-2xl font-bold mb-3 sm:mb-4">Needs attention</h2>
          {allCaughtUp ? (
            <div className="bg-white rounded shadow p-4 sm:p-6 mb-6 sm:mb-8">
              <p className="text-gray-700">All caught up. Nothing is waiting on you right now.</p>
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 sm:gap-4 mb-6 sm:mb-8">
              {waitingBorrows > 0 && (
                <AttentionCard to="/requests" count={waitingBorrows} label={waitingBorrows === 1 ? "borrow request waiting" : "borrow requests waiting"} />
              )}
              {waitingJoins > 0 && (
                <AttentionCard to="/requests" count={waitingJoins} label={waitingJoins === 1 ? "membership request waiting" : "membership requests waiting"} />
              )}
              {overdueTotal > 0 && (
                <AttentionCard to="/borrowers" count={overdueTotal} label={overdueTotal === 1 ? "book overdue" : "books overdue"} />
              )}
            </div>
          )}

          <h2 className="text-xl sm:text-2xl font-bold mb-3 sm:mb-4">Your readers</h2>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 sm:gap-4 mb-4">
            <StatTile value={readers.length} label={readers.length === 1 ? "reader" : "readers"} accent="border-amber-900" />
            <StatTile value={overdueReaders.length} label="readers with overdue books" accent="border-amber-700" />
            <StatTile value={restricted} label="restricted (standing under 50)" accent="border-red-600" />
          </div>
          {overdueReaders.length > 0 && (
            <div className="bg-white rounded shadow p-4 sm:p-6 mb-6 sm:mb-8">
              <h3 className="font-bold text-gray-900 mb-2">Overdue now</h3>
              <ul className="space-y-2">
                {overdueReaders.slice(0, 5).map((b) => (
                  <li key={b.id} className="flex items-center justify-between gap-3">
                    <Link to={`/borrowers/${b.id}`} className="font-medium text-amber-900 hover:underline truncate">
                      {b.name}
                    </Link>
                    <span className="text-sm font-semibold text-red-700 whitespace-nowrap">
                      {b.overdue_books_count} overdue · standing {b.standing}
                    </span>
                  </li>
                ))}
              </ul>
              {overdueReaders.length > 5 && (
                <p className="text-sm text-gray-500 mt-2">And {overdueReaders.length - 5} more in My Readers.</p>
              )}
            </div>
          )}

          <h2 className="text-xl sm:text-2xl font-bold mb-3 sm:mb-4">Your library</h2>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 sm:gap-4 mb-6 sm:mb-8">
            <StatTile value={books.length} label="books in this library" accent="border-amber-900" />
            <StatTile value={availableCount} label="available" accent="border-amber-700" />
            <StatTile value={books.length - availableCount} label="checked out" accent="border-amber-500" />
          </div>
        </>
      )}

      <h2 className="text-xl sm:text-2xl font-bold mb-3 sm:mb-4">Tools</h2>
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3 sm:gap-4">
        <ManageCard to="/books/new" title="Add a book" text="Add one book by hand, with its cover and details." />
        <ManageCard to="/books/import" title="Import CSV" text="Bring in a whole list of books at once." />
        <ManageCard to="/books/enrich" title="Fill missing details" text="Look up covers and details for the books that are missing them." />
        <ManageCard to="/books" title="Catalogue" text="Every book in this library, available or out, with edit and delete." />
        <ManageCard to="/borrowers" title="My Readers" text="Your members, their standing, and your invite link." />
        <ManageCard to="/requests" title="Requests" text="Borrow and membership requests, and their history." />
        <a href="/books/export.csv" className={cardClasses}>
          <h3 className="text-lg font-bold text-gray-900 mb-1">Export catalogue (CSV)</h3>
          <p className="text-sm text-gray-600">Download the whole catalogue, so it exists somewhere besides this database.</p>
        </a>
      </div>
    </div>
  );
}

export default ManageLibrary;
