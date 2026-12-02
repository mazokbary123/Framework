<%@ page contentType="text/html;charset=UTF-8" %>
<%@ page import="java.util.List" %>
<%@ page import="model.Personne" %>

<!DOCTYPE html>
<html>
<head>
    <title>Formulaire de saisie de la personne</title>
</head>
<body>
    <a href="/hello" class="link-hello"> Retour</a>
    <h1>Formulaire de saisie de la personne</h1>
    <form action="save" method="post">
        <label for="nom">Nom:</label>
        <input type="text" id="nom" name="nom" required><br><br>

        <label for="prenom">Prénom:</label>
        <input type="text" id="prenom" name="prenom" required><br><br>

        <label for="email">Email:</label>
        <input type="email" id="email" name="email" required><br><br>

        <input type="submit" value="Enregistrer">
    </form>

</body>
</html>