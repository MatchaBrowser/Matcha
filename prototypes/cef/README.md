# Prototype CEF (tâche 15.1)

Prototype jetable, hors du projet Xcode : une page Chromium (CEF, style Alloy) dans une vue AppKit à nous, comme la carte de
Matcha, et les essais qui décident de la suite de la phase 15 (`.claude/CHROMIUM.md`) :

- le style obtenu quand la page vit dans notre vue (Chrome demandé, Alloy attendu) ;
- un monde isolé créé par le protocole DevTools (`Page.addScriptToEvaluateOnNewDocument`, `worldName`) dont le script
  envoie un message à l'app (`Runtime.addBinding`, `executionContextName`), avec son cadre (WB1) ;
- la réponse de l'app dans ce monde (`Runtime.evaluate` sur son contexte) ;
- la page ne voit ni le destinataire ni le monde (WB2) ;
- les cadres : même origine (`srcdoc`) et d'un autre site (processus à part, `Target.setAutoAttach`).

```bash
prototypes/cef/build.sh        # télécharge CEF dans build/cef si besoin, compile, lance, affiche les résultats
```
