/// <summary>Daten des einmaligen Übersteuerns eines blockierten Builds: Frage, Antwort und Empfänger.</summary>
/// <remarks>
/// Daten des einmaligen Übersteuerns eines blockierten Builds (#2639), die Logik
/// (Atlas.IDE.BuildPipeline.Pipeline.Internals.GateOverride) und Hosting
/// (Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride, …GateOverrideDialog) teilen: die Frage an den Benutzer,
/// seine Antwort und wer sie bekommt.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.GateOverride;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Projects.Contract.Summary;

type
{$SCOPEDENUMS ON}
  /// <summary>Wer den Build blockiert hat: die Prüfung vor dem Compile (#529), der Release-Wächter (#533) oder die
  /// Prüfung von SDK und Bereitstellung (#2659).</summary>
  TAtlasGateOverrideSource = (Gate, Release, Delivery);
  /// <summary>Antwort des Benutzers: nichts tun, einmal trotzdem bauen oder erst die Befunde ansehen.</summary>
  TAtlasGateOverrideChoice = (Cancel, BuildOnce, ShowFindings);
{$SCOPEDENUMS OFF}

  /// <summary>Was der Dialog „Build blockiert“ zeigt.</summary>
  TAtlasGateOverrideAsk = record
    Source: TAtlasGateOverrideSource;
    /// <summary>Der abgebrochene Build; Konfiguration, Plattform und Art gelten auch für den Neustart.</summary>
    Project: TAtlasCompileProject;
    /// <summary>Zahl der Befunde.</summary>
    Count: Integer;
    /// <summary>Befundarten mit Zahl, die häufigste zuerst.</summary>
    Kinds: TArray<TAtlasProjectGateKind>;
  end;

  TAtlasGateOverrideAnswer = record
    Choice: TAtlasGateOverrideChoice;
    /// <summary>Grund, nur bei BuildOnce.</summary>
    Reason: string;
  end;

  /// <summary>Empfänger der Frage: bekommt sie, nachdem die IDE den Compile abgebrochen hat.</summary>
  TAtlasGateOverrideAskProc = reference to procedure(const AAsk: TAtlasGateOverrideAsk);

  /// <summary>Erlaubnis, einen Build einmal trotz block durchzulassen, je Projekt, und der Vermerk dazu. Alle
  /// Teilnehmer teilen eine Instanz.</summary>
  IAtlasGateOverrideGrants = interface
    ['{57CF651C-52B6-4BEC-88D4-98E6D0D83B82}']
    /// <summary>Der nächste Build von AProjectFile darf trotz block laufen.</summary>
    procedure Grant(const AProjectFile: string);
    /// <summary>Gilt die Erlaubnis für AProjectFile noch?</summary>
    function Active(const AProjectFile: string): Boolean;
    /// <summary>Erlaubnis zurücknehmen (Build zu Ende, abgebrochen oder nicht gestartet).</summary>
    procedure Revoke(const AProjectFile: string);
    /// <summary>Vermerk der Entscheidung für die Projekt-Zusammenfassung; der Grund steht in einer Zeile.</summary>
    function Entry(ASource: TAtlasGateOverrideSource; AAtUtc: TDateTime; const ABranch, ACommit: string;
      const AKinds: TArray<TAtlasProjectGateKind>; const AReason: string): TAtlasProjectGateOverride;
  end;

implementation

end.
