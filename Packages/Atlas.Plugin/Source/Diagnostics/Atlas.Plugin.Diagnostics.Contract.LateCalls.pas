/// <summary>Vertrag der Diagnose: Aufrufe, die ein abgemeldetes Modul noch erreicht haben.</summary>
/// <remarks>
/// Nach dem Abmelden darf nichts mehr ein Modul erreichen (Modulregel 3). Der Selbsttest „Entladen“ (#3926) zählt, was
/// trotzdem ankommt: je Art und Methode ein TAtlasLateCall. Gezählt wird in TAtlasLateCalls
/// (Atlas.Plugin.Diagnostics.LateCalls).</remarks>
unit Atlas.Plugin.Diagnostics.Contract.LateCalls;

interface

type
{$SCOPEDENUMS ON}
  /// <summary>Weg, auf dem ein Aufruf ein Modul erreicht: Eintrag aus TAtlasMainThread, Zeitgeber, Ereignis der IDE
  /// bzw. eines Fensters oder Antwort des Servers.</summary>
  TAtlasLateCallKind = (Queued, Timer, Notifier, Answer);
{$SCOPEDENUMS OFF}

  /// <summary>Späte Aufrufe derselben Methode auf demselben Weg.</summary>
  TAtlasLateCall = record
    Kind: TAtlasLateCallKind;
    /// <summary>Methode, die lief („TAtlasWelcomeFeed.Refresh“); '' ohne Namen.</summary>
    Routine: string;
    /// <summary>Wie oft sie seit dem Abmelden lief.</summary>
    Count: Integer;
  end;

implementation

end.
