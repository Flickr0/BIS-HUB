import { useEffect, useState } from "react";
import { getOrders, exportOrders } from "../api/orders";

export default function Orders() {
  const [orders, setOrders] = useState([]);
  const [loading, setLoading] = useState(true);

  const loadOrders = async () => {
    setLoading(true);
    try {
      const res = await getOrders();
      setOrders(Array.isArray(res.data) ? res.data : []);
    } catch (e) {
      console.error("ORDERS ERROR:", e);
      setOrders([]);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadOrders();
  }, []);

  const exportExcel = async () => {
    const res = await exportOrders();
    const blob = new Blob([res.data], {
      type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    });
    const url = window.URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = "note_orders.xlsx";
    a.click();
    window.URL.revokeObjectURL(url);
  };

  if (loading) return <div className="loading-card">Loading orders...</div>;

  return (
    <div className="page-wrap">
      <section className="page-header">
        <div>
          <h1 className="page-title">Orders</h1>
          <p className="page-subtitle">Track submitted note orders and export reports.</p>
        </div>
        <button onClick={exportExcel} className="btn-primary">
          Export Excel
        </button>
      </section>

      <div className="table-shell">
        <table className="table-modern">
          <thead>
            <tr>
              <th>ID</th>
              <th>User</th>
              <th>Note</th>
              <th>Price</th>
              <th>Phone</th>
              <th>Seat</th>
              <th>Date</th>
            </tr>
          </thead>
          <tbody>
            {orders.map((o) => (
              <tr key={o.id}>
                <td>{o.id}</td>
                <td className="font-semibold text-slate-800">{o.user_name}</td>
                <td>{o.subject}</td>
                <td>{o.price}</td>
                <td>{o.phone}</td>
                <td>{o.seat_number}</td>
                <td>{o.created_at}</td>
              </tr>
            ))}

            {orders.length === 0 && (
              <tr>
                <td colSpan="7" className="px-4 py-8 text-center text-slate-500">
                  No orders found
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
