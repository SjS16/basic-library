import React, { useState, useEffect } from "react";
import { Link } from "react-router-dom";
import BookCover from "./BookCover";
import MiniSpines from "./MiniSpines";

// The Social page: your own reading statistics up top, then
// what the friends you share shelves with have been adding,
// reading and reviewing, and the want-to-borrow lists on
// both sides of a lend. Everything here is drawn from the
// libraries you belong to; nothing reaches outside them.
function Social() {
  const [data, setData] = useState(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    fetch("/social.json")
      .then((res) => (res.ok ? res.json() : Promise.reject(new Error("social"))))
      .then(setData)
      .catch(() => setFailed(true));
  }, []);

  if (failed) {
    return (
      <div className="bg-white rounded-lg shadow p-12 text-center">
        <h1 className="text-2xl font-bold text-gray-900 mb-2">Social</h1>
        <p className="text-gray-600">The social page could not be loaded. Try again in a moment.</p>
      </div>
    );
  }
  if (!data) return <div className="text-center p-12">Loading...</div>;

  const stats = data.stats || {};
  const tiles = [
    { label: "Books read", value: stats.read_count ?? 0 },
    { label: "Reading now", value: stats.currently_reading_count ?? 0 },
    {
      label: "Borrowed",
      value: stats.borrowed_count ?? 0,
      sub: stats.currently_borrowed_count ? `${stats.currently_borrowed_count} still out` : null,
    },
    ...(stats.lent_count !== undefined
      ? [{
          label: "Lent",
          value: stats.lent_count,
          sub: stats.currently_lent_count ? `${stats.currently_lent_count} still out` : null,
        }]
      : []),
    {
      label: "On-time returns",
      value: stats.on_time_percentage === null || stats.on_time_percentage === undefined ? "—" : `${stats.on_time_percentage}%`,
    },
    {
      label: "Avg rating you give",
      value: stats.average_rating_given ? `${stats.average_rating_given} ★` : "—",
    },
  ];

  const network = data.network || {};
  const communityTiles = [
    { label: "Books in your network", value: network.total_books ?? 0 },
    { label: "Available to borrow", value: network.available_books ?? 0 },
    {
      label: "You've borrowed",
      value: stats.borrowed_count ?? 0,
      sub: stats.currently_borrowed_count ? `${stats.currently_borrowed_count} still out` : null,
    },
    ...(stats.lent_count !== undefined
      ? [{
          label: "You've lent",
          value: stats.lent_count,
          sub: stats.currently_lent_count ? `${stats.currently_lent_count} still out` : null,
        }]
      : []),
    { label: "Shared by your group", value: network.shared_loans ?? 0 },
  ];

  return (
    <div className="max-w-6xl mx-auto px-4 sm:px-6">
      <div className="mb-4 sm:mb-6">
        <h1 className="text-2xl sm:text-3xl lg:text-4xl font-serif font-bold text-amber-950">Social</h1>
        <p className="text-sm sm:text-base text-gray-600 mt-1">
          Your reading life, and what your friends have been reading, adding and wanting.
        </p>
      </div>

      {/* Your statistics */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3 mb-4 sm:mb-6">
        {tiles.map((tile) => (
          <div key={tile.label} className="bg-white rounded-lg shadow p-4 text-center">
            <p className="text-2xl sm:text-3xl font-bold text-amber-950">{tile.value}</p>
            <p className="text-xs sm:text-sm text-gray-600 mt-1">{tile.label}</p>
            {tile.sub && <p className="text-xs text-gray-400 mt-0.5">{tile.sub}</p>}
          </div>
        ))}
      </div>

      {/* Community dashboard */}
      {data.network && (
        <div className="bg-white rounded-lg shadow p-4 sm:p-6 mb-4 sm:mb-6">
          <h2 className="text-xl sm:text-2xl font-bold mb-3">Your community</h2>
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-3 text-center">
            {communityTiles.map((tile) => (
              <div key={tile.label} className="bg-amber-50 border border-amber-100 rounded-lg p-3">
                <p className="text-2xl sm:text-3xl font-bold text-amber-950">{tile.value}</p>
                <p className="text-xs sm:text-sm text-gray-600 mt-1">{tile.label}</p>
                {tile.sub && <p className="text-xs text-gray-400 mt-0.5">{tile.sub}</p>}
              </div>
            ))}
          </div>
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4 sm:gap-6 items-start">
        <div className="lg:col-span-2 space-y-4 sm:space-y-6 min-w-0">
          {/* Recommendations waiting on you */}
          {data.recommendations?.length > 0 && (
            <Section title="💌 Recommended to you">
              <div className="divide-y divide-gray-100">
                {data.recommendations.map((r) => (
                  <div key={r.id} className="py-3">
                    <p className="font-semibold text-gray-900">
                      {r.book.in_library ? (
                        <Link to={`/books/${r.book.id}`} className="hover:text-amber-800 hover:underline">
                          {r.book.title}
                        </Link>
                      ) : (
                        r.book.title
                      )}
                    </p>
                    <p className="text-sm text-gray-600">
                      {r.book.author} · from {r.recommender_name}
                    </p>
                    {r.note && <p className="text-sm text-gray-700 italic mt-1">“{r.note}”</p>}
                  </div>
                ))}
              </div>
              <Link to="/my-books" className="inline-block mt-3 text-sm font-medium text-amber-800 hover:underline">
                Decide on My Nightstand →
              </Link>
            </Section>
          )}

          {/* Recently added by friends */}
          <Section title="Recently added">
            {data.recently_added.length === 0 ? (
              <Empty text="No new books from your friends lately. When a library you belong to adds one, it shows up here." />
            ) : (
              <div className="divide-y divide-gray-100">
                {data.recently_added.map((book) => (
                  <div key={book.id} className="flex items-center gap-3 py-3">
                    <BookCover book={book} />
                    <div className="flex-1 min-w-0">
                      <Link to={`/books/${book.id}`} className="font-semibold text-gray-900 hover:text-amber-800 hover:underline block truncate">
                        {book.title}
                      </Link>
                      <p className="text-xs sm:text-sm text-gray-500 truncate">
                        Added by {book.owner_name} · {book.library_name} · {shortDate(book.created_at)}
                      </p>
                    </div>
                    <Availability available={book.available} />
                  </div>
                ))}
              </div>
            )}
          </Section>

          {/* Friend activity */}
          <Section title="Friend activity">
            {data.friend_activity.length === 0 ? (
              <Empty text="No reading activity from friends yet. When someone in a shared library starts or finishes a book, it lands here." />
            ) : (
              <div className="divide-y divide-gray-100">
                {data.friend_activity.map((item) => (
                  <div key={item.id} className="flex items-center gap-3 py-3">
                    <Initial name={item.member_name} />
                    <BookCover book={item.book} className="w-8 h-11" />
                    <div className="flex-1 min-w-0">
                      <p className="text-sm sm:text-base text-gray-900">
                        <span className="font-semibold">{item.member_name}</span> {item.action}{" "}
                        <Link to={`/books/${item.book.id}`} className="font-semibold text-amber-800 hover:underline">
                          {item.book.title}
                        </Link>
                      </p>
                      <p className="text-xs sm:text-sm text-gray-500">
                        {item.library_name} · {shortDate(item.at)}
                      </p>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </Section>

          {/* Reviews */}
          <Section title="What friends thought">
            {data.reviews.length === 0 ? (
              <Empty text="No ratings or notes from friends yet. When someone rates a book or writes down their thoughts, you can read them here before borrowing." />
            ) : (
              <div className="divide-y divide-gray-100">
                {data.reviews.map((review) => (
                  <div key={review.id} className="py-3">
                    <div className="flex items-center gap-3">
                      <Initial name={review.member_name} />
                      <BookCover book={review.book} className="w-8 h-11" />
                      <div className="flex-1 min-w-0">
                        <p className="text-sm sm:text-base text-gray-900">
                          <span className="font-semibold">{review.member_name}</span> on{" "}
                          <Link to={`/books/${review.book.id}`} className="font-semibold text-amber-800 hover:underline">
                            {review.book.title}
                          </Link>
                        </p>
                        <p className="text-xs sm:text-sm text-gray-500">
                          {review.library_name} · {shortDate(review.at)}
                        </p>
                      </div>
                      {review.rating && (
                        <span className="text-amber-700 text-sm sm:text-base flex-shrink-0">
                          {"★".repeat(review.rating)}{"☆".repeat(5 - review.rating)}
                        </span>
                      )}
                    </div>
                    {review.notes && (
                      <p className="text-sm text-gray-700 italic mt-2 ml-13 sm:ml-14 break-words">“{review.notes}”</p>
                    )}
                  </div>
                ))}
              </div>
            )}
          </Section>
        </div>

        {/* Want to borrow, both directions */}
        <div className="space-y-4 sm:space-y-6 min-w-0">
          <Section title="Your TBR">
            {data.your_wants.length === 0 ? (
              <Empty text="Nothing on your want list is sitting on a shelf right now. Books you want that a friend owns will gather here." />
            ) : (
              <div className="divide-y divide-gray-100">
                {data.your_wants.map((want) => (
                  <div key={want.status_id} className="py-3 flex gap-3">
                    <BookCover book={want} />
                    <div className="flex-1 min-w-0">
                      <Link to={`/books/${want.copy_book_id}`} className="font-semibold text-gray-900 hover:text-amber-800 hover:underline block truncate">
                        {want.title}
                      </Link>
                      <p className="text-xs sm:text-sm text-gray-500">
                        {want.author} · {want.library_name}
                      </p>
                      <div className="mt-1.5">
                        <Availability available={want.available} />
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </Section>

          {data.friends_wants.length > 0 && (
            <Section title="Friends want your books">
              <div className="divide-y divide-gray-100">
                {data.friends_wants.map((want) => (
                  <div key={want.status_id} className="py-3 flex gap-3">
                    <BookCover book={want} />
                    <div className="flex-1 min-w-0">
                      <p className="text-sm sm:text-base text-gray-900">
                        <span className="font-semibold">{want.member_name}</span> wants
                      </p>
                      <Link to={`/books/${want.copy_book_id}`} className="font-semibold text-gray-900 hover:text-amber-800 hover:underline block truncate">
                        {want.title}
                      </Link>
                      <div className="mt-1.5">
                        <Availability available={want.available} />
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            </Section>
          )}
        </div>
      </div>
    </div>
  );
}

function Section({ title, children }) {
  return (
    <div className="bg-white rounded-lg shadow p-4 sm:p-6">
      <h2 className="text-xl sm:text-2xl font-bold mb-2">{title}</h2>
      {children}
    </div>
  );
}

function Empty({ text }) {
  return (
    <div className="py-6">
      <MiniSpines />
      <p className="text-sm sm:text-base text-gray-500 text-center">{text}</p>
    </div>
  );
}

function Initial({ name }) {
  return (
    <div className="w-10 h-10 rounded-full bg-amber-100 border border-amber-900 text-amber-900 flex items-center justify-center font-bold flex-shrink-0">
      {name?.charAt(0)?.toUpperCase() || "?"}
    </div>
  );
}

function Availability({ available }) {
  return (
    <span
      className={`px-2 py-1 rounded text-xs font-medium border flex-shrink-0 ${
        available
          ? "bg-green-100 text-green-900 border-green-900"
          : "bg-red-100 text-red-900 border-red-900"
      }`}
    >
      {available ? "Available" : "Checked out"}
    </span>
  );
}

function shortDate(value) {
  if (!value) return "";
  return new Date(value).toLocaleDateString(undefined, { month: "short", day: "numeric" });
}

export default Social;
