<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ page import="model.Patient" %>
<%
    Patient p = (Patient) request.getAttribute("patient");
    String ctxPath = request.getContextPath();
    String cdnUrl = application.getInitParameter("cdnUrl");
    if (cdnUrl == null) cdnUrl = "http://localhost:7777";
    String qrUrl = cdnUrl + "/patients/" + p.getId() + "/qrcode/" + p.getId() + "-qrcode.jpg";
%>
<!DOCTYPE html>
<html lang="fr">
<head>
    <%@ include file="../inc/patient-header.jsp" %>
    <title>Fiche patient</title>
</head>
<body>
<header>
    <a href="<%= ctxPath %>/">Accueil</a>
    <a href="<%= ctxPath %>/patients">Patients</a>
</header>
<main>
    <div class="card" style="max-width:560px">
        <h1>Fiche patient #<%= p.getId() %></h1>
        <dl>
            <dt>Nom</dt><dd><%= h(p.getNom()) %></dd>
            <dt>Prénom</dt><dd><%= h(p.getPrenom()) %></dd>
            <dt>Date de naissance</dt><dd><%= fmtDateFr(p.getDateNaissance()) %></dd>
            <dt>Sexe</dt><dd><%= sexeLabel(p.getSexe()) %></dd>
            <dt>Email</dt><dd><%= p.getEmail() == null ? "<span class='muted'>-</span>" : h(p.getEmail()) %></dd>
        </dl>

        <div class="qrcode">
            <script>
                // Le QR code est cree par la surveillance Autonome quelques secondes apres
                // l'enregistrement : on reessaie pendant ~20 s avant d'afficher l'erreur.
                var qrEssais = 0;
                function qrRetry(img) {
                    var lien = img.parentNode;
                    lien.style.display = 'none';
                    if (qrEssais++ < 10) {
                        document.getElementById('qr-attente').style.display = 'block';
                        setTimeout(function () {
                            img.src = '<%= qrUrl %>?t=' + Date.now();
                        }, 2000);
                    } else {
                        document.getElementById('qr-attente').style.display = 'none';
                        document.getElementById('qr-absent').style.display = 'block';
                    }
                }
                function qrOk(img) {
                    img.parentNode.style.display = '';
                    document.getElementById('qr-attente').style.display = 'none';
                }
            </script>
            <a href="<%= qrUrl %>" target="_blank" title="Ouvrir le QR code">
                <img id="qr-img" src="<%= qrUrl %>" alt="QR code du patient <%= p.getId() %>"
                     onerror="qrRetry(this)" onload="qrOk(this)">
            </a>
            <p id="qr-attente" class="muted" style="display:none">Génération du QR code en cours…</p>
            <p id="qr-absent" class="muted" style="display:none">
                QR code indisponible : vérifiez que la surveillance <strong>Autonome</strong> tourne
                (fenêtre « QR codes patients ») et qu'Apache (XAMPP) est démarré.
            </p>
        </div>

        <div class="actions">
            <a class="btn btn-primary" href="<%= ctxPath %>/patient-form?id=<%= p.getId() %>">Modifier</a>
            <form action="<%= ctxPath %>/patient-delete" method="post" onsubmit="return confirm('Supprimer ce patient ?');">
                <input type="hidden" name="id" value="<%= p.getId() %>">
                <button class="btn btn-danger" type="submit">Supprimer</button>
            </form>
            <a class="btn" href="<%= ctxPath %>/patients">Retour à la liste</a>
        </div>
    </div>
</main>
</body>
</html>
