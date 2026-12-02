<%@ page pageEncoding="UTF-8" %>
<%-- Inclus statiquement (directive include) dans les vues patient : helpers + style --%>
<%!
    private static String h(Object o) {
        if (o == null) return "";
        String s = o.toString();
        StringBuilder sb = new StringBuilder(s.length());
        for (char c : s.toCharArray()) {
            switch (c) {
                case '<': sb.append("&lt;"); break;
                case '>': sb.append("&gt;"); break;
                case '&': sb.append("&amp;"); break;
                case '"': sb.append("&quot;"); break;
                case '\'': sb.append("&#39;"); break;
                default: sb.append(c);
            }
        }
        return sb.toString();
    }

    private static String fmtDate(java.util.Date d) {
        return d == null ? "" : new java.text.SimpleDateFormat("yyyy-MM-dd").format(d);
    }

    private static String fmtDateFr(java.util.Date d) {
        return d == null ? "" : new java.text.SimpleDateFormat("dd/MM/yyyy").format(d);
    }

    private static String sexeLabel(String s) {
        if ("M".equals(s)) return "Masculin";
        if ("F".equals(s)) return "Féminin";
        return "";
    }
%>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<style>
    :root { --bg:#f4f6f9; --card:#fff; --text:#1f2933; --muted:#6b7280; --primary:#2563eb; --danger:#dc2626; --border:#e5e7eb; }
    * { box-sizing: border-box; }
    body { margin:0; font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; background:var(--bg); color:var(--text); }
    header { background:var(--primary); color:#fff; padding:14px 24px; display:flex; gap:24px; align-items:center; }
    header a { color:#fff; text-decoration:none; font-weight:600; }
    main { max-width:1000px; margin:24px auto; padding:0 16px; }
    .card { background:var(--card); border:1px solid var(--border); border-radius:10px; padding:20px; }
    h1 { margin:0 0 16px; font-size:1.5rem; }
    table { width:100%; border-collapse:collapse; }
    th, td { text-align:left; padding:10px 8px; border-bottom:1px solid var(--border); }
    th { color:var(--muted); font-size:.85rem; text-transform:uppercase; }
    .btn { display:inline-block; padding:7px 14px; border-radius:6px; border:1px solid var(--border); background:#fff; color:var(--text); text-decoration:none; cursor:pointer; font-size:.9rem; }
    .btn-primary { background:var(--primary); color:#fff; border-color:var(--primary); }
    .btn-danger { background:var(--danger); color:#fff; border-color:var(--danger); }
    .actions { display:flex; gap:6px; flex-wrap:wrap; }
    .actions form { margin:0; }
    .alert { padding:10px 14px; border-radius:6px; margin-bottom:16px; }
    .alert-ok { background:#dcfce7; color:#166534; }
    .alert-err { background:#fee2e2; color:#991b1b; }
    .toolbar { display:flex; justify-content:space-between; gap:12px; margin-bottom:16px; flex-wrap:wrap; }
    .toolbar form { display:flex; gap:6px; }
    input[type=text], input[type=email], input[type=date], input[type=search], select { padding:8px 10px; border:1px solid var(--border); border-radius:6px; font-size:.95rem; width:100%; }
    .field { margin-bottom:14px; }
    .field label { display:block; font-weight:600; margin-bottom:4px; }
    .radio { display:flex; gap:18px; }
    .radio label { font-weight:normal; }
    .muted { color:var(--muted); }
    dl { display:grid; grid-template-columns: 180px 1fr; gap:10px; margin:0 0 20px; }
    dt { color:var(--muted); }
    dd { margin:0; font-weight:500; }
    .qrcode { text-align:center; margin:0 0 20px; }
    .qrcode img { width:180px; height:180px; border:1px solid var(--border); border-radius:8px; }
</style>
