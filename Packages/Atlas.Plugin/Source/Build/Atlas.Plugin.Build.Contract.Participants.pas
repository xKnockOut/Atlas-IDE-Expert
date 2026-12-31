/// <summary>Vertrag des Features Build: Teilnehmer an den Compile-Ereignissen.</summary>
/// <remarks>
/// Teilnehmer (#527) werden bei TAtlasCompileEvents (Atlas.Plugin.Build.Events) angemeldet, das sie hält und die
/// Ereignisse der IDE an sie verteilt. Wer nur einzelne Ereignisse braucht, leitet von TAtlasCompileParticipant
/// ab.</remarks>
unit Atlas.Plugin.Build.Contract.Participants;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Steps;

type
  /// <summary>Teilnehmer an den Compile-Ereignissen; nur im Hauptthread.</summary>
  IAtlasCompileParticipant = interface
    ['{7C0E5A52-3C1D-4B7E-9C55-0A8E1F4D2B63}']
    /// <summary>Ein Gruppenlauf der Art AKind beginnt.</summary>
    procedure GroupStarted(AKind: TAtlasCompileKind);
    /// <summary>Ein Gruppenlauf ist zu Ende: ASucceeded und Dauer ADurationMs.</summary>
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
    /// <summary>True bricht den Compile ab; AReason erscheint im Meldungsfenster.</summary>
    function CancelCompile(const AProject: TAtlasCompileProject; out AReason: string): Boolean;
    /// <summary>Ein Teilnehmer hat den Compile von AProject abgebrochen; AReason wie im Meldungsfenster.</summary>
    procedure CompileCancelled(const AProject: TAtlasCompileProject; const AReason: string);
    /// <summary>Der Compile von AProject beginnt.</summary>
    procedure ProjectStarted(const AProject: TAtlasCompileProject);
    /// <summary>Der Compile von AProject ist zu Ende: ASucceeded und Dauer ADurationMs.</summary>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64);
    /// <summary>Schritt dieses Teilnehmers im Ablauf des Builds von AProject (#2302): True mit AStep, wenn er einen
    /// meldet. ARan = True kurz nach seinem CancelCompile (Ergebnis Passed oder Finding; die Dauer misst der Dienst,
    /// wenn AStep.DurationMs kleiner null ist), False, wenn ein Teilnehmer davor abgebrochen hat und er nicht
    /// lief (der Dienst setzt Skipped). Ohne Rückmeldung erscheint er nicht.</summary>
    function StepReport(const AProject: TAtlasCompileProject; ARan: Boolean; out AStep: TAtlasBuildStep): Boolean;
  end;

implementation

end.
