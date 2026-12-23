/// <summary>Störungen, die der Selbsttest absichtlich auslöst: Art und Angaben, als Daten.</summary>
/// <remarks>
/// Notfallpfade (Neustart des Servers, Sicherung je Funktion und je Quelle, Hänger-Sicherung) laufen sonst nur, wenn
/// es zufällig passiert. Der Selbsttest (#4013) löst die Fälle absichtlich aus; diese Unit beschreibt sie. Wer sie
/// auslöst, steht hinter IAtlasFaultInjection (Atlas.IDE.Base.Foundation.FaultInjection), wo sie wirken, in
/// Atlas.Plugin.Diagnostics.FaultPoints. Nur Werte und eine Ausnahme, keine Abläufe.</remarks>
unit Atlas.Plugin.Diagnostics.Contract.Faults;

interface

uses
  System.SysUtils;

type
{$SCOPEDENUMS ON}
  /// <summary>Art der Störung: Serverprozess hart beenden, Antworten des Servers zurückhalten, eine Datenquelle wirft,
  /// ein geschützter Aufruf einer Funktion (Zeitgeber, Notifier) wirft, ein solcher Aufruf hält den Hauptthread auf.
  /// </summary>
  TAtlasFaultKind = (ServerKill, ServerStall, ProviderThrow, TimerThrow, TimerStall);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Störung. Name: Datenquelle (ProviderThrow) bzw. Funktion wie in TAtlasFeature (TimerThrow,
  /// TimerStall), sonst leer. Ms: Dauer (ServerStall, TimerStall). Count: so viele Aufrufe trifft sie.</summary>
  TAtlasFault = record
    Kind: TAtlasFaultKind;
    Name: string;
    Ms: Integer;
    Count: Integer;
  end;

  /// <summary>Eine absichtlich ausgelöste Ausnahme. An ihrem Namen erkennt der Selbsttest im Protokoll, dass er sie
  /// selbst verursacht hat.</summary>
  EAtlasInjectedFault = class(Exception);

implementation

end.
