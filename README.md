# Night Shift

Un widget pour la barre d'[Omarchy](https://omarchy.org) qui allume et éteint l'éclairage nocturne tout seul : à heures fixes, ou du coucher au lever du soleil là où se trouve ton fuseau horaire.

## Dans la barre

- **Clic gauche** sur la lune : la carte de réglages.
- **Clic droit** : allumer ou éteindre tout de suite.
- **Au survol** : jusqu'à quand il reste allumé, ou à partir de quand il s'allume.

## La carte

- L'**interrupteur** allume ou éteint tout de suite. Ce choix tient jusqu'à la prochaine bascule prévue.
- **Manuel** : rien d'automatique.
- **Horaires** : de telle heure à telle heure, par quarts d'heure (− et +, ou la molette).
- **Soleil** : du coucher au lever, calculés chaque jour pour le lieu du fuseau horaire (la ville qui lui donne son nom, d'après la table des fuseaux de tzdata). Si le fuseau change, le calcul suit.
- **Chaleur** : de 2500 K (très chaud) à 5500 K, appliquée en direct pendant qu'on fait glisser le curseur.

## Comment ça marche

Le widget fait lui-même les bascules à l'heure prévue avec `hyprctl hyprsunset`, et vérifie toutes les 30 secondes, ce qui rattrape aussi une mise en veille. Il ne relance jamais `hyprsunset` : deux relances rapprochées le laissent sans socket, et il ne répond plus. Il écrit aussi les mêmes horaires dans `~/.config/hypr/hyprsunset.conf`, pour le démarrage de la session. En mode manuel, il ne touche pas à un fichier qu'il n'a pas écrit lui-même.

Omarchy réserve son service d'éclairage nocturne à ses propres widgets : celui-ci pilote donc `hyprsunset` directement, puis demande à Omarchy de relire l'état (`omarchy-shell nightlight refresh`) pour que `omarchy toggle nightlight` et le menu restent d'accord avec lui.

Les réglages sont rangés dans l'entrée du widget dans `~/.config/omarchy/shell.json` : `mode` (`manual`, `schedule`, `sun`), `start`, `end` (`"21:00"`) et `temperature`.

## Installer

```bash
git clone https://github.com/tomgraal/omarchy-nightshift.git ~/.config/omarchy/plugins/vifluche.nightshift
omarchy bar put vifluche.nightshift --after omarchy.indicators
```

L'indicateur d'éclairage nocturne d'Omarchy devient alors redondant. Pour le masquer en gardant les autres :

```bash
omarchy bar set omarchy.indicators items '["PasswordlessSudo","PasswordlessLogin","ScreenRecording","RemoteSession","Reminder","Dnd","StayAwake"]' --json
```

Après une modification du code, redémarre le shell (`omarchy restart shell`) : le rechargement à chaud ne recrée pas ce widget.

## Raccourcis

```bash
omarchy-shell vifluche.nightshift toggle   # ouvrir ou fermer la carte
omarchy-shell vifluche.nightshift light    # allumer ou éteindre tout de suite
```

## Tests

```bash
node tests/model.test.js
```

Ils couvrent le calcul du soleil (Paris en décembre et en juin, la nuit polaire), la lecture de la table des fuseaux, les horaires qui passent minuit et le fichier écrit pour hyprsunset.
