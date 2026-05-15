import Sidebar from "./Sidebar";
import Topbar from "./Topbar";

export default function Layout({ children }) {
  return (
    <div className="app-shell lg:flex">
      <Sidebar />
      <div className="flex-1">
        <Topbar />
        <main className="mx-auto w-full max-w-[1400px] p-4 md:p-6 lg:p-8">
          {children}
        </main>
      </div>
    </div>
  );
}
