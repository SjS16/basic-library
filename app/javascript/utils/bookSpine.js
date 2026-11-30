// A book's spine, derived from the book itself: the title
// and author pick the colour, and the title's length sets
// the width, the way real shelves fill up. Shared by the
// My Shelves shelf view, the Nightstand's out-books strip,
// and the cover placeholder, so a book looks like itself
// everywhere it appears.
const SPINE_COLOURS = [
  "#7f1d1d", "#14532d", "#1e3a5f", "#713f12", "#581c87", "#134e4a",
  "#7c2d12", "#3f3f46", "#854d0e", "#831843", "#1e40af", "#365314"
];

export function spineFor(book) {
  const seed = `${book?.title || ""}|${book?.author || ""}`;
  let hash = 0;
  for (let i = 0; i < seed.length; i++) hash = (hash * 31 + seed.charCodeAt(i)) >>> 0;
  return {
    color: SPINE_COLOURS[hash % SPINE_COLOURS.length],
    width: 26 + (hash % 5) * 5,
    height: 148 + (hash % 4) * 14
  };
}

export function spineColour(book) {
  return spineFor(book).color;
}
