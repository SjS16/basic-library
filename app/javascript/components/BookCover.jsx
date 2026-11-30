import React from "react";
import { spineColour } from "../utils/bookSpine";

// A book's cover, or the next best thing: a small spine-
// coloured placeholder carrying the title's first letter,
// so a book without a cover image still looks like a book
// and looks like itself (the colour is the same one its
// spine wears on the shelf view).
function BookCover({ book, className = "w-10 h-14" }) {
  if (book?.cover_url) {
    return (
      <img
        src={book.cover_url}
        alt=""
        className={`${className} object-cover rounded shadow-sm flex-shrink-0`}
        loading="lazy"
      />
    );
  }
  const letter = (book?.title || "?").trim().charAt(0).toUpperCase() || "?";
  return (
    <div
      className={`${className} rounded shadow-sm flex-shrink-0 flex items-center justify-center`}
      style={{ backgroundColor: spineColour(book) }}
      aria-hidden="true"
    >
      <span className="font-serif font-bold text-amber-50 text-lg">{letter}</span>
    </div>
  );
}

export default BookCover;
