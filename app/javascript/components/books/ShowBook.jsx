import React, { useState, useEffect } from "react";
import { useNavigate, useParams, Link } from "react-router-dom";
import { useCurrentUser } from "../../hooks/useCurrentUser";
import { getAuthHeaders } from "../../utils/csrf";
import RecommendBookForm from "../recommendations/RecommendBookForm";

function ShowBook() {
  const [book, setBook] = useState({});
  const [myRequests, setMyRequests] = useState([]);
  const [requestError, setRequestError] = useState("");
  const [requestBusy, setRequestBusy] = useState(false);
  const navigate = useNavigate();
  const { id } = useParams();
  const currentUser = useCurrentUser();
  // Ownership on this page is per book: the account owns the
  // library this book belongs to. Owning a different library
  // (the home library on /me) confers nothing here, so the
  // flag rides on the book payload itself.
  const isOwner = !!book.owned_by_current_user;
  // Raw ownership: while her library is suspended a librarian
  // keeps exactly one power over its books, recording returns.
  const viewerRunsLibrary = !!book.library_owned_by_current_user;
  const canReturn = isOwner || viewerRunsLibrary;
  const myBorrowerId = currentUser?.borrower_id;

  const fetchBook = () => {
    if (!id) return;
    fetch(`/books/${id}.json`)
      .then((res) => res.json())
      .then((data) => setBook(data))
      .catch((err) => console.error("Error fetching book:", err));
  };

  useEffect(fetchBook, [id]);

  const fetchMyRequests = () => {
    fetch("/borrow_requests.json")
      .then((res) => (res.ok ? res.json() : { borrow_requests: [] }))
      .then((data) => setMyRequests(data.borrow_requests || []))
      .catch(() => {});
  };

  useEffect(() => {
    if (myBorrowerId) fetchMyRequests();
  }, [myBorrowerId]);

  // The member's live request for this book, if any. Declined and
  // cancelled requests do not block asking again.
  const myRequest =
    book.my_request ||
    myRequests.find(
      (r) => r.book?.id === Number(id) && (r.status === "pending" || r.status === "approved")
    );
  const lastDeclined =
    !myRequest && myRequests.find((r) => r.book?.id === Number(id) && r.status === "declined");

  const handleRequest = async () => {
    setRequestError("");
    setRequestBusy(true);
    try {
      const res = await fetch("/borrow_requests.json", {
        method: "POST",
        headers: getAuthHeaders(),
        body: JSON.stringify({ borrow_request: { book_id: book.id } }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) setRequestError(data.error || "Could not send the request.");
      else fetchBook();
    } catch (err) {
      setRequestError("Could not send the request.");
    }
    setRequestBusy(false);
    fetchMyRequests();
  };

  const handleCancelRequest = async (requestId) => {
    try {
      await fetch(`/borrow_requests/${requestId}/cancel.json`, {
        method: "POST",
        headers: getAuthHeaders(),
      });
    } catch (err) {
      // The refreshed list below shows the true state either way.
    }
    fetchBook();
    fetchMyRequests();
  };

  // Owner decisions on this book's pending requests, made in
  // place: approving lends the book on the spot, and the
  // refreshed payload shows the loan in the timeline below.
  const [pendingBusy, setPendingBusy] = useState(false);
  const [pendingError, setPendingError] = useState("");

  const actOnPendingRequest = async (requestId, action) => {
    setPendingError("");
    setPendingBusy(true);
    try {
      const res = await fetch(`/borrow_requests/${requestId}/${action}.json`, {
        method: "POST",
        headers: getAuthHeaders(),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) setPendingError(data.error || "Could not save that decision.");
    } catch (err) {
      setPendingError("Could not save that decision.");
    }
    setPendingBusy(false);
    fetchBook();
  };

  const askedLabel = (createdAt) => {
    if (!createdAt) return "";
    const asked = new Date(createdAt);
    const days = Math.max(0, Math.floor((Date.now() - asked.getTime()) / 86400000));
    const date = asked.toLocaleDateString(undefined, { month: "short", day: "numeric" });
    if (days <= 0) return `Asked ${date} · today`;
    return `Asked ${date} · waiting ${days} ${days === 1 ? "day" : "days"}`;
  };

  // Owner lending, straight from the book page: pick an existing
  // member, or quick-add someone by name only (no account needed).
  const [members, setMembers] = useState([]);
  const [selectedMemberId, setSelectedMemberId] = useState("");
  const [quickName, setQuickName] = useState("");
  const [nameMatches, setNameMatches] = useState(null);
  const [checkoutError, setCheckoutError] = useState("");
  const [checkoutBusy, setCheckoutBusy] = useState(false);

  const fetchMembers = () => {
    fetch("/borrowers.json")
      .then((res) => (res.ok ? res.json() : []))
      .then((data) => setMembers(data))
      .catch(() => {});
  };

  useEffect(() => {
    if (isOwner) fetchMembers();
  }, [isOwner]);

  const errorText = (data) => {
    if (data && typeof data === "object") {
      const messages = Object.values(data).flat().filter(Boolean);
      if (messages.length > 0) return messages.join(" ");
    }
    return "";
  };

  const checkoutTo = async (borrowerId) => {
    setCheckoutError("");
    setCheckoutBusy(true);
    try {
      const res = await fetch(`/borrowers/${borrowerId}/checkout_book.json`, {
        method: "POST",
        headers: getAuthHeaders(),
        body: JSON.stringify({ book_id: book.id }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        setCheckoutError(errorText(data) || "Could not check out the book.");
      } else {
        setNameMatches(null);
        setQuickName("");
        setSelectedMemberId("");
        fetchBook();
      }
    } catch (err) {
      setCheckoutError("Could not check out the book.");
    }
    setCheckoutBusy(false);
  };

  const createAndCheckout = async (name) => {
    setCheckoutError("");
    setCheckoutBusy(true);
    try {
      const res = await fetch("/borrowers.json", {
        method: "POST",
        headers: getAuthHeaders(),
        body: JSON.stringify({ borrower: { name, standing: 100 } }),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        setCheckoutError(errorText(data) || "Could not add that member.");
        setCheckoutBusy(false);
        return;
      }
      fetchMembers();
      await checkoutTo(data.id);
    } catch (err) {
      setCheckoutError("Could not add that member.");
      setCheckoutBusy(false);
    }
  };

  // Before creating a name-only member, check for a same-name member
  // or an account with that name, and warn if either exists.
  const handleQuickAdd = async () => {
    const name = quickName.trim();
    if (!name) return;
    setCheckoutError("");
    setCheckoutBusy(true);
    try {
      const res = await fetch(`/borrowers/name_check.json?name=${encodeURIComponent(name)}`);
      const data = await res.json().catch(() => ({}));
      if (res.ok && ((data.borrowers || []).length > 0 || (data.accounts || []).length > 0)) {
        setNameMatches(data);
        setCheckoutBusy(false);
        return;
      }
    } catch (err) {
      // If the check itself fails, fall through and add the member.
    }
    setCheckoutBusy(false);
    createAndCheckout(name);
  };

  const handleReturn = async () => {
    const borrowerId = book.current_loan?.borrower?.id;
    if (!borrowerId) return;
    setCheckoutError("");
    setCheckoutBusy(true);
    try {
      const res = await fetch(`/borrowers/${borrowerId}/return_book.json`, {
        method: "POST",
        headers: getAuthHeaders(),
        body: JSON.stringify({ book_id: book.id }),
      });
      if (!res.ok) setCheckoutError("Could not mark the book returned.");
      else fetchBook();
    } catch (err) {
      setCheckoutError("Could not mark the book returned.");
    }
    setCheckoutBusy(false);
  };

  // A book can be marked checked out with no loan behind it
  // (the availability flag set by hand, say). There is no loan
  // to close then; the owner just flips the book back to
  // available, which the server allows only for their books.
  const handleMarkAvailable = async () => {
    setCheckoutError("");
    setCheckoutBusy(true);
    try {
      const res = await fetch(`/books/${book.id}.json`, {
        method: "PUT",
        headers: getAuthHeaders(),
        body: JSON.stringify({ book: { available: true } }),
      });
      if (!res.ok) setCheckoutError("Could not mark the book available.");
      else fetchBook();
    } catch (err) {
      setCheckoutError("Could not mark the book available.");
    }
    setCheckoutBusy(false);
  };

  // Rating from the book page: tapping a star updates the
  // viewer's own reading status on this copy. With no status
  // yet, the first tap files the book on their Read shelf
  // with that rating, the same as rating it from the
  // Nightstand after marking it read.
  const rateBook = async (n) => {
    const status = book.my_reading_status;
    try {
      if (status) {
        await fetch(`/borrowers/${status.borrower_id}/reading_statuses/${status.id}.json`, {
          method: "PUT",
          headers: getAuthHeaders(),
          body: JSON.stringify({ reading_status: { rating: n } }),
        });
      } else if (book.my_borrower_record_id) {
        await fetch(`/borrowers/${book.my_borrower_record_id}/reading_statuses.json`, {
          method: "POST",
          headers: getAuthHeaders(),
          body: JSON.stringify({ reading_status: { book_id: book.id, status: "read", rating: n } }),
        });
      }
    } catch (err) {
      // The refetch below shows what actually landed.
    }
    fetchBook();
  };

  const starRow = (value) => (
    <div className="flex items-center gap-0.5">
      {[1, 2, 3, 4, 5].map((n) => (
        <button
          key={n}
          onClick={() => rateBook(n)}
          className="text-2xl leading-none text-amber-500 hover:scale-125 transition-transform"
          aria-label={`Rate ${n} of 5`}
        >
          {value && n <= value ? "★" : "☆"}
        </button>
      ))}
    </div>
  );

  // Pickup is the handover itself, separate from approval:
  // either side of the lend can record it.
  const [pickupBusy, setPickupBusy] = useState(false);
  const [pickupError, setPickupError] = useState("");

  const handleMarkPickedUp = async () => {
    if (!book.current_loan?.id) return;
    setPickupError("");
    setPickupBusy(true);
    try {
      const res = await fetch(`/loans/${book.current_loan.id}/pickup.json`, {
        method: "POST",
        headers: getAuthHeaders(),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) setPickupError(data.error || "Could not mark the book picked up.");
      else fetchBook();
    } catch (err) {
      setPickupError("Could not mark the book picked up.");
    }
    setPickupBusy(false);
  };

  // The book page is reached from My Shelves, member pages
  // and requests, so its back button returns to wherever the
  // reader actually came from. A fresh landing on this page
  // (a shared link, a refresh) has no in-app history, so it
  // falls back to My Shelves.
  const handleBack = () => {
    if (window.history.state?.idx > 0) navigate(-1);
    else navigate("/shelves");
  };

  const selectedMember = members.find((m) => m.id === Number(selectedMemberId));

  return (
    <div className="p-4 sm:p-6 bg-white rounded shadow max-w-6xl mx-auto">
      <div className="mb-4 sm:mb-6">
        <button
          className="px-3 sm:px-4 py-2 text-sm sm:text-base bg-white border border-gray-300 text-gray-700 rounded hover:bg-gray-50"
          onClick={handleBack}
        >
          ← Back
        </button>
      </div>
      <div className="flex flex-col lg:flex-row gap-6 lg:gap-8">
        {/* Left side - Cover and Edit button */}
        <div className="w-full lg:w-1/2 flex flex-col items-center">
          {book.cover_url ? (
            <img
              src={book.cover_url}
              alt={`${book.title} cover`}
              className="w-full max-w-sm lg:max-w-md rounded shadow-lg mb-4 sm:mb-6"
            />
          ) : (
            <div className="w-full max-w-sm lg:max-w-md aspect-[2/3] bg-gray-200 rounded shadow-lg mb-4 sm:mb-6 flex items-center justify-center">
              <div className="text-center text-gray-500 p-6 sm:p-8">
                <svg
                  className="w-16 h-16 sm:w-24 sm:h-24 mx-auto mb-4"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    strokeWidth={2}
                    d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                  />
                </svg>
                <p className="text-base sm:text-lg">No cover image</p>
              </div>
            </div>
          )}
          {isOwner && (
            <button
              className="w-full sm:w-auto px-4 sm:px-6 py-2 sm:py-3 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 shadow text-sm sm:text-base"
              onClick={() => navigate(`/books/${book.id}/edit`)}
            >
              Edit Book
            </button>
          )}
        </div>

        {/* Right side - Book info */}
        <div className="w-full lg:w-1/2 flex flex-col">
          <div className="flex flex-col sm:flex-row sm:justify-between sm:items-start gap-2 sm:gap-4 mb-4 sm:mb-6">
            <h1 className="text-2xl sm:text-3xl font-bold">{book.title}</h1>
            {book.id && !book.in_library ? (
              <span className="px-2 sm:px-3 py-1 bg-gray-100 text-gray-700 rounded-full text-xs sm:text-sm font-semibold self-start border border-gray-400">
                Not in the library
              </span>
            ) : book.available ? (
              <span className="px-2 sm:px-3 py-1 bg-amber-100 text-amber-900 rounded-full text-xs sm:text-sm font-semibold self-start border border-amber-900">
                Available
              </span>
            ) : (
              <span className="px-2 sm:px-3 py-1 bg-red-100 text-red-900 rounded-full text-xs sm:text-sm font-semibold self-start border border-red-900">
                Checked Out
              </span>
            )}
          </div>

          <div className="space-y-3 sm:space-y-4">
            <InfoField label="Author" value={book.author} />
            <InfoField label="Published Year" value={book.published_year} />
            <InfoField label="Genre" value={book.genre} />
            <InfoField
              label="Condition"
              value={book.condition ? (book.condition_note ? `${book.condition} · ${book.condition_note}` : book.condition) : null}
            />
            <InfoField
              label="Rating"
              value={book.rating ? `${book.rating}/5 ⭐` : "No rating"}
            />
            {book.member_rating?.count > 0 && (
              <InfoField
                label="Member rating"
                value={`${"★".repeat(Math.round(book.member_rating.average))}${"☆".repeat(5 - Math.round(book.member_rating.average))} ${book.member_rating.average} (${book.member_rating.count} member${book.member_rating.count === 1 ? "" : "s"})`}
              />
            )}
            {currentUser && book.in_library && (book.my_reading_status || book.my_borrower_record_id) && (
              <div>
                <h2 className="text-xs sm:text-sm font-semibold text-gray-600 uppercase mb-1">
                  Your rating
                </h2>
                {book.my_reading_status && book.my_reading_status.status !== "read" && !book.my_reading_status.rating ? (
                  <p className="text-sm text-gray-600">
                    {book.my_reading_status.status === "currently_reading"
                      ? "You're reading this now. Your stars will be waiting here when you finish it."
                      : "On your Want to Read list. Your stars will be waiting here once you've read it."}
                  </p>
                ) : (
                  <>
                    {starRow(book.my_reading_status?.rating)}
                    {!book.my_reading_status && (
                      <p className="text-xs text-gray-500 mt-1">
                        Tap a star to put it on your Read shelf with that rating.
                      </p>
                    )}
                  </>
                )}
              </div>
            )}

            {book.library_suspended && viewerRunsLibrary && (
              <div className="bg-red-50 border border-red-200 text-red-800 rounded px-3 py-2 text-sm mb-2">
                Your library is suspended. You can record returns here, and nothing else, until the app owner brings it back.
              </div>
            )}

            {book.id && book.in_library && !book.available && book.current_loan?.borrower && (
              <div>
                <h2 className="text-xs sm:text-sm font-semibold text-gray-600 uppercase mb-1">
                  Checked out to
                </h2>
                <p className="text-gray-900 text-base sm:text-lg">
                  {isOwner || viewerRunsLibrary ? (
                    <Link
                      to={`/borrowers/${book.current_loan.borrower.id}`}
                      className="text-amber-800 underline hover:no-underline font-medium"
                    >
                      {book.current_loan.borrower.name}
                    </Link>
                  ) : myBorrowerId === book.current_loan.borrower.id ? (
                    "You"
                  ) : (
                    "Another member"
                  )}
                  <span className="text-gray-500 text-sm sm:text-base">
                    {" "}· due {new Date(book.current_loan.due_date).toLocaleDateString()}
                  </span>
                </p>
                {canReturn && (
                  <>
                    <button
                      onClick={handleReturn}
                      disabled={checkoutBusy}
                      className="mt-2 px-4 py-2 bg-white border border-gray-300 text-gray-700 rounded hover:bg-gray-50 text-sm font-medium disabled:opacity-50"
                    >
                      Mark returned
                    </button>
                    {checkoutError && <p className="text-sm text-red-700 mt-2">{checkoutError}</p>}
                  </>
                )}
              </div>
            )}

            {book.id && book.in_library && !book.available && !book.current_loan && isOwner && (
              <div>
                <h2 className="text-xs sm:text-sm font-semibold text-gray-600 uppercase mb-1">
                  Status
                </h2>
                <p className="text-gray-900 text-base sm:text-lg">
                  Marked as checked out, with no loan on record.
                </p>
                <button
                  onClick={handleMarkAvailable}
                  disabled={checkoutBusy}
                  className="mt-2 px-4 sm:px-6 py-2 sm:py-3 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 shadow text-sm sm:text-base font-medium disabled:opacity-50"
                >
                  Mark as available
                </button>
                {checkoutError && <p className="text-sm text-red-700 mt-2">{checkoutError}</p>}
              </div>
            )}

            {book.description && (
              <div>
                <h2 className="text-xs sm:text-sm font-semibold text-gray-600 uppercase mb-2">
                  Description
                </h2>
                <p className="text-gray-700 leading-relaxed text-sm sm:text-base">{book.description}</p>
              </div>
            )}
          </div>

          {/* Borrow request panel (members only; owners decide
              requests in the section further down this page) */}
          {book.id && !book.in_library && (
            <div className="mt-6 sm:mt-8 p-4 bg-gray-50 border border-gray-200 rounded">
              <p className="text-sm sm:text-base text-gray-700">
                This book is on a member's wish list. The library doesn't own a copy yet.
              </p>
            </div>
          )}

          {book.id && book.in_library && !isOwner && (
            <div className="mt-6 sm:mt-8 pt-4 sm:pt-6 border-t">
              {!currentUser ? (
                <p className="text-sm sm:text-base text-gray-500">Loading…</p>
              ) : !myBorrowerId ? (
                <p className="text-sm sm:text-base text-gray-600">
                  Your account isn't linked to a member record yet, so you can't request books.
                  You can ask to join from your Profile page, or use an invite link from the owner if you have one.
                </p>
              ) : myRequest?.status === "pending" ? (
                <div className="p-4 bg-amber-50 border border-amber-200 rounded">
                  <p className="font-semibold text-amber-900">Borrow request sent</p>
                  <p className="text-sm text-amber-800 mt-1">
                    The owner has been notified. Once they approve it, the book is officially checked out to you.
                  </p>
                  <button
                    onClick={() => handleCancelRequest(myRequest.id)}
                    className="mt-3 px-4 py-2 text-sm bg-white border border-amber-300 text-amber-900 rounded hover:bg-amber-100"
                  >
                    Cancel request
                  </button>
                </div>
              ) : myRequest?.status === "approved" ? (
                <div className="p-4 bg-green-50 border border-green-200 rounded">
                  <p className="font-semibold text-green-900">On loan to you</p>
                  <p className="text-sm text-green-800 mt-1">
                    Your request was approved and this book is checked out to you. You'll find it under your current loans.
                  </p>
                </div>
              ) : (
                <div>
                  {lastDeclined && (
                    <p className="text-sm text-red-700 mb-2">
                      Your last request for this book was declined. You can ask again.
                    </p>
                  )}
                  {!book.available && (
                    <p className="text-sm text-gray-600 mb-2">
                      This book is currently checked out. You can still request it, and the owner can lend it once it's back.
                    </p>
                  )}
                  <button
                    onClick={handleRequest}
                    disabled={requestBusy}
                    className="px-6 py-3 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 shadow text-sm sm:text-base font-medium disabled:opacity-50"
                  >
                    {requestBusy ? "Sending…" : "Request to Borrow"}
                  </button>
                  {requestError && <p className="text-sm text-red-700 mt-2">{requestError}</p>}
                  <p className="text-xs sm:text-sm text-gray-500 mt-2">
                    Requesting doesn't check the book out. The owner approves requests, and approval is what checks it out to you.
                  </p>
                </div>
              )}
            </div>
          )}

          {/* Pending requests for this book, decidable in place:
              approving checks the book out to the member on the
              spot, exactly as it does from the Requests page. */}
          {book.id && book.in_library && isOwner && book.pending_requests?.length > 0 && (
            <div className="mt-6 sm:mt-8 pt-4 sm:pt-6 border-t">
              <h2 className="text-lg font-bold mb-3">Requests for this book</h2>
              <div className="space-y-3">
                {book.pending_requests.map((request) => (
                  <div key={request.id} className="p-3 sm:p-4 bg-amber-50 border border-amber-200 rounded">
                    <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
                      <div>
                        <p className="text-sm sm:text-base text-amber-950">
                          <Link to={`/borrowers/${request.borrower.id}`} className="font-semibold hover:underline">
                            {request.borrower.name}
                          </Link>{" "}
                          asked to borrow this book
                        </p>
                        <p className="text-xs sm:text-sm text-amber-800 mt-0.5">{askedLabel(request.created_at)}</p>
                        {request.borrower.overdue_books_count > 0 && (
                          <p className="text-sm font-semibold text-red-700 mt-1">
                            ⚠ {request.borrower.name} has {request.borrower.overdue_books_count}{" "}
                            {request.borrower.overdue_books_count === 1 ? "book" : "books"} overdue right now. You can still lend to them.
                          </p>
                        )}
                        {!book.available && (
                          <p className="text-sm text-amber-800 mt-1">
                            This book is currently checked out, so it cannot be lent until it comes back.
                          </p>
                        )}
                      </div>
                      <div className="flex gap-2 flex-shrink-0">
                        <button
                          onClick={() => actOnPendingRequest(request.id, "approve")}
                          disabled={pendingBusy}
                          className="px-3 py-1.5 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 text-sm font-medium disabled:opacity-50"
                        >
                          Approve &amp; lend
                        </button>
                        <button
                          onClick={() => actOnPendingRequest(request.id, "decline")}
                          disabled={pendingBusy}
                          className="px-3 py-1.5 bg-white border border-amber-300 text-amber-900 rounded hover:bg-amber-100 text-sm font-medium disabled:opacity-50"
                        >
                          Decline
                        </button>
                      </div>
                    </div>
                  </div>
                ))}
              </div>
              {pendingError && <p className="text-sm text-red-700 mt-2">{pendingError}</p>}
            </div>
          )}

          {/* Owner lending panel, for available books. When the book
              is out, the return action lives with the Checked out
              to line above instead. */}
          {book.id && book.in_library && isOwner && book.available && (
            <div className="mt-6 sm:mt-8 pt-4 sm:pt-6 border-t">
              <h2 className="text-lg font-bold mb-3">Lend this book</h2>
              <div>
                  <div className="flex flex-col sm:flex-row gap-2">
                    <select
                      value={selectedMemberId}
                      onChange={(e) => setSelectedMemberId(e.target.value)}
                      className="flex-1 px-3 py-2 text-sm sm:text-base border border-gray-300 rounded"
                    >
                      <option value="">Choose a member…</option>
                      {members.map((m) => (
                        <option key={m.id} value={m.id}>
                          {m.name}{m.email ? ` (${m.email})` : ""}
                        </option>
                      ))}
                    </select>
                    <button
                      onClick={() => selectedMemberId && checkoutTo(Number(selectedMemberId))}
                      disabled={!selectedMemberId || checkoutBusy}
                      className="px-4 py-2 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 text-sm font-medium disabled:opacity-50"
                    >
                      Check out
                    </button>
                  </div>

                  {selectedMember?.overdue_books_count > 0 && (
                    <p className="text-sm font-semibold text-red-700 mt-3">
                      ⚠ {selectedMember.name} has {selectedMember.overdue_books_count} {selectedMember.overdue_books_count === 1 ? "book" : "books"} overdue right now. You can still lend to them.
                    </p>
                  )}

                  <div className="flex items-center gap-3 my-4">
                    <span className="flex-1 border-t" />
                    <span className="text-xs text-gray-500 uppercase">or someone new</span>
                    <span className="flex-1 border-t" />
                  </div>

                  <div className="flex flex-col sm:flex-row gap-2">
                    <input
                      value={quickName}
                      onChange={(e) => { setQuickName(e.target.value); setNameMatches(null); }}
                      placeholder="Name only, no account needed"
                      className="flex-1 px-3 py-2 text-sm sm:text-base border border-gray-300 rounded"
                    />
                    <button
                      onClick={handleQuickAdd}
                      disabled={!quickName.trim() || checkoutBusy}
                      className="px-4 py-2 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 text-sm font-medium disabled:opacity-50"
                    >
                      Quick add &amp; check out
                    </button>
                  </div>

                  {nameMatches && (
                    <div className="mt-3 p-3 bg-amber-50 border border-amber-200 rounded">
                      <p className="text-sm font-semibold text-amber-900">Wait, this name looks familiar</p>
                      {nameMatches.borrowers.map((b) => (
                        <div key={b.id} className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2 mt-2">
                          <p className="text-sm text-amber-900">
                            <span className="font-medium">{b.name}</span> is already a member{b.email ? ` (${b.email})` : ""}.
                          </p>
                          <button
                            onClick={() => checkoutTo(b.id)}
                            disabled={checkoutBusy}
                            className="px-3 py-1.5 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 text-sm font-medium disabled:opacity-50 whitespace-nowrap"
                          >
                            Lend to them instead
                          </button>
                        </div>
                      ))}
                      {nameMatches.accounts.map((u) => (
                        <p key={u.id} className="text-sm text-amber-900 mt-2">
                          <span className="font-medium">{u.name}</span> has an account ({u.email_address})
                          {u.member
                            ? " and is already a member."
                            : ", but is not a member yet. A name-only record will not connect to their account; the invite tools on the Members page link accounts properly."}
                        </p>
                      ))}
                      <div className="flex gap-2 mt-3">
                        <button
                          onClick={() => createAndCheckout(quickName.trim())}
                          disabled={checkoutBusy}
                          className="px-3 py-1.5 bg-white border border-amber-300 text-amber-900 rounded hover:bg-amber-100 text-sm font-medium disabled:opacity-50"
                        >
                          Add anyway &amp; check out
                        </button>
                        <button
                          onClick={() => setNameMatches(null)}
                          className="px-3 py-1.5 text-amber-900 text-sm hover:underline"
                        >
                          Cancel
                        </button>
                      </div>
                    </div>
                  )}

                  {checkoutError && <p className="text-sm text-red-700 mt-2">{checkoutError}</p>}
              </div>
            </div>
          )}

          {/* Recommend panel: any member can press this book on
              another member. It lands in their recommendations;
              accepting puts it on their to-be-read list. */}
          {book.id && currentUser && myBorrowerId && (
            <div className="mt-6 sm:mt-8 pt-4 sm:pt-6 border-t">
              <h2 className="text-lg font-bold mb-1">Recommend this book</h2>
              <p className="text-xs sm:text-sm text-gray-500 mb-3">
                Send it to another member. If they accept, it joins their to-be-read list.
              </p>
              <RecommendBookForm fixedBook={book} />
              {book.my_recommendations?.map((r) => (
                <p key={r.id} className="text-xs sm:text-sm text-gray-500 mt-2">
                  You recommended this to {r.recipient_name} ·{" "}
                  {r.status === "pending" ? "waiting for their answer" : "on their to-be-read list"}
                </p>
              ))}
            </div>
          )}

        </div>
      </div>

      {/* Friends who own this book: other copies of the same
          work, in libraries the viewer belongs to, each with
          its owner's name and whether that copy can be asked
          for. A row opens that copy's own page. */}
      {book.owner_copies?.length > 0 && (
        <div className="mt-8 pt-6 border-t">
          <h2 className="text-lg font-bold mb-1">Your friends who own this book</h2>
          <p className="text-xs sm:text-sm text-gray-500 mb-2">
            Other copies in libraries you belong to.
          </p>
          <div className="divide-y divide-gray-100">
            {book.owner_copies.map((copy) => {
              const pill =
                copy.status === "available"
                  ? "bg-green-100 text-green-900 border-green-900"
                  : copy.status === "borrowed"
                    ? "bg-red-100 text-red-900 border-red-900"
                    : "bg-gray-100 text-gray-700 border-gray-400";
              const inner = (
                <>
                  <div className="w-10 h-10 rounded-full bg-amber-100 border border-amber-900 text-amber-900 flex items-center justify-center font-bold flex-shrink-0">
                    {copy.owner_name?.charAt(0)?.toUpperCase() || "?"}
                  </div>
                  <div className="flex-1 min-w-0">
                    <p className="font-semibold text-gray-900 truncate">
                      {copy.owner_name}
                      {copy.current_copy && (
                        <span className="ml-2 px-2 py-0.5 bg-gray-100 text-gray-600 rounded-full text-xs font-medium border border-gray-300">
                          This copy
                        </span>
                      )}
                    </p>
                    <p className="text-xs sm:text-sm text-gray-500 truncate">
                      Owns a copy · {copy.library_name}
                    </p>
                  </div>
                  <span className={`px-2 sm:px-3 py-1 rounded-full text-xs sm:text-sm font-semibold border flex-shrink-0 ${pill}`}>
                    {copy.status_label}
                  </span>
                </>
              );
              return copy.current_copy ? (
                <div key={copy.book_id} className="flex items-center gap-3 py-3">
                  {inner}
                </div>
              ) : (
                <Link
                  key={copy.book_id}
                  to={`/books/${copy.book_id}`}
                  className="flex items-center gap-3 py-3 px-2 -mx-2 rounded hover:bg-amber-50"
                >
                  {inner}
                </Link>
              );
            })}
          </div>
        </div>
      )}

      {/* Lending activity: this copy's story, told relative to
          the viewer. Only its librarian and the borrowers in
          it ever receive any events. */}
      {book.lending_timeline?.length > 0 && (
        <div className="mt-8 pt-6 border-t">
          <h2 className="text-lg font-bold mb-4">Lending activity</h2>
          {book.current_loan?.can_mark_pickup && (
            <div className="mb-4 p-3 bg-amber-50 border border-amber-200 rounded flex flex-col sm:flex-row sm:items-center gap-2">
              <p className="text-sm text-amber-900 flex-1">
                Approved and checked out on paper, but not picked up yet.
              </p>
              <button
                onClick={handleMarkPickedUp}
                disabled={pickupBusy}
                className="px-4 py-2 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 text-sm font-medium disabled:opacity-50 whitespace-nowrap"
              >
                {pickupBusy ? "Saving…" : "Mark picked up"}
              </button>
            </div>
          )}
          {pickupError && <p className="text-sm text-red-700 mb-3">{pickupError}</p>}
          <div>
            {book.lending_timeline.map((event, index) => (
              <div key={index} className="flex gap-3">
                <div className="flex flex-col items-center">
                  <span
                    className={`w-3.5 h-3.5 rounded-full flex-shrink-0 mt-1 ${
                      event.kind === "due" ? "bg-gray-300" : "bg-amber-700"
                    }`}
                  />
                  {index < book.lending_timeline.length - 1 && (
                    <span className="flex-1 w-px bg-gray-200 mt-1" />
                  )}
                </div>
                <div className="pb-4">
                  <p className="text-xs sm:text-sm text-gray-500">
                    {new Date(event.at).toLocaleDateString(undefined, {
                      month: "short",
                      day: "numeric",
                      year: "numeric",
                    })}
                  </p>
                  <p className="text-sm sm:text-base text-gray-900">{event.label}</p>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}

function InfoField({ label, value }) {
  if (!value) return null;

  return (
    <div>
      <h2 className="text-xs sm:text-sm font-semibold text-gray-600 uppercase mb-1">
        {label}
      </h2>
      <p className="text-gray-900 text-base sm:text-lg">{value}</p>
    </div>
  );
}

export default ShowBook;
