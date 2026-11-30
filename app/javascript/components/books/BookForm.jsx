import React from "react";

function BookForm({ book, onChange }) {
  const handleChange = (field, value) => {
    onChange({ ...book, [field]: value });
  };

  return (
    <>
      <FormField label="Author:">
        <input
          type="text"
          value={book.author || ""}
          onChange={(e) => handleChange("author", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <FormField label="Edition (optional):">
        <input
          type="text"
          value={book.edition || ""}
          onChange={(e) => handleChange("edition", e.target.value)}
          placeholder="e.g. Penguin Classics, 2024 edition"
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <FormField label="Published Year:">
        <input
          type="text"
          value={book.published_year || ""}
          onChange={(e) => handleChange("published_year", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <FormField label="ISBN:">
        <input
          type="text"
          value={book.isbn || ""}
          onChange={(e) => handleChange("isbn", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <FormField label="Description:">
        <textarea
          value={book.description || ""}
          onChange={(e) => handleChange("description", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
          rows="4"
        />
      </FormField>

      <FormField label="Genre:">
        <input
          type="text"
          value={book.genre || ""}
          onChange={(e) => handleChange("genre", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <FormField label="Rating (1-5):">
        <input
          type="number"
          min="1"
          max="5"
          value={book.rating || ""}
          onChange={(e) => handleChange("rating", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <FormField label="Condition (optional):">
        <select
          value={book.condition || ""}
          onChange={(e) => handleChange("condition", e.target.value)}
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4 bg-white"
        >
          <option value="">Not noted</option>
          <option value="Like new">Like new</option>
          <option value="Good">Good</option>
          <option value="Well loved">Well loved</option>
          <option value="Fragile">Fragile</option>
        </select>
      </FormField>

      <FormField label="Condition note (optional):">
        <input
          type="text"
          value={book.condition_note || ""}
          onChange={(e) => handleChange("condition_note", e.target.value)}
          placeholder="e.g. loose spine, coffee stain on page 40"
          className="w-full p-2 text-sm sm:text-base border rounded mb-3 sm:mb-4"
        />
      </FormField>

      <div className="flex items-center mb-3 sm:mb-4">
        <label className="flex items-center cursor-pointer">
          <input
            type="checkbox"
            checked={book.available || false}
            onChange={(e) => handleChange("available", e.target.checked)}
            className="h-4 w-4 mr-2"
          />
          <span className="text-sm sm:text-base text-gray-700">Available</span>
        </label>
      </div>

      {book.cover_url && (
        <div className="mb-3 sm:mb-4">
          <p className="text-sm sm:text-base text-gray-700 mb-2">Cover:</p>
          <img
            src={book.cover_url}
            alt="Book cover"
            className="w-32 sm:w-40 rounded shadow"
          />
        </div>
      )}
    </>
  );
}

function FormField({ label, children }) {
  return (
    <>
      <label className="block text-xs sm:text-sm text-gray-700 mb-1">{label}</label>
      {children}
    </>
  );
}

export default BookForm;
