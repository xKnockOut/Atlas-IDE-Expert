/// <summary>Regeln für Speicher und Lebensdauer verwalteter Typen aus den RTL-Mustern.</summary>
/// <remarks>
/// Regeln für Speicher und Lebensdauer verwalteter Typen aus Rules.Internals.Builtin.RtlTypePatterns (Stufe 2 aus
/// #153, angemeldet in
/// RegisterRtlTypePatternRules):
///   managed-type-raw-memory  FillChar, ZeroMemory, Move, CopyMemory, GetMem oder FreeMem auf Variablen,
///                            deren Typ Strings, Interfaces, dynamische Arrays oder Variants enthält
///                            (#921). Records und Aliasse werden in der Datei und im Index aufgelöst. Still bleibt
///                            FillChar(P^, …, 0) direkt nach New(P) bzw. GetMem(P, …): Das ist frischer Speicher.
///   threadvar-managed        threadvar mit verwaltetem Typ: Delphi finalisiert ihn am Thread-Ende
///                            nicht (#922)
///   pchar-of-temporary       PChar(S + '.bak'), PChar(IntToStr(N)) … in einer Variablen, einem Feld oder
///                            Result gemerkt bzw. an PostMessage übergeben (#923): der temporäre String
///                            ist nach der Anweisung weg
///   createprocess-readonly-commandline
///                            CreateProcess(W) bzw. CreateProcessAsUser(W) mit PChar(…) als Befehlszeile, die auf
///                            schreibgeschützten Speicher zeigen kann (#955): Literal oder Konstante, Verkettung aus
///                            genau einem Literal und einem Wert (ist er leer, bleibt das Literal), eine Variable mit
///                            einer solchen letzten Zuweisung ohne UniqueString danach, ein String-Parameter (mittlere
///                            Konfidenz). CreateProcessW schreibt in den Puffer. Korrektur: lokale Kopie mit
///                            UniqueString bzw. UniqueString(Variable) vor der Anweisung
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Memory;

interface

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.RtlTypePatterns.Memory.Shared;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.RtlTypePatterns.Memory', cTexts);

end.
