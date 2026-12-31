/// <summary>Zeilen der Schrittübersicht eines Builds, die Logik und Hosting teilen: Zeilen mit Zeichen und die
/// Ansicht.</summary>
/// <remarks>
/// Zeilen der Schrittübersicht eines Builds (#2302), die Logik
/// (Atlas.IDE.BuildPipeline.Pipeline.Providers.StepOverview, die Entscheidungen) und Hosting
/// (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Steps und .Summary, Texte und Ausgabe) teilen: die Zeilen mit ihrem
/// Zeichen und die Ansicht, die die Shell aus den Schritten eines Builds baut.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Contract.StepOverview;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Steps;


type
{$SCOPEDENUMS ON}
  /// <summary>Passed = ✓, Finding = ! (lief mit Befund weiter), Failed = ✗ (hat abgebrochen), NotRun = ·.</summary>
  TAtlasStepMark = (Passed, Finding, Failed, NotRun);
{$SCOPEDENUMS OFF}

  TAtlasStepRow = record
    Mark: TAtlasStepMark;
    /// <summary>Kennung, Name in der Sprache der Oberfläche und Kurztext des Schritts; bei NotRun die des ersten
    /// nicht gelaufenen.</summary>
    Id: string;
    Name: string;
    Text: string;
    /// <summary>Dauer in ms; kleiner null: nicht gemessen.</summary>
    DurationMs: Int64;
    /// <summary>Erste Fundstelle (Datei, Zeile und Spalte 1-basiert); '' und 0 ohne.</summary>
    FileName: string;
    Line: Integer;
    Column: Integer;
    /// <summary>Nur bei NotRun: Namen aller nicht gelaufenen Schritte, durch Komma getrennt.</summary>
    Names: string;
  end;

  TAtlasStepRows = TArray<TAtlasStepRow>;

  /// <summary>Was die Zusammenfassung vom Ablauf zeigt; Logik entscheidet, Hosting schreibt.</summary>
  TAtlasStepView = record
    Rows: TAtlasStepRows;
    /// <summary>Zeigt die Zusammenfassung den Ablauf?</summary>
    Shown: Boolean;
    /// <summary>Offen (die Zeilen stehen im Meldungsfenster) oder eingeklappt unter einer Kopfzeile.</summary>
    Open: Boolean;
    /// <summary>Atlas lehnt den Build ab (build.zeroHints oder build.warningsAsErrors): Die Zusammenfassung steht
    /// auch mit build.summary aus und holt die Gruppe nach vorn.</summary>
    Rejected: Boolean;
    /// <summary>Zahl der Schritte und Summe der gemessenen Dauern für die Kopfzeile des eingeklappten Ablaufs.
    /// </summary>
    Count: Integer;
    TotalMs: Int64;
  end;

  /// <summary>Ansicht des Ablaufs nach einem Abbruch von AProject; die Shell baut sie aus den Schritten der
  /// Ereignisse (Logik entscheidet).</summary>
  TAtlasStepViewOfFunc = reference to function(const AProject: TAtlasCompileProject): TAtlasStepView;
  /// <summary>Zeigt den Ablauf eines abgebrochenen Builds im Meldungsfenster.</summary>
  TAtlasStepShowProc = reference to procedure(const AView: TAtlasStepView);

  /// <summary>Ansicht des Ablaufs eines Builds aus den Schritten seiner Teilnehmer.</summary>
  IAtlasStepOverview = interface
    ['{262BC15B-A674-4390-8241-E4B527CD4B47}']
    /// <summary>Ansicht für die Zusammenfassung eines bewerteten Builds (ASummary = build.summary).</summary>
    function View(const ASteps: TAtlasBuildSteps; ASummary: Boolean;
      const AVerdict: TAtlasBuildVerdict): TAtlasStepView;
    /// <summary>Ansicht nach einem Abbruch vor dem Compile: immer gezeigt und offen.</summary>
    function CancelledView(const ASteps: TAtlasBuildSteps): TAtlasStepView;
  end;

implementation

end.
