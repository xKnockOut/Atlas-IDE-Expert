### Behoben
- Prüfregeln: Fehlalarme aus einem großen Projekt mit Delphi- und Free-Pascal-Zweigen behoben.
  - Klassen, deren Teile aus Include-Dateien stammen, zeigen alle Mitglieder (`default-property-invalid`, `override-target-missing`).
  - Inaktive Zweige zählen auch in der IDE nicht mehr (`uses-order-hides-type`, `winapi-uses-missing`, `deprecated-symbol`, `unused-uses`); `undefined-conditional` kennt die Symbole von Free Pascal und Lazarus, `method-without-self` beachtet Self im Zweig des anderen Compilers.
  - Hilfsroutinen, die immer eine Ausnahme auslösen, beenden den Weg (`use-after-free`, `catch-all-without-raise`, `thread-execute-without-except`).
  - `component-fixed-pixels` erkennt Skalierungsroutinen am Namen, `component-setter-without-invalidate` das Neuzeichnen in eigenen Methoden, `component-default-mismatch` Konstanten.
  - `security-insecure-http` meldet keine XML-Namensräume und Dokumenttypen, `security-hardcoded-credential` keine Schlüsselwörter.
  - Besitz: `field-not-freed`, `owned-field-free-unclear`, `local-object-not-freed`, `field-overwritten-without-free` und `event-handler-not-unhooked` erkennen Übergabe an Basisklasse und Elternknoten, spätere Freigaben und Einmal-Schalter.
  - Sperren und Warteschlange: `lock-without-finally`, `field-lock-inconsistent`, `queue-nil-in-package`.
  - Einzelfälle in `format-without-settings`, `string-concat-in-loop`, `loop-invariant-call`, `variant-null-to-scalar`, `line-break-split-replace`, `release-build-events`, `type-mismatch`, `managed-type-raw-memory`, `message-handler-without-inherited` und `unreachable-code`.
