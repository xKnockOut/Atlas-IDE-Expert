/// <summary>Builds auf Auftrag: Auftrag, Ergebnis samt Compilermeldungen und Rückruf.</summary>
/// <remarks>
/// Builds auf Auftrag (#261, #1888) ohne Open Tools API: Auftrag, Ergebnis samt Compilermeldungen und Rückruf.
/// Gemeinsame Daten des Läufers (Modul Build-Pipeline), des Eingangs der KI-Assistenten und des Vertrags
/// Atlas.IDE.Base.Foundation.BuildRequests; ein Typ je Rückruf, sonst E2010 unter Delphi 12.
/// </remarks>
unit Atlas.Plugin.Build.Contract.Requests;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  /// <summary>Ein Build-Auftrag.</summary>
  TAtlasBuildRequest = record
    Id: string;
    /// <summary>Absoluter Pfad der .dproj.</summary>
    Project: string;
    /// <summary>Make, Build oder Check.</summary>
    Kind: TAtlasCompileKind;
    /// <summary>'' = aktive Konfiguration bzw. Plattform der IDE.</summary>
    Configuration: string;
    Platform: string;
    /// <summary>Projektgruppe (.groupproj), die der Eingang öffnet, wenn Project nicht offen ist (#1904); '' =
    /// nur das Projekt öffnen.</summary>
    Group: string;
    /// <summary>Project nur für diesen Build öffnen und danach wieder schließen; das aktive Projekt bleibt
    /// (#3932).</summary>
    Temporary: Boolean;
  end;

  /// <summary>Ergebnis eines Builds auf Auftrag.</summary>
  TAtlasBuildReport = record
    /// <summary>Projekt, Art, Konfiguration und Plattform des Laufs.</summary>
    Project: TAtlasCompileProject;
    Succeeded: Boolean;
    DurationMs: Int64;
    /// <summary>Ortszeit des Endes.</summary>
    FinishedAt: TDateTime;
    Messages: TArray<TAtlasCompilerMessage>;
  end;

  /// <summary>Ende eines Auftrags; AError &lt;&gt; '' = nicht gebaut (Grund), sonst Ergebnis in AReport.</summary>
  TAtlasBuildDoneProc = reference to procedure(const AReport: TAtlasBuildReport; const AError: string);

implementation

end.
