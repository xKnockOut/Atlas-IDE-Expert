/// <summary>Regeln für Listen und Dictionaries aus den RTL-Mustern.</summary>
/// <remarks>
/// Regeln für Listen und Dictionaries aus Rules.Internals.Builtin.RtlTypePatterns (Stufe 2 aus #153, angemeldet in
/// RegisterRtlTypePatternRules):
///   stringlist-unsorted      Find oder Duplicates := dupIgnore/dupError auf einer TStringList, die in der
///                            Datei erzeugt, aber nie sortiert wird (#925)
///   dictionary-get-without-check
///                            Dict[Key] bzw. Dict.Items[Key] gelesen, ohne dass ContainsKey oder TryGetValue
///                            denselben Schlüssel vorher in der Routine geprüft hat (#933). Still bleibt die
///                            Regel, wenn die Routine das Dictionary vorher selbst füllt (Add, AddOrSetValue,
///                            Dict[K] := …) oder der Schlüssel aus Keys stammt (for K in Dict.Keys,
///                            Namen := Dict.Keys.ToArray). Felder, die die Unit an anderer Stelle füllt, sichert
///                            die Klasse selbst (#1109). Korrektur: TryGetValue mit Vorgabewert
///   delimited-text-without-strict
///                            Liste.DelimitedText := … nach Liste.Delimiter := … in derselben Routine, ohne dass
///                            StrictDelimiter gesetzt wird (#952): DelimitedText trennt dann auch an Leerzeichen.
///                            StrictDelimiter zählt in der Routine (bei Feldern in der ganzen Unit), auch über with
///                            und Typumwandlung. Still bei Parametern und Listen, die die Routine nicht selbst
///                            erzeugt.
///                            Korrektur: StrictDelimiter := True; davor
/// </remarks>
unit Rules.Internals.Builtin.RtlTypePatterns.Collections;

interface

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Builtin.RtlTypePatterns.Collections.Shared;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.RtlTypePatterns.Collections', cTexts);

end.
