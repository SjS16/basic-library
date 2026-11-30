import React, { useState, useEffect } from "react";
import { getAuthHeaders } from "../utils/csrf";

// Librarians: the app owner's view across every library in
// the app. One card per library with its librarian, how many
// books it holds and how many members it has. This is also
// where she invites new librarians (only she can) and sets
// each library's caps. App-owner only: the route is guarded
// in App.jsx and the controller checks the owner flag too.
function formatDate(value) {
  if (!value) return "";
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? "" : d.toLocaleDateString();
}

export default function Librarians() {
  const [libraries, setLibraries] = useState([]);
  const [peopleCount, setPeopleCount] = useState(0);
  const [loaded, setLoaded] = useState(false);
  const [invites, setInvites] = useState([]);
  const [inviteEmail, setInviteEmail] = useState("");
  const [inviteMessage, setInviteMessage] = useState(null);
  const [caps, setCaps] = useState({});
  const [capMessage, setCapMessage] = useState(null);
  const [myLibraryId, setMyLibraryId] = useState(null);

  const fetchLibraries = () => {
    fetch("/librarians.json")
      .then((res) => (res.ok ? res.json() : { libraries: [] }))
      .then((data) => {
        const list = data.libraries || [];
        setLibraries(list);
        setPeopleCount(data.people_count || 0);
        setCaps(
          Object.fromEntries(
            list.map((l) => [
              l.id,
              {
                max_books: l.max_books ?? "",
                max_members: l.max_members ?? "",
              },
            ])
          )
        );
      })
      .catch(() => {})
      .finally(() => setLoaded(true));
  };

  const fetchInvites = () => {
    fetch("/owner_invites.json")
      .then((res) => (res.ok ? res.json() : { owner_invites: [] }))
      .then((data) => setInvites(data.owner_invites || []))
      .catch(() => {});
  };

  useEffect(() => {
    fetchLibraries();
    fetchInvites();
    // Her own library's card carries no limits or suspend
    // controls: those levers are for other people's libraries.
    fetch("/me.json")
      .then((res) => (res.ok ? res.json() : {}))
      .then((data) => setMyLibraryId(data.owned_library_id || null))
      .catch(() => {});
  }, []);

  const sendInvite = async () => {
    if (!inviteEmail.trim()) return;
    setInviteMessage(null);
    try {
      const res = await fetch("/owner_invites.json", {
        method: "POST",
        headers: getAuthHeaders(),
        body: JSON.stringify({ email: inviteEmail.trim() }),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        setInviteMessage({ type: "success", text: `Invite sent to ${inviteEmail.trim()}. It will be waiting in their Profile.` });
        setInviteEmail("");
        fetchInvites();
      } else {
        setInviteMessage({ type: "error", text: data.error || "Could not send the invite." });
      }
    } catch (err) {
      setInviteMessage({ type: "error", text: "Could not send the invite." });
    }
  };

  const revokeInvite = async (id) => {
    try {
      const res = await fetch(`/owner_invites/${id}/revoke.json`, {
        method: "POST",
        headers: getAuthHeaders(),
      });
      if (res.ok) fetchInvites();
    } catch (err) {}
  };

  const saveCaps = async (library) => {
    const draft = caps[library.id] || {};
    setCapMessage(null);
    try {
      const res = await fetch(`/librarians/${library.id}.json`, {
        method: "PUT",
        headers: getAuthHeaders(),
        body: JSON.stringify({
          book_library: {
            max_books: draft.max_books === "" ? null : Number(draft.max_books),
            max_members: draft.max_members === "" ? null : Number(draft.max_members),
          },
        }),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        setCapMessage({ type: "success", text: `Limits saved for ${library.name}.` });
        fetchLibraries();
      } else {
        setCapMessage({ type: "error", text: data.error || "Could not save the limits." });
      }
    } catch (err) {
      setCapMessage({ type: "error", text: "Could not save the limits." });
    }
  };

  const toggleSuspend = async (library) => {
    if (!library.suspended && !window.confirm(`Suspend ${library.name}? It will vanish from its members' shelves, and its librarian won't be able to manage it. Nothing is deleted, and you can undo this here.`)) return;
    setCapMessage(null);
    try {
      const res = await fetch(`/librarians/${library.id}/${library.suspended ? "unsuspend" : "suspend"}.json`, {
        method: "POST",
        headers: getAuthHeaders(),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        setCapMessage({ type: "success", text: library.suspended ? `${library.name} is back.` : `${library.name} is suspended.` });
        fetchLibraries();
      } else {
        setCapMessage({ type: "error", text: data.error || "Could not change that library." });
      }
    } catch (err) {
      setCapMessage({ type: "error", text: "Could not change that library." });
    }
  };

  const totalBooks = libraries.reduce((sum, l) => sum + (l.books_count || 0), 0);
  const totalMembers = libraries.reduce((sum, l) => sum + (l.members_count || 0), 0);
  const pendingInvites = invites.filter((i) => i.status === "pending");

  return (
    <div className="max-w-6xl mx-auto">
      <div className="mb-6">
        <h1 className="text-3xl sm:text-4xl font-bold text-amber-950">Librarians</h1>
        <p className="text-gray-600 mt-1">
          Every library in the app, who runs it, and how big it has grown. Only you see this page.
        </p>
      </div>

      <div className="bg-white rounded shadow p-6 mb-6">
        <h2 className="text-xl font-bold mb-2">Invite a librarian</h2>
        <p className="text-sm text-gray-600 mb-4">
          Only you can do this. The invite goes to an existing account, by email; when they
          accept, their own library is created with them as its librarian. It waits in their
          Profile until then.
        </p>
        <div className="flex flex-col sm:flex-row gap-2">
          <input
            type="email"
            value={inviteEmail}
            onChange={(e) => setInviteEmail(e.target.value)}
            placeholder="Their account email"
            className="flex-1 px-3 py-2 border border-gray-300 rounded"
          />
          <button
            onClick={sendInvite}
            disabled={!inviteEmail.trim()}
            className="px-4 py-2 bg-amber-800 text-amber-50 rounded hover:bg-amber-900 font-medium disabled:opacity-50"
          >
            Send invite
          </button>
        </div>
        {inviteMessage && (
          <p className={`text-sm mt-2 ${inviteMessage.type === "error" ? "text-red-700" : "text-green-700"}`}>
            {inviteMessage.text}
          </p>
        )}
        {pendingInvites.length > 0 && (
          <ul className="mt-4 space-y-2">
            {pendingInvites.map((invite) => (
              <li key={invite.id} className="flex items-center justify-between gap-2 text-sm bg-amber-50 border border-amber-200 rounded px-3 py-2">
                <span>
                  Waiting on {invite.user?.name || invite.user?.email_address}
                  {invite.user?.email_address && <span className="text-gray-500"> · {invite.user.email_address}</span>}
                </span>
                <button onClick={() => revokeInvite(invite.id)} className="text-red-700 hover:underline font-medium">
                  Revoke
                </button>
              </li>
            ))}
          </ul>
        )}
      </div>

      {loaded && (
        <>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 sm:gap-4 mb-6">
            <div className="bg-white rounded shadow p-4 text-center">
              <div className="text-3xl font-bold text-amber-950">{libraries.length}</div>
              <div className="text-xs sm:text-sm text-gray-500">{libraries.length === 1 ? "library" : "libraries"}</div>
            </div>
            <div className="bg-white rounded shadow p-4 text-center">
              <div className="text-3xl font-bold text-amber-950">{totalBooks}</div>
              <div className="text-xs sm:text-sm text-gray-500">books in all</div>
            </div>
            <div className="bg-white rounded shadow p-4 text-center">
              <div className="text-3xl font-bold text-amber-950">{peopleCount}</div>
              <div className="text-xs sm:text-sm text-gray-500">{peopleCount === 1 ? "person" : "people"}</div>
            </div>
            <div className="bg-white rounded shadow p-4 text-center">
              <div className="text-3xl font-bold text-amber-950">{totalMembers}</div>
              <div className="text-xs sm:text-sm text-gray-500">memberships in all</div>
            </div>
          </div>

          {capMessage && (
            <p className={`text-sm mb-4 ${capMessage.type === "error" ? "text-red-700" : "text-green-700"}`}>
              {capMessage.text}
            </p>
          )}

          {libraries.length === 0 ? (
            <div className="bg-white rounded shadow p-8 text-center text-gray-500">
              No libraries yet.
            </div>
          ) : (
            <div className="space-y-4">
              {libraries.map((library) => {
                const draft = caps[library.id] || { max_books: "", max_members: "" };
                return (
                  <div key={library.id} className={`bg-white rounded shadow p-5 ${library.suspended ? "opacity-75" : ""}`}>
                    <div className="flex flex-wrap items-baseline justify-between gap-2">
                      <h2 className="text-xl font-bold text-amber-950 flex items-center gap-2">
                        {library.name}
                        {library.suspended && (
                          <span className="px-2 py-0.5 rounded-full text-xs font-bold bg-red-100 text-red-800">Suspended</span>
                        )}
                      </h2>
                      <span className="text-sm text-gray-500">Opened {formatDate(library.created_at)}</span>
                    </div>
                    <p className="text-sm text-gray-600 mt-0.5">
                      {library.owner_name || "No librarian"}
                      {library.owner_email && <span className="text-gray-400"> · {library.owner_email}</span>}
                    </p>
                    <div className="grid grid-cols-3 gap-3 mt-4 text-center">
                      <div>
                        <div className="text-2xl font-bold text-amber-950">
                          {library.books_count}
                          {library.max_books != null && <span className="text-base text-gray-400 font-normal"> / {library.max_books}</span>}
                        </div>
                        <div className="text-xs text-gray-500">books</div>
                      </div>
                      <div>
                        <div className="text-2xl font-bold text-amber-950">{library.available_count}</div>
                        <div className="text-xs text-gray-500">available</div>
                      </div>
                      <div>
                        <div className="text-2xl font-bold text-amber-950">
                          {library.members_count}
                          {library.max_members != null && <span className="text-base text-gray-400 font-normal"> / {library.max_members}</span>}
                        </div>
                        <div className="text-xs text-gray-500">members</div>
                      </div>
                    </div>
                    {library.id !== myLibraryId && (
                    <div className="flex flex-wrap items-end gap-2 mt-4 pt-4 border-t border-gray-100">
                      <label className="text-xs text-gray-500">
                        Max books
                        <input
                          type="number"
                          min="1"
                          value={draft.max_books}
                          onChange={(e) => setCaps({ ...caps, [library.id]: { ...draft, max_books: e.target.value } })}
                          placeholder="No limit"
                          className="block mt-1 w-28 px-2 py-1.5 border border-gray-300 rounded text-sm text-gray-800"
                        />
                      </label>
                      <label className="text-xs text-gray-500">
                        Max members
                        <input
                          type="number"
                          min="1"
                          value={draft.max_members}
                          onChange={(e) => setCaps({ ...caps, [library.id]: { ...draft, max_members: e.target.value } })}
                          placeholder="No limit"
                          className="block mt-1 w-28 px-2 py-1.5 border border-gray-300 rounded text-sm text-gray-800"
                        />
                      </label>
                      <button
                        onClick={() => saveCaps(library)}
                        className="px-3 py-1.5 bg-white border border-amber-800 text-amber-900 rounded hover:bg-amber-50 text-sm font-medium"
                      >
                        Save limits
                      </button>
                      <button
                        onClick={() => toggleSuspend(library)}
                        className={`px-3 py-1.5 rounded text-sm font-medium ${library.suspended ? "bg-green-700 text-white hover:bg-green-800" : "bg-white border border-red-300 text-red-700 hover:bg-red-50"}`}
                      >
                        {library.suspended ? "Unsuspend" : "Suspend library"}
                      </button>
                    </div>
                    )}
                  </div>
                );
              })}
            </div>
          )}
        </>
      )}
    </div>
  );
}
