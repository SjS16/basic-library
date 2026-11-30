import React from "react";
import { Routes, Route, Navigate, useParams } from "react-router-dom";
import "./stylesheets/application.tailwind.css";
import NavBar from "./components/NavBar";
import NotificationsBanner from "./components/NotificationsBanner";
import Home from "./components/Home";
import ShowBook from "./components/books/ShowBook";
import EditBook from "./components/books/EditBook";
import ImportBooks from "./components/books/ImportBooks";
import EnrichBooks from "./components/books/EnrichBooks";
import BorrowersList from "./components/borrowers/BorrowersList";
import ShowBorrower from "./components/borrowers/ShowBorrower";
import EditBorrower from "./components/borrowers/EditBorrower";
import Profile from "./components/Profile";
import RequestsPage from "./components/RequestsPage";
import Shelves from "./components/Shelves";
import ManageLibrary from "./components/ManageLibrary";
import Librarians from "./components/Librarians";
import MyBooks from "./components/MyBooks";
import Social from "./components/Social";
import { useCurrentUser } from "./hooks/useCurrentUser";

// Renders children only for the library owner; everyone else goes home.
// (The server enforces this too; this just keeps the UI honest.)
function OwnerOnly({ children }) {
  const currentUser = useCurrentUser();
  if (!currentUser) return null;
  return currentUser.current_library_owner ? children : <Navigate to="/" replace />;
}

// Renders children only for the app owner (the account flag):
// the Librarians page looks across every library, which no
// single library's owner may do.
function AppOwnerOnly({ children }) {
  const currentUser = useCurrentUser();
  if (!currentUser) return null;
  return currentUser.owner ? children : <Navigate to="/" replace />;
}

// A member's own borrower page is their My Nightstand page now; the
// /borrowers/:id view is the owner's lens on a member.
function BorrowerPage({ children }) {
  const currentUser = useCurrentUser();
  const { id } = useParams();
  if (!currentUser) return null;
  if (currentUser.borrower_id === Number(id)) {
    return <Navigate to="/my-books" replace />;
  }
  return currentUser.current_library_owner ? children : <Navigate to="/" replace />;
}

// My Nightstand is for members (accounts linked to a member record).
function MemberOnly({ children }) {
  const currentUser = useCurrentUser();
  if (!currentUser) return null;
  return currentUser.borrower_id ? children : <Navigate to="/" replace />;
}

function App() {
  return (
    <div className="min-h-screen bg-amber-50" style={{backgroundImage: "url('data:image/svg+xml,%3Csvg width=\"60\" height=\"60\" viewBox=\"0 0 60 60\" xmlns=\"http://www.w3.org/2000/svg\"%3E%3Cg fill=\"none\" fill-rule=\"evenodd\"%3E%3Cg fill=\"%23000000\" fill-opacity=\"0.04\"%3E%3Cpath d=\"M36 34v-4h-2v4h-4v2h4v4h2v-4h4v-2h-4zm0-30V0h-2v4h-4v2h4v4h2V6h4V4h-4zM6 34v-4H4v4H0v2h4v4h2v-4h4v-2H6zM6 4V0H4v4H0v2h4v4h2V6h4V4H6z\"/%3E%3C/g%3E%3C/g%3E%3C/svg%3E')"}}>
      <NavBar />
      <main className="pt-20 sm:pt-26 pb-8 sm:pb-12 max-w-7xl mx-auto px-4 sm:px-6">
        <NotificationsBanner />
        <Routes>
          <Route path="/" element={<Home />} />
          {/* The old Catalogue page is retired: My Shelves is
              the browse view now. Old /books links and
              bookmarks land there instead. */}
          <Route path="/books" element={<Navigate to="/shelves" replace />} />
          <Route path="/books/:id" element={<ShowBook />} />
          <Route path="/books/:id/edit" element={<OwnerOnly><EditBook /></OwnerOnly>} />
          <Route path="/books/new" element={<OwnerOnly><EditBook /></OwnerOnly>} />
          <Route path="/books/import" element={<OwnerOnly><ImportBooks /></OwnerOnly>} />
          <Route path="/books/enrich" element={<OwnerOnly><EnrichBooks /></OwnerOnly>} />

          <Route path="/borrowers" element={<OwnerOnly><BorrowersList /></OwnerOnly>} />
          <Route path="/borrowers/:id" element={<BorrowerPage><ShowBorrower /></BorrowerPage>} />
          <Route path="/borrowers/:id/edit" element={<OwnerOnly><EditBorrower /></OwnerOnly>} />
          <Route path="/borrowers/new" element={<OwnerOnly><EditBorrower /></OwnerOnly>} />

          <Route path="/profile" element={<Profile />} />
          <Route path="/requests" element={<RequestsPage />} />
          <Route path="/shelves" element={<Shelves />} />
          <Route path="/manage" element={<OwnerOnly><ManageLibrary /></OwnerOnly>} />
          <Route path="/librarians" element={<AppOwnerOnly><Librarians /></AppOwnerOnly>} />
          <Route path="/my-books" element={<MemberOnly><MyBooks /></MemberOnly>} />
          <Route path="/social" element={<Social />} />
        </Routes>
      </main>
    </div>
  );
}

export default App;
