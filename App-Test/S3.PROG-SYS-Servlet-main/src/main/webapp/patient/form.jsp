<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="model.Patient" %>
<%
    Patient patient = (Patient) request.getAttribute("patient");
    if (patient == null) patient = new Patient();
    String erreur = (String) request.getAttribute("erreur");
    boolean edition = patient.getId() != null;
    String ctxPath = request.getContextPath();
%>
<!DOCTYPE html>
<html lang="fr">
<head>
    <%@ include file="../inc/patient-header.jsp" %>
    <title><%= edition ? "Modifier patient" : "Nouveau patient" %></title>
</head>
<body>
<header>
    <a href="<%= ctxPath %>/">Accueil</a>
    <a href="<%= ctxPath %>/patients">Patients</a>
</header>
<main>
    <div class="card" style="max-width:560px">
        <h1><%= edition ? "Modifier le patient #" + patient.getId() : "Nouveau patient" %></h1>

        <% if (erreur != null) { %><div class="alert alert-err"><%= h(erreur) %></div><% } %>

        <%-- Les noms "patient.xxx" sont lies a l'objet Patient par @ObjectArg --%>
        <form action="<%= ctxPath %>/patient-save" method="post">
            <% if (edition) { %>
            <input type="hidden" name="patient.id" value="<%= patient.getId() %>">
            <% } %>

            <div class="field">
                <label for="nom">Nom *</label>
                <input type="text" id="nom" name="patient.nom" maxlength="100" required value="<%= h(patient.getNom()) %>">
            </div>

            <div class="field">
                <label for="prenom">Prénom *</label>
                <input type="text" id="prenom" name="patient.prenom" maxlength="100" required value="<%= h(patient.getPrenom()) %>">
            </div>

            <div class="field">
                <label for="dateNaissance">Date de naissance *</label>
                <input type="date" id="dateNaissance" name="patient.dateNaissance" required value="<%= fmtDate(patient.getDateNaissance()) %>">
            </div>

            <div class="field">
                <label>Sexe *</label>
                <div class="radio">
                    <label><input type="radio" name="patient.sexe" value="M" required <%= "M".equals(patient.getSexe()) ? "checked" : "" %>> Masculin</label>
                    <label><input type="radio" name="patient.sexe" value="F" <%= "F".equals(patient.getSexe()) ? "checked" : "" %>> Féminin</label>
                </div>
            </div>

            <div class="field">
                <label for="email">Email</label>
                <input type="email" id="email" name="patient.email" maxlength="150" value="<%= h(patient.getEmail()) %>">
            </div>

            <div class="actions">
                <button class="btn btn-primary" type="submit"><%= edition ? "Enregistrer les modifications" : "Ajouter" %></button>
                <a class="btn" href="<%= ctxPath %>/patients">Annuler</a>
            </div>
        </form>
    </div>
</main>
</body>
</html>
