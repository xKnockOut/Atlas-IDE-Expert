/// <summary>Vertrag des Fensters „Compilermeldungen“ zwischen Kern und IDE-Seite: Texte, Zeilen, Logik und
/// Dienste.</summary>
/// <remarks>
/// Fenster „Compilermeldungen“ (#518): Vertrag zwischen dem Kern (Atlas.IDE.Build.Messages.View: Zeilen,
/// Zusammenfassung und Verlauf aus dem Bericht von TAtlasBuildHistory) und der IDE-Seite (Hosting und Shell). Die Daten
/// (Verlauf der Builds, Bericht mit neu und behoben) liegen in Atlas.Plugin.Build.Contract.Report und ...MessageReport;
/// hier stehen die Zeilen der Listen, die Rechenschritte des Kerns (TAtlasMessagesLogic, von der Shell hereingereicht),
/// die Dienste der IDE und die Texte, die der Kern in die Zeilen setzt.</remarks>
unit Atlas.IDE.Build.Messages.Contract;

interface

{$SCOPEDENUMS ON}

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Report;

type
  /// <summary>Texte des Kerns in der Sprache der Oberfläche; Hosting.Texts liefert sie.</summary>
  TAtlasMessagesLabels = record
    /// <summary>Gruppe der Meldungen ohne Datei bzw. ohne Nummer.</summary>
    NoUnit: string;
    NoCode: string;
    Fatal: string;
    Error: string;
    Warning: string;
    Hint: string;
    /// <summary>Gruppe der behobenen Meldungen.</summary>
    FixedGroup: string;
    /// <summary>Format „Name (Anzahl)“ für den Kopf einer Gruppe.</summary>
    GroupCaption: string;
    StateNew: string;
    StateFixed: string;
    ResultOk: string;
    ResultFailed: string;
    /// <summary>Zusammenfassung ohne Vergleich: Format mit der Zahl der Meldungen.</summary>
    SummaryFirst: string;
    /// <summary>Zusammenfassung mit Vergleich: gezeigt, alle, neu, behoben, Zeit des vorigen Builds.</summary>
    SummaryCompared: string;
    /// <summary>Format für die Stelle einer Meldung: Datei, Zeile.</summary>
    Place: string;
    /// <summary>Text des Hovers über einer behobenen Meldung.</summary>
    HoverFixed: string;
    HoverNew: string;
    /// <summary>Spalte „Status“ eines wahrscheinlichen Folgefehlers (#560).</summary>
    StateFollowUp: string;
    /// <summary>Hover über einem Folgefehler: Zeile und Nummer der Ursache in derselben Datei (Format: Zeile, Nummer).
    /// </summary>
    HoverFollowUp: string;
    /// <summary>Wie HoverFollowUp, wenn die Ursache in einer anderen Datei steht (Format: Datei, Zeile, Nummer).
    /// </summary>
    HoverFollowUpIn: string;
    /// <summary>Zusatz der Zusammenfassung: Zahl der wahrscheinlichen Folgefehler.</summary>
    SummaryFollowUps: string;
    /// <summary>Text zum Schweregrad ASeverity (Fatal, Fehler, Warnung, sonst Hinweis).</summary>
    function SeverityText(ASeverity: TAtlasCompilerSeverity): string;
  end;

  TAtlasMessageRowKind = (Header, Item);

  /// <summary>Eine Zeile der Liste: Kopf einer Gruppe oder Meldung.</summary>
  TAtlasMessageRow = record
    Kind: TAtlasMessageRowKind;
    /// <summary>Kopf: „Unit1.pas (3)“; Meldung: der Text.</summary>
    Caption: string;
    Code: string;
    /// <summary>Stelle: „Unit1.pas (12)“ bzw. bei Gruppierung nach Unit nur „12“.</summary>
    Place: string;
    /// <summary>Plattformen, in denen die Meldung vorkommt.</summary>
    Targets: string;
    /// <summary>„neu“, „behoben“ oder ''.</summary>
    State: string;
    Change: TAtlasMessageChange;
    Severity: TAtlasCompilerSeverity;
    FileName: string;
    /// <summary>1-basiert; 0 ohne.</summary>
    Line: Integer;
    Column: Integer;
    /// <summary>Wahrscheinlicher Folgefehler (#560); nur gesetzt, wenn die Zeilen mit Folgefehlern gebaut wurden.
    /// </summary>
    FollowUp: Boolean;
    /// <summary>Hover-Text zum Folgefehler: „Wahrscheinlich Folgefehler von Zeile 12 (E2029).“; '' ohne.</summary>
    FollowUpText: string;
    /// <summary>Gibt es eine Stelle, zu der Atlas springen kann?</summary>
    function CanJump: Boolean;
  end;

  /// <summary>Eine Zeile des Verlaufs.</summary>
  TAtlasHistoryRow = record
    /// <summary>jjjj-mm-tt hh:nn:ss.</summary>
    Time: string;
    Target: string;
    Duration: string;
    Result: string;
    Errors: Integer;
    Warnings: Integer;
    Hints: Integer;
  end;

  /// <summary>Zeilen des Berichts: je Gruppe Kopf und Meldungen, danach die behobenen unter ihrem Kopf. AFollowUps:
  /// wahrscheinliche Folgefehler (#560) kennzeichnen.</summary>
  TAtlasMessagesRows = reference to function(const AReport: TAtlasMessageReport; const ALabels: TAtlasMessagesLabels;
    AFollowUps: Boolean): TArray<TAtlasMessageRow>;

  /// <summary>Zeilen des Verlaufs, der jüngste Build zuerst; ADecimal ist das Dezimalzeichen der Dauer.</summary>
  TAtlasMessagesHistoryRows = reference to function(const ABuilds: TArray<TAtlasBuildRecord>;
    const ALabels: TAtlasMessagesLabels; ADecimal: Char): TArray<TAtlasHistoryRow>;

  /// <summary>Zusammenfassung unter der Liste: Zahl der Meldungen, neu und behoben, Vergleich mit dem Build von …;
  /// bei AFollowUps auch die Zahl der wahrscheinlichen Folgefehler.</summary>
  TAtlasMessagesSummary = reference to function(const AReport: TAtlasMessageReport;
    const ALabels: TAtlasMessagesLabels; AFollowUps: Boolean): string;

  /// <summary>Hover über einer Meldung: Zeile mit Nummer und Text, Erklärung (#54), Stand gegenüber dem vorigen
  /// Build.</summary>
  TAtlasMessagesHover = reference to function(const ARow: TAtlasMessageRow; const AExplanation: string;
    const ALabels: TAtlasMessagesLabels): string;

  /// <summary>Name des Projekts ohne Ordner und Endung.</summary>
  TAtlasMessagesProjectName = reference to function(const AProject: string): string;

  /// <summary>Rechenschritte des Kerns, die das Fenster braucht; die Shell reicht sie herein.</summary>
  TAtlasMessagesLogic = record
    Rows: TAtlasMessagesRows;
    HistoryRows: TAtlasMessagesHistoryRows;
    Summary: TAtlasMessagesSummary;
    Hover: TAtlasMessagesHover;
    ProjectName: TAtlasMessagesProjectName;
  end;

  /// <summary>Zur Stelle springen; Zeile und Spalte 1-basiert wie in den Meldungen.</summary>
  TAtlasBuildMessagesJump = reference to procedure(const AFileName: string; ALine, AColumn: Integer);

  /// <summary>Erklärung der Meldungsnummer (#54) für den Hover: Name und Ursache; '' ohne Katalog oder ohne Eintrag.
  /// </summary>
  TAtlasBuildMessagesExplain = reference to function(const ACode: string): string;

  /// <summary>Hört auf bewertete Builds (IAtlasBuildVerdictListener) und trägt sie in den Verlauf ein.</summary>
  TAtlasBuildMessagesSink = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject; const AVerdict: TAtlasBuildVerdict);

  /// <summary>Ein Build war langsamer als der Median seiner Vergleichsbuilds (#570).</summary>
  TAtlasSlowBuildHint = reference to procedure(const ABuild: TAtlasBuildRecord;
    const AVerdict: TAtlasSlowBuildVerdict);

  /// <summary>Was nur die IDE kann bzw. der Kern rechnet; die Shell reicht es herein.</summary>
  TAtlasBuildMessagesServices = record
    Logic: TAtlasMessagesLogic;
    Jump: TAtlasBuildMessagesJump;
    Explain: TAtlasBuildMessagesExplain;
    /// <summary>Datei des aktiven Projekts der IDE; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Text einer Datei, wie der Compiler ihn sah (Editorpuffer, sonst Platte); '' ohne. Daran erkennt der
    /// Bericht, ob zwei Fehler in derselben Routine stehen (#560).</summary>
    FileText: TAtlasRoutineText;
    /// <summary>Einstellung build.dimFollowUpErrors (#560): Folgefehler zunächst abgeschwächt zeigen.</summary>
    DimFollowUps: TFunc<Boolean>;
    /// <summary>Meldung in der Meldungsansicht der IDE.</summary>
    Message: TProc<string>;
    /// <summary>Schwelle build.slowBuildPercent (#570): Prozent des Medians, ab dem ein Build als langsam gilt; 0 =
    /// aus. nil = aus.</summary>
    SlowPercent: TFunc<Integer>;
    /// <summary>Meldet einen langsamen Build; nil = niemand.</summary>
    SlowHint: TAtlasSlowBuildHint;
  end;

implementation

{ TAtlasMessageRow }

function TAtlasMessageRow.CanJump: Boolean;
begin
  Result := (Kind = TAtlasMessageRowKind.Item) and (FileName <> '') and (Line > 0) and
    (Change <> TAtlasMessageChange.Fixed);
end;

{ TAtlasMessagesLabels }

function TAtlasMessagesLabels.SeverityText(ASeverity: TAtlasCompilerSeverity): string;
begin
  case ASeverity of
    TAtlasCompilerSeverity.Fatal: Result := Fatal;
    TAtlasCompilerSeverity.Error: Result := Error;
    TAtlasCompilerSeverity.Warning: Result := Warning;
  else
    Result := Hint;
  end;
end;

end.
