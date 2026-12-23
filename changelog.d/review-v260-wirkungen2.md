### Behoben
- Hover „Wirkungen“: Zugriffe auf VCL-Eigenschaften ohne Empfänger (`Caption := …`) und in `with` zählen als VCL-Zugriff; bisher stand dort „kein VCL“
- Hover „Wirkungen“: Funktionen ohne Klammern (`S := LadeText;`) und die Getter und Setter von Eigenschaften werden verfolgt; was darin blockiert, steht jetzt in der Zeile
- Hover „Wirkungen“: „kein VCL“ entfällt, wenn sich ein Name nicht auflösen lässt oder eine aufgerufene Routine keinen lesbaren Rumpf hat (`external`, `asm`)
- Hover „Wirkungen“: Einen HTTP-Client nur anzulegen oder freizugeben gilt nicht mehr als Netzzugriff
