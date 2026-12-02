<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="java.util.List" %>
<%@ page import="model.Patient" %>
<%
    List<Patient> patients = (List<Patient>) request.getAttribute("patients");
    Integer total = (Integer) request.getAttribute("total");
    String q = (String) request.getAttribute("q");
    String message = (String) request.getAttribute("message");
    String erreur = (String) request.getAttribute("erreur");
    String ctxPath = request.getContextPath();
%>
<!DOCTYPE html>
<html lang="fr">
<head>
    <%@ include file="../inc/patient-header.jsp" %>
    <title>Patients</title>
</head>
<body>
<header>
    <a href="<%= ctxPath %>/">Accueil</a>
    <a href="<%= ctxPath %>/patients">Patients</a>
    <a href="<%= ctxPath %>/api/patients">API JSON</a>
</header>
<main>
    <div class="card">
        <h1>Patients <span class="muted">(<%= total == null ? 0 : total %>)</span></h1>

        <% if (message != null) { %><div class="alert alert-ok"><%= h(message) %></div><% } %>
        <% if (erreur != null) { %><div class="alert alert-err"><%= h(erreur) %></div><% } %>

        <div class="toolbar">
            <form action="<%= ctxPath %>/patients" method="get">
                <input type="search" name="q" value="<%= h(q) %>" placeholder="Rechercher par nom ou prénom">
                <button class="btn" type="submit">Rechercher</button>
            </form>
            <a class="btn btn-primary" href="<%= ctxPath %>/patient-form">+ Nouveau patient</a>
        </div>

        <table>
            <tr>
                <%-- <th>ID</th> --%>
                <th>Nom</th>
                <th>Prénom</th>
                <th>Naissance</th>
                <th>Sexe</th>
                <th>Email</th>
                <th>Actions</th>
            </tr>
            <% if (patients == null || patients.isEmpty()) { %>
            <tr><td colspan="7" class="muted">Aucun patient.</td></tr>
            <% } else { for (Patient p : patients) { %>
            <tr>
                <%-- <td><%= p.getId() %></td> --%>
                <td><%= h(p.getNom()) %></td>
                <td><%= h(p.getPrenom()) %></td>
                <td><%= fmtDateFr(p.getDateNaissance()) %></td>
                <td><%= h(p.getSexe()) %></td>
                <td><%= h(p.getEmail()) %></td>
                <td class="actions">
                    <a class="btn" href="<%= ctxPath %>/patient-fiche?id=<%= p.getId() %>">Voir</a>
                    <a class="btn" href="<%= ctxPath %>/patient-form?id=<%= p.getId() %>">Modifier</a>
                    <form action="<%= ctxPath %>/patient-delete" method="post"
                          onsubmit="return confirm('Supprimer le patient <%= h(p.getNom()) %> <%= h(p.getPrenom()) %> ?');">
                        <input type="hidden" name="id" value="<%= p.getId() %>">
                        <button class="btn btn-danger" type="submit">Supprimer</button>
                    </form>
                </td>
            </tr>
            <% } } %>
        </table>
    </div>
</main>
</body>
</html>
