import Foundation

/// Catalán, francés y alemán. Una línea por texto: inglés¦catalán¦francés¦alemán¦. Los espacios de los extremos cuentan.
/// Los huecos ({0}, {1}…) son los del texto inglés y pueden cambiar de orden. «python3 textos.py» avisa si falta algo.
enum Traducciones {
    static let tabla: [String: [String]] = {
        var t: [String: [String]] = [:]
        for l in lista.split(separator: "\n") {
            let p = l.split(separator: "¦", omittingEmptySubsequences: false).map { String($0).replacingOccurrences(of: "\\n", with: "\n") }
            if p.count == 5 { t[p[0]] = Array(p[1...3]) }
        }
        return t
    }()

    private static let lista = #"""
{0}%¦{0} %¦{0} %¦{0} %¦
%/h¦ %/h¦ %/h¦ %/h¦
${0}¦{0} $¦{0} $¦{0} $¦
AM¦a. m.¦AM¦AM¦
PM¦p. m.¦PM¦PM¦
at {0}¦a les {0}¦à {0}¦um {0}¦
tomorrow at {0}¦demà a les {0}¦demain à {0}¦morgen um {0}¦
on {0}, {1} at {2}¦el {0} {1} a les {2}¦{0} {1} à {2}¦am {0}, {1} um {2}¦
day¦dia¦jour¦Tag¦
days¦dies¦jours¦Tage¦
just now¦ara mateix¦à l’instant¦gerade eben¦
{0} min ago¦fa {0} min¦il y a {0} min¦vor {0} min¦
{0} h ago¦fa {0} h¦il y a {0} h¦vor {0} h¦
{0} d ago¦fa {0} d¦il y a {0} j¦vor {0} T¦
Starts when you use Claude¦Comença quan facis servir Claude¦Commence quand vous utilisez Claude¦Beginnt, wenn du Claude nutzt¦
Resets in {0}¦Es reinicia d’aquí a {0}¦Réinit. dans {0}¦Reset in {0}¦
Resets {0}¦Es reinicia {0}¦Réinitialisation {0}¦Reset {0}¦
Resets in {0} ({1}, {2})¦Es reinicia d’aquí a {0} ({1}, {2})¦Réinitialisation dans {0} ({1}, {2})¦Reset in {0} ({1}, {2})¦
Open {0} to see your limits¦Obre {0} per veure els teus límits¦Ouvrez {0} pour voir vos limites¦Öffne {0}, um deine Limits zu sehen¦
Menu bar¦Barra de menús¦Barre des menus¦Menüleiste¦
File¦Fitxer¦Fichier¦Ablage¦
Edit¦Edició¦Édition¦Bearbeiten¦
Icon¦Icona¦Icône¦Symbol¦
25%¦25 %¦25 %¦25 %¦
Percentages shown¦Percentatges a la vista¦Pourcentages affichés¦Angezeigte Prozentwerte¦
Show the reset¦Mostra el reinici¦Afficher la réinitialisation¦Reset anzeigen¦
Next to each percentage.¦Al costat de cada percentatge.¦À côté de chaque pourcentage.¦Neben jedem Prozentwert.¦
Style¦Estil¦Style¦Stil¦
Detailed: big numbers. Minimal: one line per limit. Chart: the week drawn.¦Detallada: números grans. Mínima: una línia per límit. Gràfic: la setmana dibuixada.¦Détaillé : grands chiffres. Minimal : une ligne par limite. Graphique : la semaine dessinée.¦Ausführlich: große Zahlen. Minimal: eine Zeile pro Limit. Diagramm: die Woche als Kurve.¦
Show the pace¦Mostra el ritme¦Afficher le rythme¦Tempo anzeigen¦
Session usage per hour.¦Ús de la sessió per hora.¦Utilisation de la session par heure.¦Nutzung der Sitzung pro Stunde.¦
Warn me if I'm on track to use up a limit¦Avisa’m si vaig camí d’esgotar un límit¦M’avertir si je suis en passe d’épuiser une limite¦Warnen, wenn ich ein Limit voraussichtlich aufbrauche¦
In the popover, the panel, the widgets and with an amber dot on the icon.¦A la finestreta, al tauler, als ginys i amb un punt ambre a la icona.¦Dans la fenêtre du menu, le tableau, les widgets et avec un point ambre sur l’icône.¦Im Menüfenster, in der Übersicht, in den Widgets und mit einem gelben Punkt am Symbol.¦
Claude status¦Estat de Claude¦État de Claude¦Claude-Status¦
Red dot on the icon if status.claude.com reports a problem.¦Punt vermell a la icona si status.claude.com informa d’un problema.¦Point rouge sur l’icône si status.claude.com signale un problème.¦Roter Punkt am Symbol, wenn status.claude.com ein Problem meldet.¦
News about limits¦Notícies sobre límits¦Actualités sur les limites¦Neuigkeiten zu den Limits¦
The public notices and articles from amirhayek.dev.¦Els avisos i articles públics d’amirhayek.dev, en anglès.¦Les annonces et articles publics d’amirhayek.dev, en anglais.¦Die öffentlichen Hinweise und Artikel von amirhayek.dev, auf Englisch.¦
App notices¦Avisos de l’app¦Annonces de l’app¦Hinweise der App¦
New versions and important changes to Claude's limits, written by the author of this app.¦Versions noves i canvis importants en els límits de Claude, escrits per l’autor d’aquesta app.¦Nouvelles versions et changements importants des limites de Claude, rédigés par l’auteur de cette app.¦Neue Versionen und wichtige Änderungen an den Claude-Limits, verfasst vom Autor dieser App.¦
New version available: {0}¦Hi ha una versió nova: {0}¦Nouvelle version disponible : {0}¦Neue Version verfügbar: {0}¦
Download it from GitHub and replace the one you have. Your data stays.¦Descarrega-la de GitHub i substitueix la que tens. Les teves dades es queden.¦Téléchargez-la depuis GitHub et remplacez la vôtre. Vos données sont conservées.¦Lade sie von GitHub und ersetze deine. Deine Daten bleiben erhalten.¦
Progress bars¦Barres de progrés¦Barres de progression¦Fortschrittsbalken¦
Show what's left instead of what's used¦Mostra el que queda en lloc del que s’ha gastat¦Afficher ce qui reste au lieu de ce qui est utilisé¦Rest statt Verbrauch anzeigen¦
90% left instead of 10% used.¦90 % restant en lloc de 10 % gastat.¦90 % restants au lieu de 10 % utilisés.¦90 % übrig statt 10 % verbraucht.¦
Mark the time elapsed¦Marca el temps que ha passat¦Marquer le temps écoulé¦Vergangene Zeit markieren¦
If the bar is behind the mark, you're fine.¦Si la barra va per darrere de la marca, vas bé.¦Si la barre est derrière le repère, tout va bien.¦Liegt der Balken hinter der Marke, passt alles.¦
Shape of the mark¦Forma de la marca¦Forme du repère¦Form der Marke¦
Dot¦Punt¦Point¦Punkt¦
Line¦Línia¦Ligne¦Linie¦
Reset times¦Hores de reinici¦Heures de réinitialisation¦Reset-Zeiten¦
They also change when you click them.¦També canvien en clicar-les.¦Elles changent aussi d’un clic.¦Sie wechseln auch per Klick.¦
Show the resets¦Mostra els reinicis¦Afficher les réinitialisations¦Resets anzeigen¦
When there's room.¦Quan hi hagi lloc.¦Quand il y a de la place.¦Wenn Platz ist.¦
To add them: right-click the desktop, “Edit Widgets” and search for “{0}”.¦Per posar-los: clic dret a l’escriptori, «Edita els ginys» i busca «{0}».¦Pour les ajouter : clic droit sur le bureau, « Modifier les widgets », puis cherchez « {0} ».¦Hinzufügen: Rechtsklick auf den Schreibtisch, „Widgets bearbeiten“, dann nach „{0}“ suchen.¦
Time and text¦Hora i text¦Heure et texte¦Uhrzeit und Text¦
System¦Sistema¦Système¦System¦
Time format¦Format d’hora¦Format de l’heure¦Zeitformat¦
Right now it looks like this: {0}¦Ara es veu així: {0}¦Actuellement : {0}¦So sieht es jetzt aus: {0}¦
24-hour¦24 hores¦24 heures¦24 Stunden¦
12-hour¦12 hores¦12 heures¦12 Stunden¦
Text size¦Mida del text¦Taille du texte¦Textgröße¦
In the popover and the panel.¦A la finestreta i al tauler.¦Dans la fenêtre du menu et le tableau.¦Im Menüfenster und in der Übersicht.¦
Reset¦Restableix¦Rétablir¦Zurücksetzen¦
Account¦Compte¦Compte¦Account¦
Name¦Nom¦Nom¦Name¦
Only shown in the app and the widgets.¦Només es veu a l’app i als ginys.¦Visible seulement dans l’app et les widgets.¦Nur in der App und in den Widgets zu sehen.¦
No data¦Sense dades¦Aucune donnée¦Keine Daten¦
It uses your Claude Code sign-in. {0} doesn't ask you to sign in, and never sees or stores passwords, keys or cookies. To switch accounts, use /login in Claude Code.¦Fa servir la sessió de Claude Code. {0} no et demana que entris, i no veu ni desa contrasenyes, claus ni galetes. Per canviar de compte, fes servir /login a Claude Code.¦L’app utilise votre session Claude Code. {0} ne vous demande pas de vous connecter, et ne voit ni ne conserve mots de passe, clés ou cookies. Pour changer de compte, utilisez /login dans Claude Code.¦Es nutzt deine Anmeldung bei Claude Code. {0} fragt nicht nach einer Anmeldung und sieht oder speichert keine Passwörter, Schlüssel oder Cookies. Zum Wechseln des Accounts nutze /login in Claude Code.¦
Startup¦Inici¦Démarrage¦Start¦
Open at login¦Obre en iniciar la sessió¦Ouvrir à la connexion¦Bei der Anmeldung öffnen¦
macOS didn't allow it: {0}¦macOS no ho ha permès: {0}¦macOS ne l’a pas autorisé : {0}¦macOS hat es nicht erlaubt: {0}¦
Version {0}¦Versió {0}¦Version {0}¦Version {0}¦
Made for personal use, inspired by “Usage for Claude” by Amir Hayek. Not made by or affiliated with Anthropic or with him. Claude, its spark and Clawd are trademarks of Anthropic.¦Feta per a ús propi, inspirada en «Usage for Claude», d’Amir Hayek. No és d’Anthropic ni està relacionada amb cap dels dos. Claude, la seva espurna i Clawd són marques d'Anthropic.¦Créée pour un usage personnel, inspirée de « Usage for Claude » d’Amir Hayek. Sans lien avec Anthropic ni avec lui. Claude, son étincelle et Clawd sont des marques d’Anthropic.¦Für den eigenen Gebrauch gemacht, inspiriert von „Usage for Claude“ von Amir Hayek. Steht weder mit Anthropic noch mit ihm in Verbindung. Claude, sein Funke und Clawd sind Marken von Anthropic.¦
Usage on claude.ai¦Ús a claude.ai¦Utilisation sur claude.ai¦Nutzung auf claude.ai¦
Your data¦Les teves dades¦Vos données¦Deine Daten¦
Stored on this Mac¦Desades en aquest Mac¦Conservées sur ce Mac¦Auf diesem Mac gespeichert¦
Figures, dates and project names. Never what you write.¦Xifres, dates i noms de projecte. Mai el que escrius.¦Chiffres, dates et noms de projets. Jamais ce que vous écrivez.¦Zahlen, Daten und Projektnamen. Nie, was du schreibst.¦
Show in Finder¦Mostra al Finder¦Afficher dans le Finder¦Im Finder zeigen¦
Usage for Claude history¦Historial d’Usage for Claude¦Historique d’Usage for Claude¦Verlauf von Usage for Claude¦
Copies its session and weekly readings. macOS will ask for permission.¦Copia les seves lectures de sessió i setmana. macOS et demanarà permís.¦Copie ses relevés de session et de semaine. macOS demandera l’autorisation.¦Kopiert die Sitzungs- und Wochenwerte. macOS fragt nach der Erlaubnis.¦
Import…¦Importa…¦Importer…¦Importieren …¦
Limits history¦Historial dels límits¦Historique des limites¦Verlauf der Limits¦
Save CSV…¦Desa el CSV…¦Enregistrer en CSV…¦CSV sichern …¦
Delete…¦Suprimeix…¦Supprimer…¦Löschen …¦
Delete the limits history?¦Vols suprimir l’historial dels límits?¦Supprimer l’historique des limites ?¦Verlauf der Limits löschen?¦
Delete¦Suprimeix¦Supprimer¦Löschen¦
Cancel¦Cancel·la¦Annuler¦Abbrechen¦
You'll lose the session and weekly charts, and they can't be recovered. Claude Code statistics are kept.¦Es perden els gràfics de sessió i setmana, i no es poden recuperar. Les estadístiques de Claude Code es queden.¦Vous perdrez les graphiques de session et de semaine, sans retour possible. Les statistiques de Claude Code sont conservées.¦Die Diagramme für Sitzung und Woche gehen verloren und lassen sich nicht wiederherstellen. Die Statistiken von Claude Code bleiben.¦
Local API¦API local¦API locale¦Lokale API¦
Turn on the local API¦Activa l’API local¦Activer l’API locale¦Lokale API einschalten¦
So other programs on this Mac can read your limits. It's read-only, can't be reached from the network and rejects web pages.¦Perquè altres programes d’aquest Mac llegeixin els teus límits. És només de lectura, no s’hi arriba des de la xarxa i rebutja les pàgines web.¦Pour que d’autres programmes de ce Mac lisent vos limites. Lecture seule, inaccessible depuis le réseau, et les pages web sont refusées.¦Damit andere Programme auf diesem Mac deine Limits lesen können. Nur lesend, nicht aus dem Netzwerk erreichbar, Webseiten werden abgewiesen.¦
Plan¦Pla¦Forfait¦Abo¦
Port¦Port¦Port¦Port¦
Change¦Canvia¦Modifier¦Ändern¦
Address¦Adreça¦Adresse¦Adresse¦
Paths: /session, /weekly, /opus, /usage, /account, /accounts and /health¦Rutes: /session, /weekly, /opus, /usage, /account, /accounts i /health¦Chemins : /session, /weekly, /opus, /usage, /account, /accounts et /health¦Pfade: /session, /weekly, /opus, /usage, /account, /accounts und /health¦
Copied¦Copiat¦Copié¦Kopiert¦
Copy¦Copia¦Copier¦Kopieren¦
Copies a sample command¦Copia una ordre d’exemple¦Copie une commande d’exemple¦Kopiert einen Beispielbefehl¦
Connections¦Connexions¦Connexions¦Verbindungen¦
{0} only contacts two sites, without sending any of your data: status.claude.com (status) and amirhayek.dev (news). You can turn them off in View > Popover. Claude Code requests your limits with your sign-in. There are no analytics and no servers of ours.¦{0} només consulta dos webs, sense enviar dades teves: status.claude.com (estat) i amirhayek.dev (notícies). Es desactiven a Vista > Finestreta. Els límits els demana Claude Code amb la teva sessió. No hi ha analítica ni servidors propis.¦{0} ne contacte que deux sites, sans envoyer vos données : status.claude.com (état) et amirhayek.dev (actualités). Désactivables dans Affichage > Fenêtre. Claude Code demande vos limites avec votre session. Aucune mesure d’audience, aucun serveur à nous.¦{0} fragt nur zwei Seiten ab, ohne Daten von dir zu senden: status.claude.com (Status) und amirhayek.dev (Neuigkeiten). Abschaltbar unter Ansicht > Menüfenster. Deine Limits fragt Claude Code mit deiner Anmeldung ab. Keine Analyse, keine eigenen Server.¦
{0} only contacts three sites, without sending any of your data: status.claude.com (status), raw.githubusercontent.com (app notices) and amirhayek.dev (news). You can turn them off in View > Popover. Claude Code requests your limits with your sign-in. There are no analytics and no servers of ours.¦{0} només consulta tres webs, sense enviar dades teves: status.claude.com (estat), raw.githubusercontent.com (avisos de l’app) i amirhayek.dev (notícies). Es desactiven a Vista > Finestreta. Els límits els demana Claude Code amb la teva sessió. No hi ha analítica ni servidors propis.¦{0} ne contacte que trois sites, sans envoyer vos données : status.claude.com (état), raw.githubusercontent.com (annonces de l’app) et amirhayek.dev (actualités). Désactivables dans Affichage > Fenêtre. Claude Code demande vos limites avec votre session. Aucune mesure d’audience, aucun serveur à nous.¦{0} fragt nur drei Seiten ab, ohne Daten von dir zu senden: status.claude.com (Status), raw.githubusercontent.com (Hinweise der App) und amirhayek.dev (Neuigkeiten). Abschaltbar unter Ansicht > Menüfenster. Deine Limits fragt Claude Code mit deiner Anmeldung ab. Keine Analyse, keine eigenen Server.¦
Notifications are off¦Les notificacions estan desactivades¦Les notifications sont désactivées¦Mitteilungen sind aus¦
Without permission from macOS, alerts can't appear.¦Sense permís de macOS, les alertes no surten.¦Sans l’autorisation de macOS, les alertes ne s’affichent pas.¦Ohne Erlaubnis von macOS erscheinen keine Warnungen.¦
Open System Settings¦Obre la Configuració del Sistema¦Ouvrir Réglages Système¦Systemeinstellungen öffnen¦
Turn on¦Activa¦Activer¦Einschalten¦
Rules¦Regles¦Règles¦Regeln¦
Test¦Prova¦Tester¦Testen¦
Notifications are working.¦Les notificacions funcionen.¦Les notifications fonctionnent.¦Mitteilungen funktionieren.¦
Add rule¦Afegeix una regla¦Ajouter une règle¦Regel hinzufügen¦
No rules yet.¦Encara no hi ha regles.¦Aucune règle pour l’instant.¦Noch keine Regeln.¦
Add the suggested ones¦Afegeix les suggerides¦Ajouter celles suggérées¦Vorgeschlagene hinzufügen¦
Active¦Activa¦Active¦Aktiv¦
Duplicate¦Duplica¦Dupliquer¦Duplizieren¦
Rule options¦Opcions de la regla¦Options de la règle¦Regeloptionen¦
Each rule alerts you only once until the limit resets. They're checked while the app is open.¦Cada regla avisa una sola vegada fins que el límit es reinicia. Es comproven amb l’app oberta.¦Chaque règle n’avertit qu’une fois jusqu’à la réinitialisation. Elles sont vérifiées quand l’app est ouverte.¦Jede Regel meldet sich nur einmal bis zum Reset. Geprüft wird, solange die App geöffnet ist.¦
Session (5 h)¦Sessió (5 h)¦Session (5 h)¦Sitzung (5 h)¦
Week¦Setmana¦Semaine¦Woche¦
passes¦superi¦dépasse¦übersteigt¦
drops below¦baixi del¦descend sous¦fällt unter¦
resets¦es reiniciï¦est réinitialisée¦wird zurückgesetzt¦
is about to reset¦estigui a punt de reiniciar-se¦est bientôt réinitialisée¦wird bald zurückgesetzt¦
is on track to run out¦vagi camí d’esgotar-se¦est en passe d’être épuisée¦droht aufgebraucht zu werden¦
Edit rule¦Edita la regla¦Modifier la règle¦Regel bearbeiten¦
Write it¦Escriu-la¦L’écrire¦Schreiben¦
Builder¦Constructor¦Assistant¦Baukasten¦
You already have this rule.¦Ja tens aquesta regla.¦Vous avez déjà cette règle.¦Diese Regel gibt es schon.¦
Save¦Desa¦Enregistrer¦Sichern¦
Add¦Afegeix¦Ajouter¦Hinzufügen¦
Alert me when¦Avisa’m quan¦M’avertir quand¦Melden, wenn¦
When¦Quan¦Quand¦Wann¦
Limit¦Límit¦Limite¦Limit¦
Percentage¦Percentatge¦Pourcentage¦Prozentwert¦
How long before¦Amb antelació¦Combien de temps avant¦Wie lange vorher¦
Only if there's at least¦Només si queda almenys¦Seulement s’il reste au moins¦Nur wenn mindestens übrig¦
Always¦Sempre¦Toujours¦Immer¦
Tell me 30 minutes before the session resets if I still have more than 25% left¦Avisa’m 30 minuts abans que es reiniciï la sessió si encara em queda més del 25 %¦Préviens-moi 30 minutes avant la réinitialisation de la session s’il me reste plus de 25 %¦Sag mir 30 Minuten vor dem Reset der Sitzung Bescheid, wenn noch mehr als 25 % übrig sind¦
I don't understand. Mention a percentage, a reset or “if I'm on track to use up the week”.¦No ho entenc. Digues un percentatge, un reinici o «si vaig camí d’esgotar la setmana».¦Je ne comprends pas. Indiquez un pourcentage, une réinitialisation ou « si je suis en passe d’épuiser la semaine ».¦Das verstehe ich nicht. Nenne einen Prozentwert, einen Reset oder „wenn das Tempo für die Woche zu hoch ist“.¦
Tell me at 75% and 90% of the week¦Avisa’m al 75 % i al 90 % de la setmana¦Préviens-moi à 75 % et à 90 % de la semaine¦Sag mir bei 75 % und 90 % der Woche Bescheid¦
30 minutes before the session resets, if more than 25% is left¦30 minuts abans que es reiniciï la sessió, si queda més del 25 %¦30 minutes avant la réinitialisation de la session, s’il reste plus de 25 %¦30 Minuten vor dem Reset der Sitzung, wenn mehr als 25 % übrig sind¦
If I'm on track to use up the week¦Si vaig camí d’esgotar la setmana¦Si je suis en passe d’épuiser la semaine¦Wenn das Tempo für die Woche zu hoch ist¦
Your Mac works it out with fixed rules. The text never leaves it.¦Ho interpreta el teu Mac amb regles fixes. El text no en surt.¦Votre Mac l’interprète avec des règles fixes. Le texte n’en sort pas.¦Dein Mac wertet es mit festen Regeln aus. Der Text verlässt ihn nicht.¦
Settings¦Configuració¦Réglages¦Einstellungen¦
\nClaude is having problems right now¦\nClaude té problemes ara mateix¦\nClaude rencontre des problèmes en ce moment¦\nClaude hat gerade Probleme¦
Settings…¦Configuració…¦Réglages…¦Einstellungen …¦
Quit {0}¦Surt de {0}¦Quitter {0}¦{0} beenden¦
Paste¦Enganxa¦Coller¦Einsetzen¦
Window¦Finestra¦Fenêtre¦Fenster¦
Close¦Tanca¦Fermer¦Schließen¦
Minimize¦Minimitza¦Placer dans le Dock¦Im Dock ablegen¦
 in {0}¦ d’aquí a {0}¦ dans {0}¦ in {0}¦
{0}: runs out in ~{1}¦{0}: s’esgota d’aquí a ~{1}¦{0} : épuisée dans ~{1}¦{0}: aufgebraucht in ~{1}¦
Claude Code isn't reporting limits. Check that you're signed in with your plan (/login).¦Claude Code no dona límits. Comprova que has iniciat la sessió amb el teu pla (/login).¦Claude Code ne donne pas de limites. Vérifiez que vous êtes connecté avec votre forfait (/login).¦Claude Code meldet keine Limits. Prüfe, ob du mit deinem Abo angemeldet bist (/login).¦
Couldn't read your limits.¦No s’han pogut llegir els límits.¦Impossible de lire vos limites.¦Deine Limits konnten nicht gelesen werden.¦
Claude is working again¦Claude torna a funcionar¦Claude fonctionne à nouveau¦Claude läuft wieder¦
The incident has been resolved.¦S’ha resolt la incidència.¦L’incident est résolu.¦Die Störung ist behoben.¦
Claude is having problems¦Claude té problemes¦Claude rencontre des problèmes¦Claude hat Probleme¦
Import¦Importa¦Importer¦Importieren¦
Choose the “group.com.amirhayek.ClaudeUsage” folder. Only the history files are opened.¦Tria la carpeta «group.com.amirhayek.ClaudeUsage». Només s’obren els fitxers d’historial.¦Choisissez le dossier « group.com.amirhayek.ClaudeUsage ». Seuls les fichiers d’historique sont ouverts.¦Wähle den Ordner „group.com.amirhayek.ClaudeUsage“. Nur die Verlaufsdateien werden geöffnet.¦
Nothing was imported.¦No s’ha importat res.¦Rien n’a été importé.¦Es wurde nichts importiert.¦
Found the history, but its format isn't recognized. Fields: {0}.¦He trobat l’historial, però no n’entenc el format. Camps: {0}.¦Historique trouvé, mais son format n’est pas reconnu. Champs : {0}.¦Verlauf gefunden, aber das Format ist unbekannt. Felder: {0}.¦
There's no Usage for Claude history there.¦Aquí no hi ha cap historial d’Usage for Claude.¦Il n’y a pas d’historique d’Usage for Claude à cet endroit.¦Dort gibt es keinen Verlauf von Usage for Claude.¦
Couldn't save the history.¦No s’ha pogut desar l’historial.¦Impossible d’enregistrer l’historique.¦Der Verlauf konnte nicht gesichert werden.¦
{0} readings, from {1} to {2}¦{0} lectures, del {1} al {2}¦{0} relevés, du {1} au {2}¦{0} Werte, vom {1} bis {2}¦
. You already had them.¦. Ja les tenies.¦. Vous les aviez déjà.¦. Du hattest sie schon.¦
The mark is the time elapsed. If the bar is behind it, you're fine.¦La marca és el temps que ha passat. Si la barra va per darrere, vas bé.¦Le repère indique le temps écoulé. Si la barre est derrière, tout va bien.¦Die Marke zeigt die vergangene Zeit. Liegt der Balken dahinter, passt alles.¦
Session usage per hour, averaged over the last 15 minutes¦Ús de la sessió per hora, amb la mitjana dels últims 15 minuts¦Utilisation de la session par heure, moyenne des 15 dernières minutes¦Nutzung der Sitzung pro Stunde, Mittel der letzten 15 Minuten¦
 left¦ restant¦ restants¦ übrig¦
Click to change how it looks¦Clic per canviar com es veu¦Cliquez pour changer l’affichage¦Klicken, um die Anzeige zu ändern¦
Dismiss¦Treu aquest avís¦Masquer cette annonce¦Ausblenden¦
These figures are from {0}¦Aquestes xifres són de {0}¦Ces chiffres datent d’{0}¦Stand dieser Zahlen: {0}¦
Refreshing…¦Actualitzant…¦Actualisation…¦Wird aktualisiert …¦
No data yet¦Encara no hi ha dades¦Pas encore de données¦Noch keine Daten¦
Can't open your history¦No es pot obrir el teu historial¦Impossible d’ouvrir votre historique¦Dein Verlauf lässt sich nicht öffnen¦
Limits work, but hours and projects don't.¦Els límits funcionen, però les hores i els projectes no.¦Les limites fonctionnent, mais pas les heures ni les projets.¦Die Limits funktionieren, Stunden und Projekte nicht.¦
Claude Code didn't return your limits. Update it (claude update) and check that you're signed in (/login).¦Claude Code no ha donat els límits. Actualitza’l (claude update) i comprova que has iniciat la sessió (/login).¦Claude Code n’a pas donné vos limites. Mettez-le à jour (claude update) et vérifiez que vous êtes connecté (/login).¦Claude Code hat deine Limits nicht geliefert. Aktualisiere es (claude update) und prüfe, ob du angemeldet bist (/login).¦
First, move {0} to Applications and open it again.¦Abans, mou {0} a Aplicacions i torna-la a obrir.¦Déplacez d’abord {0} dans Applications, puis rouvrez-la.¦Verschiebe {0} zuerst in den Ordner „Programme“ und öffne die App erneut.¦
Can't find Claude Code on this Mac.¦No trobo Claude Code en aquest Mac.¦Claude Code est introuvable sur ce Mac.¦Claude Code wurde auf diesem Mac nicht gefunden.¦
Claude Code didn't answer in time.¦Claude Code no ha contestat a temps.¦Claude Code n’a pas répondu à temps.¦Claude Code hat nicht rechtzeitig geantwortet.¦
Time¦Hora¦Heure¦Uhrzeit¦
Usage¦Ús¦Utilisation¦Nutzung¦
Series¦Sèrie¦Série¦Reihe¦
 · forecast¦ · previst¦ · prévu¦ · erwartet¦
Other¦Altres¦Autres¦Sonstige¦
Day¦Dia¦Jour¦Tag¦
Hours¦Hores¦Heures¦Stunden¦
Week of {0}¦Setmana del {0}¦Semaine du {0}¦Woche ab {0}¦
Hours with Claude Code¦Hores amb Claude Code¦Heures avec Claude Code¦Stunden mit Claude Code¦
From¦Des de¦De¦Von¦
To¦Fins a¦À¦Bis¦
Session: {0}¦Sessió: {0}¦Session : {0}¦Sitzung: {0}¦
History of your limits¦Historial dels teus límits¦Historique de vos limites¦Verlauf deiner Limits¦
Previous¦Anterior¦Précédent¦Zurück¦
Next¦Següent¦Suivant¦Weiter¦
No activity¦Sense activitat¦Aucune activité¦Keine Aktivität¦
About {0} with Claude Code¦Prop de {0} amb Claude Code¦Environ {0} avec Claude Code¦Rund {0} mit Claude Code¦
Clock time with Claude Code working or you writing. Breaks over 10 minutes don't count, and conversations running at the same time count once.¦Temps de rellotge amb Claude Code treballant o amb tu escrivint. Les pauses de més de 10 minuts no compten, i diverses converses alhora compten una sola vegada.¦Temps réel pendant que Claude Code travaille ou que vous écrivez. Les pauses de plus de 10 minutes ne comptent pas, et les conversations simultanées ne comptent qu’une fois.¦Uhrzeit, in der Claude Code arbeitet oder du schreibst. Pausen über 10 Minuten zählen nicht, gleichzeitige Unterhaltungen zählen einmal.¦
This week¦Aquesta setmana¦Cette semaine¦Diese Woche¦
Last week¦La setmana passada¦La semaine dernière¦Letzte Woche¦
1 active day · {0} messages from you¦1 dia amb ús · {0} missatges teus¦1 jour actif · {0} messages de vous¦1 aktiver Tag · {0} Nachrichten von dir¦
{0} active days, {1} on average · {2} messages from you¦{0} dies amb ús, {1} de mitjana · {2} missatges teus¦{0} jours actifs, {1} en moyenne · {2} messages de vous¦{0} aktive Tage, im Schnitt {1} · {2} Nachrichten von dir¦
same as¦igual que¦autant que¦gleich viel wie¦
{0}% more than¦{0} % més que¦{0} % de plus que¦{0} % mehr als¦
{0}% less than¦{0} % menys que¦{0} % de moins que¦{0} % weniger als¦
 the month before¦ el mes anterior¦ le mois précédent¦ im Vormonat¦
 the week before¦ la setmana anterior¦ la semaine précédente¦ in der Vorwoche¦
Limits¦Límits¦Limites¦Limits¦
Each session¦Cada sessió¦Chaque session¦Jede Sitzung¦
There are no readings of your limits for these dates.¦No hi ha lectures dels teus límits en aquestes dates.¦Aucun relevé de vos limites pour ces dates.¦Für diesen Zeitraum gibt es keine Werte deiner Limits.¦
 They're saved since {0}.¦ Es desen des del {0}.¦ Ils sont enregistrés depuis le {0}.¦ Gespeichert wird seit dem {0}.¦
 since {0}¦, des del {0}¦ depuis le {0}¦ seit dem {0}¦
1 session recorded{0}, ¦1 sessió registrada{0}, ¦1 session enregistrée{0}, ¦1 Sitzung erfasst{0}, ¦
{0} sessions recorded{1}, ¦{0} sessions registrades{1}, ¦{0} sessions enregistrées{1}, ¦{0} Sitzungen erfasst{1}, ¦
none used up¦cap esgotada¦aucune épuisée¦keine aufgebraucht¦
1 used up¦1 esgotada¦1 épuisée¦1 aufgebraucht¦
{0} used up¦{0} esgotades¦{0} épuisées¦{0} aufgebraucht¦
Week by week¦Setmana a setmana¦Semaine par semaine¦Woche für Woche¦
See this week¦Mostra aquesta setmana¦Voir cette semaine¦Diese Woche ansehen¦
{0} of the limit so far¦{0} del límit, de moment¦{0} de la limite pour l’instant¦bisher {0} des Limits¦
at least ¦almenys ¦au moins ¦mindestens ¦
{0} of the limit¦{0} del límit¦{0} de la limite¦{0} des Limits¦
Your plan is more than you need¦Et sobra pla¦Votre forfait dépasse vos besoins¦Dein Abo ist größer als nötig¦
On average, {0} over your last {1} full weeks. A cheaper one may be enough.¦De mitjana, un {0} en les teves {1} últimes setmanes completes. Potser en tens prou amb un de més barat.¦En moyenne, {0} sur vos {1} dernières semaines complètes. Un forfait moins cher pourrait suffire.¦Im Schnitt {0} in deinen letzten {1} vollen Wochen. Vielleicht reicht ein günstigeres.¦
Your plan fits you¦El teu pla t’encaixa¦Votre forfait vous convient¦Dein Abo passt zu dir¦
On average, {0} over your last {1} full weeks.¦De mitjana, un {0} en les teves {1} últimes setmanes completes.¦En moyenne, {0} sur vos {1} dernières semaines complètes.¦Im Schnitt {0} in deinen letzten {1} vollen Wochen.¦
You use most of your plan¦Aprofites gairebé tot el teu pla¦Vous utilisez presque tout votre forfait¦Du nutzt dein Abo fast ganz aus¦
Your plan is too small for you¦El teu pla se’t queda curt¦Votre forfait est trop petit pour vous¦Dein Abo ist zu klein für dich¦
In the last month you've used up at least {0} sessions.¦En l’últim mes has esgotat almenys {0} sessions.¦Le mois dernier, vous avez épuisé au moins {0} sessions.¦Im letzten Monat hast du mindestens {0} Sitzungen aufgebraucht.¦
Import your Usage for Claude history¦Importa el teu historial d’Usage for Claude¦Importez votre historique d’Usage for Claude¦Importiere deinen Verlauf von Usage for Claude¦
It copies your session and weekly readings. macOS will ask for permission. The other app isn't touched.¦Es copien les teves lectures de sessió i setmana. macOS et demanarà permís. L’altra app no es toca.¦Vos relevés de session et de semaine sont copiés. macOS demandera l’autorisation. L’autre app n’est pas modifiée.¦Deine Sitzungs- und Wochenwerte werden kopiert. macOS fragt nach der Erlaubnis. Die andere App bleibt unverändert.¦
Not now¦Ara no¦Pas maintenant¦Nicht jetzt¦
You'll still find it in Settings > Data¦Continuarà a Configuració > Dades¦Toujours disponible dans Réglages > Données¦Weiterhin unter Einstellungen > Daten¦
Last reading of your limits¦Última lectura dels teus límits¦Dernier relevé de vos limites¦Letzter Stand deiner Limits¦
Refresh¦Actualitza¦Actualiser¦Aktualisieren¦
Copy the summary as an image¦Copia el resum com a imatge¦Copier le résumé en image¦Übersicht als Bild kopieren¦
Reading your limits…¦Llegint els teus límits…¦Lecture de vos limites…¦Limits werden gelesen …¦
This session¦Aquesta sessió¦Cette session¦Diese Sitzung¦
Session¦Sessió¦Session¦Sitzung¦
Starts with your next message.¦Comença amb el teu proper missatge.¦Commence avec votre prochain message.¦Beginnt mit deiner nächsten Nachricht.¦
Your usage¦El teu ús¦Votre utilisation¦Deine Nutzung¦
If you keep this up¦Si continues així¦Si vous continuez ainsi¦Wenn es so weitergeht¦
Even pace to the end¦Ritme just per arribar al final¦Rythme régulier jusqu’à la fin¦Gleichmäßig bis zum Ende¦
at this pace you'll end at {0}¦a aquest ritme acabes amb un {0}¦à ce rythme, vous finirez à {0}¦bei diesem Tempo am Ende {0}¦
Today¦Avui¦Aujourd’hui¦Heute¦
about {0} with Claude Code · {1} messages¦prop de {0} amb Claude Code · {1} missatges¦environ {0} avec Claude Code · {1} messages¦rund {0} mit Claude Code · {1} Nachrichten¦
Reading history¦Llegint l’historial¦Lecture de l’historique¦Verlauf wird gelesen¦
You haven't used Claude Code on this Mac yet.¦Encara no has fet servir Claude Code en aquest Mac.¦Vous n’avez pas encore utilisé Claude Code sur ce Mac.¦Du hast Claude Code auf diesem Mac noch nicht genutzt.¦
And {0} more.¦I {0} més.¦Et {0} de plus.¦Und {0} weitere.¦
from the Usage for Claude blog¦del blog d’Usage for Claude, en anglès¦du blog d’Usage for Claude, en anglais¦aus dem Blog von Usage for Claude, auf Englisch¦
Mark all as read¦Marca-ho tot com a llegit¦Tout marquer comme lu¦Alle als gelesen markieren¦
They're off. When you turn them on, {0} checks amirhayek.dev every hour, without sending any of your data.¦Estan desactivades. En activar-les, {0} consulta cada hora amirhayek.dev, sense enviar dades teves.¦Elles sont désactivées. Une fois activées, {0} consulte amirhayek.dev toutes les heures, sans envoyer vos données.¦Sie sind aus. Wenn du sie einschaltest, fragt {0} stündlich amirhayek.dev ab, ohne Daten von dir zu senden.¦
Can't reach the news sites¦Sense connexió amb els webs d’avisos¦Sites d’actualités injoignables¦Nachrichtenseiten nicht erreichbar¦
If you use a firewall such as LuLu, let {0} connect to status.claude.com and amirhayek.dev. Limits and statistics work either way.¦Si fas servir un tallafoc com LuLu, permet que {0} connecti amb status.claude.com i amirhayek.dev. Els límits i les estadístiques funcionen igual.¦Si vous utilisez un pare-feu comme LuLu, autorisez {0} à se connecter à status.claude.com et amirhayek.dev. Les limites et statistiques fonctionnent quand même.¦Falls du eine Firewall wie LuLu nutzt, erlaube {0} die Verbindung zu status.claude.com und amirhayek.dev. Limits und Statistiken funktionieren trotzdem.¦
No news for now.¦Sense novetats de moment.¦Rien de nouveau pour l’instant.¦Im Moment nichts Neues.¦
Read on their site¦Llegeix-ho al seu web¦Lire sur leur site¦Auf der Website lesen¦
Unread¦Sense llegir¦Non lue¦Ungelesen¦
Read¦Llegida¦Lue¦Gelesen¦
Updated {0}¦Actualitzat {0}¦Actualisé {0}¦Aktualisiert {0}¦
\nUpdated at {0}¦\nActualitzat a les {0}¦\nActualisé à {0}¦\nAktualisiert um {0}¦
Early reset¦Reinici abans d’hora¦Réinitialisation anticipée¦Vorzeitiger Reset¦
Reading your history…¦Llegint el teu historial…¦Lecture de votre historique…¦Dein Verlauf wird gelesen …¦
Open the panel¦Obre el tauler¦Ouvrir le tableau¦Übersicht öffnen¦
Copy the limits as an image¦Copia els límits com a imatge¦Copier les limites en image¦Limits als Bild kopieren¦
Today, about {0} with Claude Code¦Avui, prop de {0} amb Claude Code¦Aujourd’hui, environ {0} avec Claude Code¦Heute rund {0} mit Claude Code¦
Extra usage¦Ús addicional¦Utilisation supplémentaire¦Zusätzliche Nutzung¦
{0} of {1}¦{0} de {1}¦{0} sur {1}¦{0} von {1}¦
The percentage is the share of your Claude Code spend on this Mac.¦El percentatge és la part de la teva despesa a Claude Code, en aquest Mac.¦Le pourcentage est la part de votre consommation de Claude Code sur ce Mac.¦Der Prozentwert ist der Anteil an deinem Claude-Code-Verbrauch auf diesem Mac.¦
All¦Tot¦Tout¦Alles¦
{0} days¦{0} dies¦{0} jours¦{0} Tage¦
These figures may be incomplete¦Aquestes xifres poden no estar completes¦Ces chiffres peuvent être incomplets¦Diese Zahlen sind eventuell unvollständig¦
Over 7 days Claude counts {0} requests and this app counts {1}.¦En 7 dies Claude compta {0} peticions i aquí en surten {1}.¦Sur 7 jours, Claude compte {0} requêtes et cette app {1}.¦Über 7 Tage zählt Claude {0} Anfragen und diese App {1}.¦
Show only the main ones¦Mostra només els principals¦Afficher seulement les principaux¦Nur die wichtigsten zeigen¦
Show {0} more¦Mostra’n {0} més¦En afficher {0} de plus¦{0} weitere zeigen¦
More detail¦Més detall¦Plus de détails¦Mehr Details¦
No activity on these dates¦Sense activitat en aquestes dates¦Aucune activité à ces dates¦Keine Aktivität in diesem Zeitraum¦
It all goes to {0}¦Tot se’n va a {0}¦Tout va à {0}¦Alles geht an {0}¦
Almost all of it goes to {0}¦Gairebé tot se’n va a {0}¦Presque tout va à {0}¦Fast alles geht an {0}¦
{0} takes {1}¦{0} s’emporta el {1}¦{0} prend {1}¦{0} macht {1} aus¦
{0} and {1} take {2}¦{0} i {1} s’emporten el {2}¦{0} et {1} prennent {2}¦{0} und {1} machen {2} aus¦
All your Claude, this week¦Tot el teu Claude, aquesta setmana¦Tout votre Claude, cette semaine¦Dein ganzes Claude, diese Woche¦
since {0}, according to Claude¦des del {0}, segons Claude¦depuis le {0}, selon Claude¦seit dem {0}, laut Claude¦
The projects above are from Claude Code. For the rest, Claude only gives the total.¦Els projectes de dalt són de Claude Code. De la resta, Claude només en dona el total.¦Les projets ci-dessus viennent de Claude Code. Pour le reste, Claude ne donne que le total.¦Die Projekte oben stammen aus Claude Code. Für den Rest nennt Claude nur die Summe.¦
What uses the most this week¦El que més gasta aquesta setmana¦Ce qui consomme le plus cette semaine¦Was diese Woche am meisten verbraucht¦
approximate, according to Claude. They overlap¦aproximat, segons Claude. Se solapen entre si¦approximatif, selon Claude. Ils se recoupent¦ungefähr, laut Claude. Sie überschneiden sich¦
Models¦Models¦Modèles¦Modelle¦
Tools¦Eines¦Outils¦Werkzeuge¦
Conversations: {0} · Subagents: {1} · Tokens: {2}. On the API they would have cost about {3}. It isn't what you pay.¦Converses: {0} · Subagents: {1} · Tokens: {2}. A l’API haurien costat uns {3}. No és el que pagues.¦Conversations : {0} · Sous-agents : {1} · Tokens : {2}. Sur l’API, ils auraient coûté environ {3}. Ce n’est pas ce que vous payez.¦Unterhaltungen: {0} · Subagenten: {1} · Token: {2}. Über die API hätten sie rund {3} gekostet. Das ist nicht, was du zahlst.¦
 {0} responses are from models with no known price and aren't included.¦ {0} respostes són de models sense preu conegut i no sumen.¦ {0} réponses viennent de modèles sans prix connu et ne sont pas comptées.¦ {0} Antworten stammen von Modellen ohne bekannten Preis und sind nicht enthalten.¦
 Claude Code logged {0} responses only in part, so the real spend is a bit higher.¦ Claude Code va anotar a mitges {0} respostes, així que la despesa real és una mica més alta.¦ Claude Code n’a enregistré {0} réponses qu’en partie, la consommation réelle est donc un peu plus élevée.¦ Claude Code hat {0} Antworten nur teilweise protokolliert, der echte Verbrauch ist also etwas höher.¦
Checked against Claude: over 7 days it counts {0} requests and this app counts {1}.¦Comprovat amb Claude: en 7 dies compta {0} peticions i aquí en surten {1}.¦Vérifié avec Claude : sur 7 jours, il compte {0} requêtes et cette app {1}.¦Mit Claude abgeglichen: Über 7 Tage zählt es {0} Anfragen und diese App {1}.¦
1 conversation¦1 conversa¦1 conversation¦1 Unterhaltung¦
{0} conversations¦{0} converses¦{0} conversations¦{0} Unterhaltungen¦
1 day¦1 dia¦1 jour¦1 Tag¦
{0} messages from you¦{0} missatges teus¦{0} messages de vous¦{0} Nachrichten von dir¦
last used {0}¦últim ús, {0}¦dernière utilisation {0}¦zuletzt genutzt {0}¦
With ¦Amb ¦Avec ¦Mit ¦
today¦avui¦aujourd’hui¦heute¦
yesterday¦ahir¦hier¦gestern¦
{0}¦el {0}¦le {0}¦am {0}¦
Couldn't open port {0}.¦No s’ha pogut obrir el port {0}.¦Impossible d’ouvrir le port {0}.¦Port {0} konnte nicht geöffnet werden.¦
Port {0} is in use. Try another one.¦El port {0} està ocupat. Prova’n un altre.¦Le port {0} est occupé. Essayez-en un autre.¦Port {0} ist belegt. Versuche einen anderen.¦
Resets {0}, in {1}.¦Torna {0}, d’aquí a {1}.¦Réinitialisation {0}, dans {1}.¦Reset {0}, in {1}.¦
You've used up the week¦Has esgotat la setmana¦Vous avez épuisé la semaine¦Die Woche ist aufgebraucht¦
You've used up the session¦Has esgotat la sessió¦Vous avez épuisé la session¦Die Sitzung ist aufgebraucht¦
The session runs out {0}¦La sessió s’esgota {0}¦La session sera épuisée {0}¦Die Sitzung ist {0} aufgebraucht¦
At this pace you'd wait {0} for the reset.¦A aquest ritme t’esperaries {0} fins al reinici.¦À ce rythme, vous attendriez {0} jusqu’à la réinitialisation.¦Bei diesem Tempo würdest du {0} auf den Reset warten.¦
The week won't last¦La setmana no t’arriba¦La semaine ne suffira pas¦Die Woche reicht nicht¦
It would run out {0}.¦S’acabaria {0}.¦Elle serait épuisée {0}.¦Sie wäre {0} aufgebraucht.¦
 To make it, stay under {0}% a day.¦ Per arribar-hi, no passis del {0} % al dia.¦ Pour tenir, restez sous {0} % par jour.¦ Damit es reicht, bleib unter {0} % am Tag.¦
You've used up {0}¦Has esgotat {0}¦Vous avez épuisé {0}¦Aufgebraucht: {0}¦
You can carry on with other models. ¦Pots continuar amb altres models. ¦Vous pouvez continuer avec d’autres modèles. ¦Mit anderen Modellen geht es weiter. ¦
You can carry on¦Pots continuar¦Vous pouvez continuer¦Du kannst weitermachen¦
The week hasn't started yet.¦Encara no ha començat la setmana.¦La semaine n’a pas encore commencé.¦Die Woche hat noch nicht begonnen.¦
You're fine¦Vas bé¦Tout va bien¦Alles im grünen Bereich¦
You have {0}% left and the week resets {1}.¦Et queda un {0} % i la setmana es reinicia {1}.¦Il vous reste {0} %. Réinitialisation de la semaine {1}.¦Du hast noch {0} %. Reset der Woche {1}.¦
You have plenty left¦Vas molt sobrat¦Vous avez de la marge¦Du hast noch reichlich¦
You can use {0}% a day. It resets {1}.¦Pots gastar un {0} % al dia. Es reinicia {1}.¦Vous pouvez utiliser {0} % par jour. Réinitialisation {1}.¦Du kannst {0} % am Tag nutzen. Reset {1}.¦
Request too long¦Petició massa llarga¦Requête trop longue¦Anfrage zu lang¦
Invalid request¦Petició no vàlida¦Requête non valide¦Ungültige Anfrage¦
Only available from this Mac, not from a web page¦Només es pot consultar des d’aquest Mac, no des d’una pàgina web¦Accessible seulement depuis ce Mac, pas depuis une page web¦Nur von diesem Mac aus verfügbar, nicht von einer Webseite¦
Only GET is supported¦Només s’admet GET¦Seul GET est pris en charge¦Nur GET wird unterstützt¦
No reading yet¦Encara no hi ha cap lectura¦Pas encore de relevé¦Noch kein Wert vorhanden¦
Claude doesn't report that limit for this account¦Claude no dona aquest límit en aquest compte¦Claude ne donne pas cette limite pour ce compte¦Claude meldet dieses Limit für diesen Account nicht¦
Unknown path¦Ruta desconeguda¦Chemin inconnu¦Unbekannter Pfad¦
Claude Code didn't return your limits.¦Claude Code no ha donat els límits.¦Claude Code n’a pas donné vos limites.¦Claude Code hat deine Limits nicht geliefert.¦
Very long conversations: start a new one when you change topic (/clear)¦Converses molt llargues: comença’n una de nova en canviar de tema (/clear)¦Conversations très longues : commencez-en une nouvelle en changeant de sujet (/clear)¦Sehr lange Unterhaltungen: Beginne bei einem neuen Thema eine neue (/clear)¦
Sessions with many subagents: check which model they use¦Sessions amb molts subagents: mira quin model fan servir¦Sessions avec beaucoup de sous-agents : vérifiez quel modèle ils utilisent¦Sitzungen mit vielen Subagenten: Prüfe, welches Modell sie nutzen¦
Skills and tools always loaded: turn off the ones you don't use¦Skills i eines sempre carregades: desactiva les que no facis servir¦Skills et outils toujours chargés : désactivez ceux que vous n’utilisez pas¦Immer geladene Skills und Werkzeuge: Schalte ungenutzte aus¦
Coming back after a long break: compact before you leave (/compact)¦Tornar després d’una pausa llarga: compacta abans de marxar (/compact)¦Reprise après une longue pause : compactez avant de partir (/compact)¦Rückkehr nach langer Pause: Komprimiere vorher (/compact)¦
Sessions active for many hours¦Sessions actives durant moltes hores¦Sessions actives pendant de nombreuses heures¦Sitzungen, die viele Stunden aktiv sind¦
Week ({0})¦Setmana ({0})¦Semaine ({0})¦Woche ({0})¦
Current session¦Sessió actual¦Session actuelle¦Aktuelle Sitzung¦
Weekly limit¦Límit setmanal¦Limite hebdomadaire¦Wochenlimit¦
Resets {0}.¦Es reinicia {0}.¦Réinitialisation {0}.¦Reset {0}.¦
You've passed {0}%. {1}¦Has passat del {0} %. {1}¦Vous avez dépassé {0} %. {1}¦Du liegst über {0} %. {1}¦
It's below {0}%. You can carry on.¦Ha baixat del {0} %. Ja pots continuar.¦C’est repassé sous {0} %. Vous pouvez continuer.¦Wieder unter {0} %. Du kannst weitermachen.¦
{0}: reset¦{0}: reiniciada¦{0} : réinitialisée¦{0}: zurückgesetzt¦
It reset earlier than expected. ¦S’ha reiniciat abans del previst. ¦La réinitialisation a eu lieu plus tôt que prévu. ¦Der Reset kam früher als erwartet. ¦
You were at {0}%. Now, {1}.¦Anaves pel {0} %. Ara, {1}.¦Vous étiez à {0} %. Maintenant, {1}.¦Du warst bei {0} %. Jetzt: {1}.¦
{0}: you're going very fast¦{0}: vas molt ràpid¦{0} : vous allez très vite¦{0}: sehr hohes Tempo¦
At this pace you'll use it up {0}. {1}¦A aquest ritme l’esgotes {0}. {1}¦À ce rythme, elle sera épuisée {0}. {1}¦Bei diesem Tempo ist sie {0} aufgebraucht. {1}¦
{0}: resets in {1} min¦{0}: es reinicia d’aquí a {1} min¦{0} : réinitialisation dans {1} min¦{0}: Reset in {1} min¦
You have {0}% left to use.¦Et queda el {0} % per gastar.¦Il vous reste {0} % à utiliser.¦Du hast noch {0} % übrig.¦
the ¦la ¦la ¦die ¦
When ¦Quan ¦Quand ¦Meldung: ¦
 passes ¦ superi el ¦ dépasse ¦ steigt über ¦
 drops below ¦ baixi del ¦ descend sous ¦ fällt unter ¦
When it resets: ¦Quan es reiniciï ¦Quand se réinitialise ¦Meldung beim Reset: ¦
 is on track to run out¦ vagi camí d’esgotar-se¦ est en passe d’être épuisée¦ droht aufgebraucht zu werden¦
 before the reset of ¦ abans que es reiniciï ¦ avant que se réinitialise ¦ vor dem Reset: ¦
, if there's at least ¦, si queda almenys el ¦, s’il reste au moins ¦, wenn mindestens übrig: ¦
{0}% left¦{0} %¦{0} %¦{0} %¦
When there's a change in ¦Quan canviï l’¦Quand change l’¦Meldung bei Änderungen: ¦
Claude's status¦estat de Claude¦état de Claude¦Claude-Status¦
When there's ¦Quan hi hagi una ¦Quand il y a une ¦Meldung bei Neuem: ¦
news about limits¦novetat sobre límits¦actualité sur les limites¦Neuigkeiten zu den Limits¦
slow¦va lent¦ralenti¦langsam¦
partial outage¦caiguda parcial¦panne partielle¦teilweise gestört¦
down¦caigut¦en panne¦ausgefallen¦
under maintenance¦en manteniment¦en maintenance¦in Wartung¦
Rings¦Anells¦Anneaux¦Ringe¦
Session and week, in two rings.¦Sessió i setmana, en dos anells.¦Session et semaine, en deux anneaux.¦Sitzung und Woche in zwei Ringen.¦
Bars¦Barres¦Barres¦Balken¦
Session and week, with their resets.¦Sessió i setmana, amb el seu reinici.¦Session et semaine, avec leur réinitialisation.¦Sitzung und Woche mit ihrem Reset.¦
All your limits and the pace warning.¦Tots els teus límits i l’avís de ritme.¦Toutes vos limites et l’alerte de rythme.¦Alle deine Limits und die Tempo-Warnung.¦
Now¦Ara¦Maintenant¦Jetzt¦
History¦Historial¦Historique¦Verlauf¦
Projects¦Projectes¦Projets¦Projekte¦
News¦Novetats¦Actualités¦Neues¦
Month¦Mes¦Mois¦Monat¦
Stacked¦Apilades¦Empilées¦Gestapelt¦
Circle¦Circular¦Cercle¦Kreis¦
None¦Cap¦Aucune¦Keines¦
Countdown¦Compte enrere¦Compte à rebours¦Countdown¦
Clock¦Rellotge¦Horloge¦Uhr¦
Both¦Tots dos¦Les deux¦Beide¦
Detailed¦Detallada¦Détaillé¦Ausführlich¦
Minimal¦Mínima¦Minimal¦Minimal¦
Chart¦Gràfic¦Graphique¦Diagramm¦
View¦Vista¦Affichage¦Ansicht¦
Alerts¦Alertes¦Alertes¦Warnungen¦
Data¦Dades¦Données¦Daten¦
About¦Quant a¦À propos¦Info¦
Progress¦Progrés¦Progression¦Fortschritt¦
Popover¦Finestreta¦Fenêtre¦Menüfenster¦
Widgets¦Ginys¦Widgets¦Widgets¦
No¦No¦Non¦Nein¦
No project¦Sense projecte¦Sans projet¦Ohne Projekt¦
Temporary¦Temporals¦Temporaires¦Temporär¦
Home folder¦Carpeta personal¦Dossier personnel¦Benutzerordner¦
No folder¦Sense carpeta¦Sans dossier¦Ohne Ordner¦
Session usage per hour. With this style, only in the panel.¦Ús de la sessió per hora. Amb aquest estil, només al tauler.¦Utilisation de la session par heure. Avec ce style, uniquement dans le tableau.¦Sitzungsnutzung pro Stunde. Mit diesem Stil nur in der Übersicht.¦
In the panel. The popover, with its current style, only shows the countdown.¦Al tauler. La finestreta, amb l'estil actual, només mostra el compte enrere.¦Dans le tableau. La fenêtre, avec son style actuel, n’affiche que le compte à rebours.¦In der Übersicht. Das Menüfenster zeigt mit dem aktuellen Stil nur den Countdown.¦
No numbers¦Sense números¦Sans chiffres¦Keine Zahlen¦
With no icon or numbers, only the Claude animation stays, still when it isn't working: you need something to click.¦Sense icona ni números només queda l'animació de Claude, quieta si no treballa: cal alguna cosa on prémer.¦Sans icône ni chiffres, il ne reste que l’animation de Claude, immobile quand il ne travaille pas : il faut pouvoir cliquer quelque part.¦Ohne Symbol und Zahlen bleibt nur die Claude-Animation, die stillsteht, wenn nicht gearbeitet wird: Es braucht etwas zum Anklicken.¦
It goes next to each percentage: pick one first.¦Va al costat de cada percentatge: tria'n un abans.¦S’affiche à côté de chaque pourcentage : choisissez-en un d’abord.¦Steht neben jedem Prozentwert: Wähle zuerst einen aus.¦
Spark¦Espurna¦Étincelle¦Funke¦
Glyphs¦Signes¦Signes¦Zeichen¦
Crab¦Cranc¦Crabe¦Krabbe¦
Orbit¦Òrbita¦Orbite¦Umlauf¦
Thinking…¦Pensant…¦Réflexion…¦Denkt nach…¦
Running command¦Executant¦Exécution¦Führt aus¦
Editing¦Editant¦Modification¦Bearbeitet¦
Writing¦Escrivint¦Écriture¦Schreibt¦
Reading¦Llegint¦Lecture¦Liest¦
Searching¦Cercant¦Recherche¦Sucht¦
On the web¦Al web¦Sur le web¦Im Web¦
Delegating¦Amb agents¦Avec des agents¦Mit Agenten¦
Planning¦Planificant¦Planification¦Plant¦
Working¦Treballant¦Au travail¦Arbeitet¦
Done¦Ha acabat¦Terminé¦Fertig¦
Needs your permission¦Espera el teu permís¦Attend votre autorisation¦Wartet auf deine Erlaubnis¦
Needs your answer¦Espera la teva resposta¦Attend votre réponse¦Wartet auf deine Antwort¦
If it takes over 1 min¦Si triga més d’1 min¦Si cela prend plus de 1 min¦Bei mehr als 1 min¦
If it takes over {0} min¦Si triga més de {0} min¦Si cela prend plus de {0} min¦Bei mehr als {0} min¦
Conversations¦Converses¦Conversations¦Unterhaltungen¦
and {0} more¦i {0} més¦et {0} de plus¦und {0} weitere¦
Open {0}¦Obre {0}¦Ouvrir {0}¦{0} öffnen¦
Claude at work¦Claude treballant¦Claude au travail¦Claude bei der Arbeit¦
Show when Claude Code is working¦Mostra si Claude Code està treballant¦Afficher quand Claude Code travaille¦Anzeigen, wenn Claude Code arbeitet¦
An animation next to the icon while it works, and an amber sign if it needs your permission or your answer. Your open conversations appear in the popover.¦Una animació al costat de la icona mentre treballa i un avís ambre si espera el teu permís o la teva resposta. Les converses obertes surten a la finestreta.¦Une animation à côté de l’icône pendant qu’il travaille, et un signe ambre s’il attend votre autorisation ou votre réponse. Vos conversations ouvertes apparaissent dans la fenêtre.¦Eine Animation neben dem Symbol, während es arbeitet, und ein gelbes Zeichen, wenn es auf deine Erlaubnis oder Antwort wartet. Deine offenen Unterhaltungen stehen im Menüfenster.¦
Animation¦Animació¦Animation¦Animation¦
Color¦Color¦Couleur¦Farbe¦
Orange¦Taronja¦Orange¦Orange¦
Match the bar¦Com la barra¦Comme la barre¦Wie die Leiste¦
Show the time¦Mostra el temps¦Afficher le temps¦Zeit anzeigen¦
How long it's been on your request.¦El que porta amb el que li has demanat.¦Le temps passé sur votre demande.¦Wie lange es schon an deiner Anfrage arbeitet.¦
Show what it's doing¦Mostra què fa¦Afficher ce qu’il fait¦Anzeigen, was es tut¦
Editing, reading, searching…¦Editant, llegint, cercant…¦Modification, lecture, recherche…¦Bearbeitet, liest, sucht…¦
Sound when it finishes¦So en acabar¦Son à la fin¦Ton, wenn es fertig ist¦
"""#
}
