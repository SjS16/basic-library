import React from "react";

// A tiny bookshelf for empty states: four spines on a
// board, in the shelf palette. Purely decorative; an empty
// shelf should still look like a shelf.
function MiniSpines() {
  const spines = [
    { color: "#7f1d1d", width: 14, height: 44 },
    { color: "#14532d", width: 11, height: 52 },
    { color: "#1e3a5f", width: 16, height: 40 },
    { color: "#854d0e", width: 10, height: 48 }
  ];
  return (
    <div className="flex items-end justify-center gap-[3px] border-b-[5px] border-[#8a6b45] w-28 mx-auto mb-4" aria-hidden="true">
      {spines.map((spine, index) => (
        <div
          key={index}
          className="rounded-t-sm"
          style={{ backgroundColor: spine.color, width: spine.width, height: spine.height }}
        />
      ))}
    </div>
  );
}

export default MiniSpines;
