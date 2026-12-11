unit Rules.Builtin.Unicode;

// Unicode-Sicherheit im Quelltext (#150):
//   bidi-control          bidirektionale Steuerzeichen (Trojan Source, CVE-2021-42574)
//   invisible-char        unsichtbare und Nullbreiten-Zeichen
//   control-char          NUL- und Steuerzeichen, U+FFFD und ungültige UTF-8-Bytes
//   confusable-identifier Bezeichner mit Zeichen, die lateinischen gleichen
//   file-encoding-unsupported  UTF-32-Datei (F2438) oder Zeichen im Code, die der Compiler
//                         nicht annimmt (E2038), etwa typografische Anführungszeichen (#1085)
//
// Konfidenz nach Ort und Art: Einbettungen und Überschreibungen
// (U+202A–U+202E, U+2066–U+2069) hoch, ausgeglichen in einem String mit
// RTL-Schrift niedrig; Richtungsmarken (U+200E, U+200F, U+061C) niedrig.
// Unsichtbare Zeichen in Strings und Kommentaren mittel, sonst hoch.
// Bezeichner mit Zeichen aus der Confusables-Liste hoch, andere Mischungen
// von Latein mit Griechisch oder Kyrillisch mittel, sonstige Nicht-ASCII-
// Zeichen niedrig.
//
// Aufeinanderfolgende Zeichen derselben Regel ergeben eine Diagnose über
// den ganzen Bereich. Korrekturen: in Strings durch #$XXXX ersetzen (Wert
// bleibt gleich), sonst entfernen; Bezeichner durch lateinische Zeichen.
//
// Text-Formulardateien (FormText) prüfen bidi-control, invisible-char und
// control-char mit: #nnnn-Folgen werden dekodiert; gemeldet wird in der
// Unit am Feld der Komponente bzw. an der Formularklasse, mit Zeile der
// Formulardatei; die Korrektur ändert die Formulardatei.
//
// Ungültige UTF-8-Bytes: control-char liest die Datei über ReadFile und
// meldet die Fehlstellen aus TFileEncoding.InvalidUtf8 mit Zeile und Spalte,
// sofern der gelesene Text dem geprüften entspricht. Eine ANSI-Datei mit
// einem zufällig gültigen UTF-8-Paar bleibt ANSI (#1327).
// U+FFFD selbst (nicht an einer Fehlstelle): im Code ein Fehler, im String
// ein Hinweis, im Kommentar nichts; dcc übersetzt beides (#1327).
//
// file-encoding-unsupported: UTF-32 erkennt die BOM der über ReadFile gelesenen Bytes; dann meldet
// control-char die Unit nicht, weil ihr Text falsch dekodiert ist. E2038 nur außerhalb von Strings,
// Kommentaren, Direktiven, asm-Blöcken und {$IF…}-Zweigen und nur für sichere Fälle: ASCII ! " ? \ ` | ~
// sowie Satz- und Sonderzeichen jenseits von ASCII (keine Buchstaben, Ziffern, Verbinder wie U+203F;
// Steuer-, Format- und Leerzeichen melden die anderen Regeln). Ein Paar Anführungszeichen auf einer
// Zeile wird zum String; einzelne Zeichen mit eindeutigem ASCII-Gegenstück (– × ≤ …) werden ersetzt.
// Eine UTF-32-Datei lässt sich nicht mit einer Textänderung umkodieren: keine Korrektur (#894).

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Registry;

/// <summary>Registriert alle Unicode-Regeln.</summary>
procedure RegisterUnicodeRules(const ARegistry: TRuleRegistry);

implementation

uses
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.FormModel,
  Rules.Derived,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Builtin.Unicode.BidiControl,
  Rules.Builtin.Unicode.InvisibleChar,
  Rules.Builtin.Unicode.ControlChar,
  Rules.Builtin.Unicode.ConfusableIdentifier,
  Rules.Builtin.Unicode.FileEncodingUnsupported,
  Rules.Builtin.Unicode.Runs;

procedure RegisterUnicodeRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TBidiControlRule.Create);
  ARegistry.Register(TInvisibleCharRule.Create);
  ARegistry.Register(TControlCharRule.Create);
  ARegistry.Register(TConfusableIdentifierRule.Create);
  ARegistry.Register(TFileEncodingUnsupportedRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Unicode', cTexts);

end.
