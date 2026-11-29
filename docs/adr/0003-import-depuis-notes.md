# Import depuis Notes

iOS ne donne pas accès aux notes d’une autre app. Une recette notée dans Notes arrive donc par
la feuille de partage de Notes ou par le presse-papiers, puis suit `ct-extraction` comme tout
texte reçu. L’écran de correction s’affiche toujours avant l’enregistrement.

Notes peut joindre au texte de la note ses liens et ses images. L’extension accepte donc un
partage de plusieurs pièces jointes dès que l’une d’elles est un texte ou un lien web. Un
fichier seul reste refusé. L’extension lit aussi le texte porté par l’élément partagé.

Le contenu retenu est le plus long texte reçu. Il l’emporte sur un lien lorsqu’il compte au
moins deux lignes non vides : une note qui cite sa source reste une recette en texte. Un texte
d’une seule ligne, comme le titre qu’ajoute Safari, laisse le lien passer en premier. Les
marques d’objets joints (U+FFFC) sont retirées et les fins de ligne unifiées. Les cases de
liste de contrôle (`- [ ]`, `- [x]`, `☐`, `☒`, `✓`, `✔`) sont traitées comme des puces.

Les images d’une note, dont les documents numérisés, ne sont pas importées par ce chemin.
Elles restent importables par l’import photo.
