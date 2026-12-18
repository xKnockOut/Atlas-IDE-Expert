/// <summary>Daten des einmaligen Übersteuerns eines blockierten Builds: Frage, Antwort und Empfänger.</summary>
/// <remarks>
/// Daten des einmaligen Übersteuerns eines blockierten Builds (#2639), die Root
/// (Atlas.IDE.BuildPipeline.Pipeline.GateOverride) und Hosting (Atlas.IDE.BuildPipeline.Pipeline.Hosting.GateOverride,
/// …GateOverrideDialog) teilen: die Frage an den Benutzer, seine Antwort und wer sie bekommt.</remarks>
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

implementation

end.
