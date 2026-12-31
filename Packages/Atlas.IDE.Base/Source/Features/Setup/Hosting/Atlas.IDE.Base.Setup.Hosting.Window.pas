/// <summary>Fenster „Atlas-Einrichtung“: je Prüfung Punkt, Text, Einzelheit und Knopf zum Beheben.</summary>
/// <remarks>
/// Fenster „Atlas-Einrichtung“ (#625), reine VCL: oben
/// Titel und „5 von 6 erledigt“, darunter je Prüfung ein farbiger Punkt
/// (grün, gelb, rot), der Text, gedämpft die Einzelheit (z. B. „AtlasServer
/// 0.1.0“) und rechts der Knopf, der das Problem behebt oder erklärt. Unter
/// dem Index steht je Projekt der Gruppe eine Unterzeile mit ihrem Stand
/// (#619): Name, ein schmaler Balken und rechts Prozent und Stufe bzw.
/// „wartet“ (#2142). „Warum?“ zeigt die Erklärung im Fenster, „Ganze Liste“ zeigt sie und öffnet über OnFix den
/// Bericht aller Index-Lücken (#2993), die übrigen Knöpfe rufen
/// OnFix. Unten der Einstieg „Probier es aus: Strg+Leertaste in einer
/// Methode“, „Beim Start zeigen …“ (ui.setupChecklist), „Bericht kopieren“,
/// „Erneut prüfen“ und „Schließen“. Das Fenster ist nicht modal; es zeigt, was
/// SetResults bekommt, und schließt mit Esc. Texte in der Sprache der IDE aus
/// Befund und Werten der Prüfung (TAtlasSetupResult).
/// Basis ist TAtlasDialog: Dialogschrift, IDE-Thema an Knöpfen und Häkchen,
/// neue Farben bei jedem Themenwechsel. Die Breite lässt sich ziehen (Knöpfe
/// rechts, Hinweis bricht neu um), die Höhe folgt dem Inhalt bis zur Höhe des
/// Arbeitsbereichs; passen die Zeilen nicht (viele Projekte), rollen sie
/// zwischen Kopf und Fuß mit Mausrad, Bildlaufleiste und Bild auf/ab. Nach
/// einem Wechsel der Bildschirmauflösung ordnet das Fenster sich neu an.</remarks>
unit Atlas.IDE.Base.Setup.Hosting.Window;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Framework.Setup.Checklist,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Texte der Einrichtung in der Sprache der IDE aus Befund und Werten der Prüfung.</summary>
  TAtlasSetupTexts = class
  public
    /// <summary>Hauptzeile einer Prüfung, z. B. „Server gefunden, gestartet, Version passt“.</summary>
    class function ResultText(const AResult: TAtlasSetupResult): string; static;
    /// <summary>Gedämpfte Einzelheit hinter dem Text, z. B. „AtlasServer 0.1.0“; '' ohne.</summary>
    class function DetailText(const AResult: TAtlasSetupResult): string; static;
    /// <summary>Unterzeile je Projekt für den Bericht, z. B. „Kunden: fertig“, „Lager: 62 % · Suchpfade“.</summary>
    class function ProjectText(const AProject: TAtlasSetupProject): string; static;
    /// <summary>Stand ohne Namen: „fertig“, „fehlt im Index“, „62 % · Suchpfade“, „18 % · wartet“ (#2142).
    /// </summary>
    class function ProjectStatus(const AProject: TAtlasSetupProject): string; static;
    /// <summary>Füllung des Balkens in Prozent: fertig 100, im Aufbau sein Prozent, sonst -1 (kein Balken).</summary>
    class function ProjectBar(const AProject: TAtlasSetupProject): Integer; static;
    /// <summary>Farbe des Punkts zum Stand des Projekts AProject.</summary>
    class function ProjectState(const AProject: TAtlasSetupProject): TAtlasStatusState; static;
    /// <summary>Beschriftung des Knopfs; '' für None.</summary>
    class function FixCaption(AFix: TAtlasSetupFix): string; static;
    /// <summary>Erklärung zu „Warum?“; sonst die Hauptzeile.</summary>
    class function WhyText(const AResult: TAtlasSetupResult): string; static;
    /// <summary>„5 von 6 erledigt“.</summary>
    class function ProgressText(const AResults: TArray<TAtlasSetupResult>): string; static;
    /// <summary>Zeilen für den Bericht (#108): je Prüfung Text mit Einzelheit, darunter die Projekte.</summary>
    class function ReportLines(const AResults: TArray<TAtlasSetupResult>): TArray<TAtlasSetupReportLine>; static;
  end;

  /// <summary>Gezeichnete Zeile: Prüfung (Project = -1) oder Projekt darunter; Top in der Rollfläche.</summary>
  TAtlasSetupLine = record
    Result_: Integer;
    Project: Integer;
    Top: Integer;
    Height: Integer;
  end;

  /// <summary>Lage nach dem Layout: Zeilen, Hinweis und Fußzeile.</summary>
  TAtlasSetupGeometry = record
    Lines: TArray<TAtlasSetupLine>;
    /// <summary>Breite der Zeilen: Fenster ohne Bildlaufleiste.</summary>
    RowsWidth: Integer;
    NoteTop: Integer;
    NoteHeight: Integer;
    FooterTop: Integer;
    /// <summary>Layout läuft; die Größenänderungen darin ordnen nicht erneut an.</summary>
    Arranging: Boolean;
    /// <summary>Rest der Mausraddrehung unter einem Pixel.</summary>
    WheelRest: Integer;
  end;

  TAtlasSetupEvents = record
    Fix: TProc<TAtlasSetupResult>;
    Copy: TProc;
    Recheck: TProc;
    ShowAtStart: TProc<Boolean>;
  end;

  /// <summary>Feste Steuerelemente: Rollfläche der Zeilen und die Fußzeile.</summary>
  TAtlasSetupParts = record
    Rows: TScrollBox;
    RowsSurface: TPaintBox;
    CopyButton: TButton;
    RecheckButton: TButton;
    CloseButton: TButton;
    ShowAtStart: TCheckBox;
  end;

  TAtlasSetupWindow = class(TAtlasDialog)
  private
    FColors: TAtlasColors;
    FResults: TArray<TAtlasSetupResult>;
    FGeometry: TAtlasSetupGeometry;
    FFixButtons: TArray<TButton>;
    FParts: TAtlasSetupParts;
    FTryKey: string;
    FNote: string;
    FUpdating: Boolean;
    FEvents: TAtlasSetupEvents;
    /// <summary>Knopf zum Beheben der Prüfung AIndex; nil ohne.</summary>
    function FixButton(AIndex: Integer): TButton;
    /// <summary>Neuer Knopf ACaption in der Fußleiste.</summary>
    function NewButton(const ACaption: string): TButton;
    /// <summary>Zeichnet die Zeilen in der Rollfläche.</summary>
    procedure RowsPaint(Sender: TObject);
    /// <summary>Ordnet Zeilen und Knöpfe an.</summary>
    procedure Layout;
    /// <summary>Knopf zum Beheben geklickt: meldet die Prüfung.</summary>
    procedure FixClick(Sender: TObject);
    /// <summary>Kopieren, Erneut prüfen und Schließen.</summary>
    procedure FooterClick(Sender: TObject);
    /// <summary>Kästchen, ob das Fenster beim Start erscheint, geklickt.</summary>
    procedure ShowAtStartClick(Sender: TObject);
    /// <summary>Schließen versteckt das Fenster nur.</summary>
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    /// <summary>Mausrad rollt die Zeilen, auch wenn ein Knopf den Fokus hat.</summary>
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure Resize; override;
    /// <summary>Farben des neuen Themas holen und neu zeichnen.</summary>
    procedure ThemeChanged; override;
  public
    /// <summary>Fenster in den Farben AColors.</summary>
    constructor CreateSetup(AOwner: TComponent; const AColors: TAtlasColors);
    /// <summary>Prüfungen setzen (auch bei offenem Fenster); Knöpfe und Höhe folgen.</summary>
    procedure SetResults(const AResults: TArray<TAtlasSetupResult>);
    /// <summary>Übernimmt die Farben AColors.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Taste für den Einstieg „Probier es aus“, z. B. „Strg+Leertaste“.</summary>
    procedure SetTryKey(const AKey: string);
    /// <summary>Häkchen „Beim Start zeigen …“ setzen, ohne OnShowAtStart auszulösen.</summary>
    procedure SetShowAtStart(AValue: Boolean);
    /// <summary>Hinweis über der Fußzeile (Erklärung, „Bericht in der Zwischenablage“); '' blendet ihn aus.</summary>
    procedure ShowNote(const AText: string);
    /// <summary>Gezeigte Ergebnisse.</summary>
    property Results: TArray<TAtlasSetupResult> read FResults;
    /// <summary>Hinweis unten.</summary>
    property Note: string read FNote;
    /// <summary>Taste zum Ausprobieren der Vervollständigung.</summary>
    property TryKey: string read FTryKey;
    /// <summary>Zum Testen: Knopf der Prüfung AIndex (unsichtbar ohne Knopf).</summary>
    property FixButtons[AIndex: Integer]: TButton read FixButton;
    /// <summary>Knopf zum Kopieren des Berichts.</summary>
    property CopyButton: TButton read FParts.CopyButton;
    /// <summary>Knopf zum erneuten Prüfen.</summary>
    property RecheckButton: TButton read FParts.RecheckButton;
    /// <summary>Knopf zum Schließen.</summary>
    property CloseButton: TButton read FParts.CloseButton;
    /// <summary>Kästchen, ob das Fenster beim Start erscheint.</summary>
    property ShowAtStartBox: TCheckBox read FParts.ShowAtStart;
    /// <summary>Knopf einer Prüfung außer „Warum?“ (das erklärt das Fenster selbst).</summary>
    property OnFix: TProc<TAtlasSetupResult> read FEvents.Fix write FEvents.Fix;
    /// <summary>Kopiert den Bericht.</summary>
    property OnCopy: TProc read FEvents.Copy write FEvents.Copy;
    /// <summary>Prüft erneut.</summary>
    property OnRecheck: TProc read FEvents.Recheck write FEvents.Recheck;
    /// <summary>Wahl geändert, ob das Fenster beim Start erscheint.</summary>
    property OnShowAtStart: TProc<Boolean> read FEvents.ShowAtStart write FEvents.ShowAtStart;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  Atlas.Plugin.Status.Signal,
  Atlas.Vcl.Controls.StatusDot,
  Atlas.Vcl.Controls.PaintSurface,
  System.Math,
  Atlas.Vcl.Theme.Service,
  Atlas.Plugin.Diagnostics.GridLayout,
  Atlas.IDE.Base.Framework.Setup.Extensions,
  Atlas.IDE.Base.Setup.Hosting.Texts;

const
  /// <summary>Kleinste Innenbreite des Fensters, logische Pixel.</summary>
  cMinClientWidth = 620;
  /// <summary>Fußzeile, logische Pixel: Rand, Abstand der Knöpfe, Höhe und Innenrand eines Knopfs, Abstand von der
  /// Trennlinie, Häkchen (Versatz nach unten, Höhe, kleinste Breite, Abstand zu den Knöpfen).</summary>
  cFooterMargin = 12;
  cFooterGap = 8;
  /// <summary>Knöpfe der Fußzeile: Bericht kopieren, Erneut prüfen, Schließen.</summary>
  cFooterButtons = 3;
  cFooterButtonHeight = 25;
  cFooterButtonPadding = 24;
  cFooterTop = 10;
  cCheckOffset = 4;
  cCheckHeight = 19;
  cCheckMinWidth = 80;
  cCheckGap = 24;
  /// <summary>Kästchen des Häkchens samt Abstand zum Text, logische Pixel.</summary>
  cCheckBoxWidth = 24;
  /// <summary>Zeilen, logische Pixel: Innenrand und kleinste Höhe einer Zeile, Innenrand der Unterzeile und des
  /// Kopfs, Höhe des Fußes, Rand links und rechts, Mitte und Radius der Punkte, Beginn des Texts.</summary>
  cRowPadding = 12;
  cMinRowHeight = 31;
  /// <summary>So viele Zeilen bleiben auch auf einem niedrigen Bildschirm sichtbar.</summary>
  cMinVisibleRows = 3;
  cSubRowPadding = 4;
  cHeaderPadding = 4;
  cButtonsHeight = 44;
  cEdge = 12;
  cDotCenter = 20;
  cDotRadius = 5;
  cProjectDotCenter = 40;
  cProjectDotRadius = 3;
  cTextLeft = 34;
  /// <summary>Knopf der Korrektur in einer Zeile: Innenrand, kleinste Breite, Höhe, Abstand zum Text.</summary>
  cFixButtonPadding = 24;
  cFixButtonMinWidth = 90;
  cFixButtonHeight = 25;
  cFixButtonGap = 8;
  /// <summary>Erklärung unter der Liste: Abstand oben, Rand links und rechts, Innenrand.</summary>
  cNoteGap = 4;
  cNoteMargin = 20;
  cNotePadding = 8;
  /// <summary>Abstand zwischen Text und Einzelheit einer Zeile, logische Pixel.</summary>
  cDetailGap = 10;
  cBytesPerMegabyte = 1024 * 1024;
  cGapReasonLast = 4;
  /// <summary>Hauptzeile je Befund; Varianten (Einheiten, gewonnene Tasten) wählt ResultTextId.</summary>
  cResultTexts: array[TAtlasSetupFinding] of TAtlasSetupTextId = (TAtlasSetupTextId.SetupServerReady,
    TAtlasSetupTextId.SetupServerMissing, TAtlasSetupTextId.SetupServerNotStarted,
    TAtlasSetupTextId.SetupServerStarting, TAtlasSetupTextId.SetupServerStopped, TAtlasSetupTextId.SetupServerFailed,
    TAtlasSetupTextId.SetupServerVersionUnknown, TAtlasSetupTextId.SetupServerVersionMismatch,
    TAtlasSetupTextId.SetupServerVersionCustom,
    TAtlasSetupTextId.SetupDelphiReady, TAtlasSetupTextId.SetupDelphiNoProject, TAtlasSetupTextId.SetupDelphiUnknown,
    TAtlasSetupTextId.SetupIndexReady, TAtlasSetupTextId.SetupIndexBuilding, TAtlasSetupTextId.SetupIndexIncomplete,
    TAtlasSetupTextId.SetupIndexNoServer, TAtlasSetupTextId.SetupIndexNoProjects, TAtlasSetupTextId.SetupLibraryReady,
    TAtlasSetupTextId.SetupLibraryMissing, TAtlasSetupTextId.SetupLibraryPending, TAtlasSetupTextId.SetupLibraryUnknown,
    TAtlasSetupTextId.SetupErrorInsightAtlas, TAtlasSetupTextId.SetupErrorInsightIde,
    TAtlasSetupTextId.SetupErrorInsightDuplicate, TAtlasSetupTextId.SetupErrorInsightNone,
    TAtlasSetupTextId.SetupErrorInsightRestart, TAtlasSetupTextId.SetupKeysReady, TAtlasSetupTextId.SetupKeysConflict,
    TAtlasSetupTextId.SetupExtensionsNone, TAtlasSetupTextId.SetupExtensionsOverlap,
    TAtlasSetupTextId.SetupIndexGapsReady, TAtlasSetupTextId.SetupIndexGapsSome,
    TAtlasSetupTextId.SetupIndexGapsUnknown);
  /// <summary>Befunde, deren Hauptzeile Werte der Prüfung einsetzt.</summary>
  cFormattedResults = [TAtlasSetupFinding.ServerVersionMismatch, TAtlasSetupFinding.ServerVersionCustom,
    TAtlasSetupFinding.DelphiReady, TAtlasSetupFinding.DelphiNoProject, TAtlasSetupFinding.IndexReady,
    TAtlasSetupFinding.IndexBuilding, TAtlasSetupFinding.IndexIncomplete, TAtlasSetupFinding.KeysConflict,
    TAtlasSetupFinding.ExtensionsOverlap, TAtlasSetupFinding.IndexGapsSome];
  /// <summary>Grund einer Lücke (#2993) wie im JSON des Servers und sein Text; ein anderer Name bekommt
  /// SetupGapUnknownReason.</summary>
  cGapReasons: array[0..cGapReasonLast] of string = ('notOnPaths', 'compiledOnly', 'excluded', 'parseError',
    'building');
  cGapReasonTexts: array[0..cGapReasonLast] of TAtlasSetupTextId = (TAtlasSetupTextId.SetupGapNotOnPaths,
    TAtlasSetupTextId.SetupGapCompiledOnly, TAtlasSetupTextId.SetupGapExcluded, TAtlasSetupTextId.SetupGapParseError,
    TAtlasSetupTextId.SetupGapBuilding);
  /// <summary>Zeile je Überschneidung mit einer anderen Erweiterung (#3380).</summary>
  cOverlapTexts: array[TAtlasExtensionOverlap] of TAtlasSetupTextId = (TAtlasSetupTextId.SetupOverlapCnPackStructure,
    TAtlasSetupTextId.SetupOverlapCnPackBrackets, TAtlasSetupTextId.SetupOverlapCnPackCompletion,
    TAtlasSetupTextId.SetupOverlapMmxStructure, TAtlasSetupTextId.SetupOverlapCastaliaCompletion,
    TAtlasSetupTextId.SetupOverlapCodeInsightPlusCompletion);

function ToColor(AColor: TAtlasColor): TColor;
begin
  Result := TColor(AColor);
end;

function Arg(const AResult: TAtlasSetupResult; AIndex: Integer): string;
begin
  Result := '';
  if AIndex <= High(AResult.Args) then
  begin
    Result := AResult.Args[AIndex];
  end;
end;

/// <summary>Text der Hauptzeile; AFormatted, wenn er Werte der Prüfung einsetzt.</summary>
function ResultTextId(const AResult: TAtlasSetupResult; out AFormatted: Boolean): TAtlasSetupTextId;
begin
  Result := cResultTexts[AResult.Finding];
  AFormatted := AResult.Finding in cFormattedResults;
  if (AResult.Finding = TAtlasSetupFinding.IndexReady) and (Arg(AResult, 1) <> '') then
  begin
    Result := TAtlasSetupTextId.SetupIndexReadyUnits;
  end
  else if (AResult.Finding = TAtlasSetupFinding.KeysReady) and (StrToIntDef(Arg(AResult, 0), 0) > 0) then
  begin
    Result := TAtlasSetupTextId.SetupKeysReadyWins;
    AFormatted := True;
  end;
end;

/// <summary>Erklärung der Überschneidungen (#3380): Einleitung und eine Zeile je Überschneidung aus Args (ab 1).
/// </summary>
function OverlapsText(const AResult: TAtlasSetupResult): string;
var
  mIndex, mOrd: Integer;
begin
  Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyExtensions);
  for mIndex := 1 to High(AResult.Args) do
  begin
    mOrd := StrToIntDef(AResult.Args[mIndex], -1);
    if (mOrd >= Ord(Low(TAtlasExtensionOverlap))) and (mOrd <= Ord(High(TAtlasExtensionOverlap))) then
    begin
      Result := Result + sLineBreak + '- ' + TAtlasSetupStrings.Text(cOverlapTexts[TAtlasExtensionOverlap(mOrd)]);
    end;
  end;
end;

/// <summary>Text zum Grund einer Lücke (#2993).</summary>
function GapReasonText(const AReason: string): string;
var
  mIndex: Integer;
begin
  Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupGapUnknownReason);
  for mIndex := Low(cGapReasons) to High(cGapReasons) do
  begin
    if cGapReasons[mIndex] = AReason then
    begin
      Result := TAtlasSetupStrings.Text(cGapReasonTexts[mIndex]);
      Break;
    end;
  end;
end;

/// <summary>Erklärung der Index-Lücken (#2993): Einleitung, eine Zeile je genannter Unit aus Args (ab 1, je drei
/// Werte: Unit, Grund, Nutzer) und der Hinweis auf die ganze Liste.</summary>
function GapsText(const AResult: TAtlasSetupResult): string;
const
  cValuesPerGap = 3;
var
  mIndex: Integer;
begin
  Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyIndexGaps);
  mIndex := 1;
  while mIndex + cValuesPerGap - 1 <= High(AResult.Args) do
  begin
    Result := Result + sLineBreak + '- ' + TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupGapLine,
      [AResult.Args[mIndex], GapReasonText(AResult.Args[mIndex + 1]), AResult.Args[mIndex + 2]]);
    Inc(mIndex, cValuesPerGap);
  end;
  Result := Result + sLineBreak + sLineBreak + TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyIndexGapsMore);
end;

{ TAtlasSetupTexts }

class function TAtlasSetupTexts.ResultText(const AResult: TAtlasSetupResult): string;
var
  mId: TAtlasSetupTextId;
  mFormatted: Boolean;
begin
  mId := ResultTextId(AResult, mFormatted);
  if mFormatted then
  begin
    Result := TAtlasSetupStrings.Fmt(mId, [Arg(AResult, 0), Arg(AResult, 1), Arg(AResult, 2)]);
  end
  else
  begin
    Result := TAtlasSetupStrings.Text(mId);
  end;
end;

class function TAtlasSetupTexts.DetailText(const AResult: TAtlasSetupResult): string;
var
  mBytes: Int64;
begin
  Result := '';
  case AResult.Finding of
    TAtlasSetupFinding.ServerReady:
      Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupServerVersion, [Arg(AResult, 0)]);
    TAtlasSetupFinding.ServerFailed:
      Result := Arg(AResult, 0);
    TAtlasSetupFinding.DelphiReady:
      Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupDelphiPlatform, [Arg(AResult, 1)]);
    TAtlasSetupFinding.IndexBuilding:
      if Arg(AResult, 2) <> '' then
      begin
        Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupIndexPercent, [Arg(AResult, 2)]);
      end;
    TAtlasSetupFinding.LibraryReady:
      begin
        mBytes := StrToInt64Def(Arg(AResult, 0), 0);
        Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupLibrarySize,
          [FormatFloat('0.0', mBytes / cBytesPerMegabyte, FormatSettings)]);
      end;
  else
    // Übrige Werte bewusst ohne Wirkung.
  end;
end;

class function TAtlasSetupTexts.ProjectText(const AProject: TAtlasSetupProject): string;
begin
  Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupProjectLine, [AProject.Name, ProjectStatus(AProject)]);
end;

/// <summary>Prozent und Stufe bzw. „wartet“ eines Projekts im Aufbau; '' ohne beides.</summary>
function BuildingStatus(const AIndexing: TAtlasSetupIndexing): string;
const
  cStages: array[TAtlasSetupIndexStage] of TAtlasSetupTextId = (TAtlasSetupTextId.SetupProjectBuilding,
    TAtlasSetupTextId.SetupStageProjectFiles, TAtlasSetupTextId.SetupStageSearchPaths,
    TAtlasSetupTextId.SetupStageLibrary);
var
  mStage: string;
begin
  Result := '';
  if AIndexing.Percent >= 0 then
  begin
    Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupIndexPercent, [IntToStr(AIndexing.Percent)]);
  end;
  mStage := '';
  if AIndexing.Waiting then
  begin
    mStage := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupStageWaiting);
  end
  else if AIndexing.Stage <> TAtlasSetupIndexStage.Unknown then
  begin
    mStage := TAtlasSetupStrings.Text(cStages[AIndexing.Stage]);
  end;
  if (Result <> '') and (mStage <> '') then
  begin
    Result := Result + ' · ';
  end;
  Result := Result + mStage;
end;

class function TAtlasSetupTexts.ProjectStatus(const AProject: TAtlasSetupProject): string;
begin
  case AProject.State of
    TAtlasSetupProjectState.Done:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupProjectDone);
    TAtlasSetupProjectState.Building:
      begin
        Result := BuildingStatus(AProject.Indexing);
        if Result = '' then
        begin
          Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupProjectBuilding);
        end;
      end;
  else
    Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupProjectMissing);
  end;
end;

class function TAtlasSetupTexts.ProjectBar(const AProject: TAtlasSetupProject): Integer;
begin
  Result := -1;
  case AProject.State of
    TAtlasSetupProjectState.Done:
      Result := 100;
    TAtlasSetupProjectState.Building:
      if AProject.Indexing.Percent >= 0 then
      begin
        Result := Min(AProject.Indexing.Percent, 100);
      end
      else
      begin
        Result := 0;
      end;
  else
    // Fehlt im Index: kein Balken, nur der Text.
  end;
end;

class function TAtlasSetupTexts.ProjectState(const AProject: TAtlasSetupProject): TAtlasStatusState;
begin
  case AProject.State of
    TAtlasSetupProjectState.Done:
      Result := TAtlasStatusState.Green;
    TAtlasSetupProjectState.Building:
      Result := TAtlasStatusState.Yellow;
  else
    Result := TAtlasStatusState.Red;
  end;
end;

class function TAtlasSetupTexts.FixCaption(AFix: TAtlasSetupFix): string;
begin
  case AFix of
    TAtlasSetupFix.Explain:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixExplain);
    TAtlasSetupFix.ChooseServerPath:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixChoosePath);
    TAtlasSetupFix.UseBundledServer:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixUseBundled);
    TAtlasSetupFix.StartServer:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixStart);
    TAtlasSetupFix.RestartServer:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixRestart);
    TAtlasSetupFix.RebuildIndex:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixRebuild);
    TAtlasSetupFix.BuildLibraryCache:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixBuildLibrary);
    TAtlasSetupFix.DisableErrorInsight:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixDisableErrorInsight);
    TAtlasSetupFix.EnableErrorInsight:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixEnableErrorInsight);
    TAtlasSetupFix.OpenKeyConflicts:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixKeys);
    TAtlasSetupFix.ShowIndexGaps:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupFixShowGaps);
  else
    Result := '';
  end;
end;

class function TAtlasSetupTexts.WhyText(const AResult: TAtlasSetupResult): string;
begin
  case AResult.Finding of
    TAtlasSetupFinding.ServerStarting:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyServerStarting);
    TAtlasSetupFinding.ServerVersionUnknown:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyServerVersion);
    TAtlasSetupFinding.DelphiNoProject:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyDelphiNoProject);
    TAtlasSetupFinding.DelphiUnknown:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyDelphiUnknown);
    TAtlasSetupFinding.IndexBuilding:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyIndexBuilding);
    TAtlasSetupFinding.IndexNoProjects:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyIndexNoProjects);
    TAtlasSetupFinding.LibraryPending:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyLibraryPending);
    TAtlasSetupFinding.ErrorInsightRestart:
      Result := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupWhyErrorInsightRestart);
    TAtlasSetupFinding.ExtensionsOverlap:
      Result := OverlapsText(AResult);
    TAtlasSetupFinding.IndexGapsSome:
      Result := GapsText(AResult);
  else
    Result := ResultText(AResult);
  end;
end;

class function TAtlasSetupTexts.ProgressText(const AResults: TArray<TAtlasSetupResult>): string;
var
  mDone, mTotal: Integer;
begin
  TAtlasSetupChecklist.Progress(AResults, mDone, mTotal);
  Result := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupProgress, [mDone, mTotal]);
end;

class function TAtlasSetupTexts.ReportLines(const AResults: TArray<TAtlasSetupResult>):
  TArray<TAtlasSetupReportLine>;
var
  mItem: TAtlasSetupResult;
  mProject: TAtlasSetupProject;
  mText: string;
begin
  Result := nil;
  for mItem in AResults do
  begin
    mText := ResultText(mItem);
    if DetailText(mItem) <> '' then
    begin
      mText := mText + ' (' + DetailText(mItem) + ')';
    end;
    Result := Result + [TAtlasSetupReportLine.Create(mItem.State, mText, False)];
    for mProject in mItem.Projects do
    begin
      Result := Result + [TAtlasSetupReportLine.Create(ProjectState(mProject), ProjectText(mProject), True)];
    end;
  end;
end;

type
  /// <summary>Höhen der Zeilen in der Fensterschrift.</summary>
  TAtlasSetupMetrics = record
    Window: TAtlasSetupWindow;
    function RowHeight: Integer;
    function SubRowHeight: Integer;
    function HeaderHeight: Integer;
    function ButtonsHeight: Integer;
  end;

  /// <summary>Layout: Knöpfe und Zeilen je Prüfung, Hinweis, Fußzeile.</summary>
  TAtlasSetupArranger = record
    Window: TAtlasSetupWindow;
    Metrics: TAtlasSetupMetrics;
    procedure EnsureFixButtons;
    /// <summary>Innenbreite, bei der kein Text abgeschnitten wird (#2372): Zeilen samt Knopf, Fußzeile samt Häkchen;
    /// höchstens die Breite des Arbeitsbereichs.</summary>
    function ContentWidth: Integer;
    /// <summary>Höhe aller Zeilen.</summary>
    function RowsHeight: Integer;
    /// <summary>Höhe, die Kopf, Hinweis und Fußzeile im Arbeitsbereich für die Zeilen lassen; ordnet den Hinweis für
    /// die jetzige Breite an.</summary>
    function AvailableRowsHeight: Integer;
    /// <summary>Verbreitert das Fenster auf mindestens AMinWidth.</summary>
    procedure EnsureWidth(AMinWidth: Integer);
    /// <summary>Rollfläche unter dem Kopf mit höchstens AMaxHeight; liefert die Unterkante.</summary>
    function Rows(AMaxHeight: Integer): Integer;
    /// <summary>Zeilen und ihre Knöpfe in der Rollfläche.</summary>
    procedure Lines;
    procedure Note(ATop: Integer);
    procedure Footer;
  end;

  /// <summary>Zeichnen: Kopf, Zeilen, Hinweis und Einstieg „Probier es aus“.</summary>
  TAtlasSetupPainter = record
    Window: TAtlasSetupWindow;
    Metrics: TAtlasSetupMetrics;
    /// <summary>Zeichenfläche der Zeilen; Kopf, Hinweis und Einstieg zeichnen aufs Fenster.</summary>
    RowsCanvas: TCanvas;
    procedure Dot(const ACenter: TPoint; ARadius: Integer; AState: TAtlasStatusState);
    procedure Header;
    /// <summary>Breite der Namen und des Stands über alle Projekte von AItem.</summary>
    procedure ProjectColumns(const AItem: TAtlasSetupResult; out ANameWidth, AStatusWidth: Integer);
    procedure Bar(const AArea: TRect; APercent: Integer);
    procedure ProjectLine(const ALine: TAtlasSetupLine; const AItem: TAtlasSetupResult);
    procedure ResultLine(const ALine: TAtlasSetupLine; const AItem: TAtlasSetupResult);
    procedure Note;
    procedure TryIt;
  end;

{ TAtlasSetupMetrics }

function TAtlasSetupMetrics.RowHeight: Integer;
begin
  Window.Canvas.Font := Window.Font;
  Result := Max(Window.Canvas.TextHeight('Wg') + Window.ScaleValue(cRowPadding), Window.ScaleValue(cMinRowHeight));
end;

function TAtlasSetupMetrics.SubRowHeight: Integer;
begin
  Window.Canvas.Font := Window.Font;
  Result := Window.Canvas.TextHeight('Wg') + Window.ScaleValue(cSubRowPadding);
end;

function TAtlasSetupMetrics.HeaderHeight: Integer;
begin
  Result := RowHeight + Window.ScaleValue(cHeaderPadding);
end;

function TAtlasSetupMetrics.ButtonsHeight: Integer;
begin
  Result := Window.ScaleValue(cButtonsHeight);
end;

{ TAtlasSetupArranger }

procedure TAtlasSetupArranger.EnsureFixButtons;
var
  mButton: TButton;
  mIndex: Integer;
begin
  // Je Prüfung ein Knopf; überzählige ausblenden. Die übrigen behalten ihren Fokus, sonst rollte die Fläche zu dem
  // Knopf, der ihn bekommt.
  while Length(Window.FFixButtons) < Length(Window.FResults) do
  begin
    mButton := TButton.Create(Window);
    mButton.Parent := Window.FParts.Rows;
    mButton.Tag := Length(Window.FFixButtons);
    mButton.OnClick := Window.FixClick;
    Window.FFixButtons := Window.FFixButtons + [mButton];
  end;
  for mIndex := Length(Window.FResults) to High(Window.FFixButtons) do
  begin
    Window.FFixButtons[mIndex].Visible := False;
  end;
end;

function TAtlasSetupArranger.ContentWidth: Integer;
var
  mItem: TAtlasSetupResult;
  mFix, mDetail: string;
  mLine, mButtons: Integer;
begin
  Result := Window.ScaleValue(cMinClientWidth);
  for mItem in Window.FResults do
  begin
    mLine := Window.ScaleValue(cTextLeft + cEdge) + Window.Canvas.TextWidth(TAtlasSetupTexts.ResultText(mItem));
    mDetail := TAtlasSetupTexts.DetailText(mItem);
    if mDetail <> '' then
    begin
      Inc(mLine, Window.ScaleValue(cDetailGap) + Window.Canvas.TextWidth(mDetail));
    end;
    mFix := TAtlasSetupTexts.FixCaption(mItem.Fix);
    if mFix <> '' then
    begin
      Inc(mLine, Window.ScaleValue(cFixButtonGap) + Max(Window.Canvas.TextWidth(mFix) +
        Window.ScaleValue(cFixButtonPadding), Window.ScaleValue(cFixButtonMinWidth)));
    end;
    Result := Max(Result, mLine);
  end;
  mButtons := cFooterButtons * (Max(Max(Window.Canvas.TextWidth(Window.FParts.CopyButton.Caption),
    Window.Canvas.TextWidth(Window.FParts.RecheckButton.Caption)),
    Window.Canvas.TextWidth(Window.FParts.CloseButton.Caption)) + Window.ScaleValue(cFooterButtonPadding)) +
    (cFooterButtons - 1) * Window.ScaleValue(cFooterGap);
  Result := Max(Result, Window.ScaleValue(2 * cFooterMargin + cCheckBoxWidth + cCheckGap) +
    Window.Canvas.TextWidth(Window.FParts.ShowAtStart.Caption) + mButtons);
  Result := Min(Result, Window.Monitor.WorkareaRect.Width - (Window.Width -
    Window.ClientWidth));
end;

function TAtlasSetupArranger.RowsHeight: Integer;
var
  mItem: TAtlasSetupResult;
begin
  Result := 0;
  for mItem in Window.FResults do
  begin
    Inc(Result, Metrics.RowHeight + Integer(Length(mItem.Projects)) * Metrics.SubRowHeight);
  end;
end;

function TAtlasSetupArranger.AvailableRowsHeight: Integer;
begin
  Note(0);
  Result := Window.Monitor.WorkareaRect.Height - (Window.Height - Window.ClientHeight) - Metrics.HeaderHeight -
    Window.FGeometry.FooterTop - Metrics.RowHeight - Metrics.ButtonsHeight;
  Result := Max(Result, cMinVisibleRows * Metrics.RowHeight);
end;

procedure TAtlasSetupArranger.EnsureWidth(AMinWidth: Integer);
begin
  if Window.ClientWidth < AMinWidth then
  begin
    Window.ClientWidth := AMinWidth;
  end;
end;

function TAtlasSetupArranger.Rows(AMaxHeight: Integer): Integer;
var
  mHeight, mShown: Integer;
begin
  mHeight := RowsHeight;
  mShown := Min(mHeight, AMaxHeight);
  Window.FGeometry.RowsWidth := Window.ClientWidth;
  if mShown < mHeight then
  begin
    Dec(Window.FGeometry.RowsWidth, GetSystemMetrics(SM_CXVSCROLL));
  end;
  Window.FParts.Rows.SetBounds(0, Metrics.HeaderHeight, Window.ClientWidth, mShown);
  Window.FParts.RowsSurface.Height := mHeight;
  Lines;
  Result := Metrics.HeaderHeight + mShown;
end;

procedure TAtlasSetupArranger.Lines;
var
  mIndex, mProject, mWidth, mTop: Integer;
  mLine: TAtlasSetupLine;
  mButton: TButton;
  mText: string;
begin
  Window.FGeometry.Lines := nil;
  mTop := 0;
  for mIndex := 0 to High(Window.FResults) do
  begin
    mLine.Result_ := mIndex;
    mLine.Project := -1;
    mLine.Top := mTop;
    mLine.Height := Metrics.RowHeight;
    Window.FGeometry.Lines := Window.FGeometry.Lines + [mLine];
    mButton := Window.FFixButtons[mIndex];
    mText := TAtlasSetupTexts.FixCaption(Window.FResults[mIndex].Fix);
    mButton.Caption := mText;
    mButton.Visible := mText <> '';
    mWidth := Max(Window.Canvas.TextWidth(mText) + Window.ScaleValue(cFixButtonPadding),
      Window.ScaleValue(cFixButtonMinWidth));
    // Kinder einer gerollten Fläche liegen um die Rollposition höher. Je Knopf neu lesen: Rückt der bisher unterste
    // nach oben, wird die Fläche kürzer und die VCL rollt mit.
    mButton.SetBounds(Window.FGeometry.RowsWidth - mWidth - Window.ScaleValue(cEdge),
      mTop - Window.FParts.Rows.VertScrollBar.Position + (mLine.Height - Window.ScaleValue(cFixButtonHeight)) div 2,
      mWidth, Window.ScaleValue(cFixButtonHeight));
    Inc(mTop, mLine.Height);
    for mProject := 0 to High(Window.FResults[mIndex].Projects) do
    begin
      mLine.Project := mProject;
      mLine.Top := mTop;
      mLine.Height := Metrics.SubRowHeight;
      Window.FGeometry.Lines := Window.FGeometry.Lines + [mLine];
      Inc(mTop, mLine.Height);
    end;
  end;
end;

procedure TAtlasSetupArranger.Note(ATop: Integer);
var
  mArea: TRect;
begin
  // Erklärung bzw. Hinweis, umbrochen.
  Window.FGeometry.NoteTop := ATop + Window.ScaleValue(cNoteGap);
  Window.FGeometry.NoteHeight := 0;
  if Window.FNote <> '' then
  begin
    mArea := Rect(0, 0, Window.ClientWidth - Window.ScaleValue(2 * cNoteMargin), 0);
    DrawText(Window.Canvas.Handle, PChar(Window.FNote), -1, mArea, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Window.FGeometry.NoteHeight := mArea.Height + Window.ScaleValue(cNotePadding);
  end;
  Window.FGeometry.FooterTop := Window.FGeometry.NoteTop + Window.FGeometry.NoteHeight + Window.ScaleValue(cNoteGap);
end;

procedure TAtlasSetupArranger.Footer;
var
  mBottom, mWidth, mHeight, mGap: Integer;
begin
  Window.ClientHeight := Window.FGeometry.FooterTop + Metrics.RowHeight + Metrics.ButtonsHeight;
  mBottom := Window.ClientHeight - Metrics.ButtonsHeight + Window.ScaleValue(cFooterTop);
  mHeight := Window.ScaleValue(cFooterButtonHeight);
  mGap := Window.ScaleValue(cFooterGap);
  mWidth := Max(Max(Window.Canvas.TextWidth(Window.FParts.CopyButton.Caption),
    Window.Canvas.TextWidth(Window.FParts.RecheckButton.Caption)),
    Window.Canvas.TextWidth(Window.FParts.CloseButton.Caption)) + Window.ScaleValue(cFooterButtonPadding);
  Window.FParts.CloseButton.SetBounds(Window.ClientWidth - mWidth - Window.ScaleValue(cFooterMargin), mBottom, mWidth,
    mHeight);
  Window.FParts.RecheckButton.SetBounds(Window.FParts.CloseButton.Left - mWidth - mGap, mBottom, mWidth, mHeight);
  Window.FParts.CopyButton.SetBounds(Window.FParts.RecheckButton.Left - mWidth - mGap, mBottom, mWidth, mHeight);
  Window.FParts.ShowAtStart.SetBounds(Window.ScaleValue(cFooterMargin), mBottom + Window.ScaleValue(cCheckOffset),
    Max(Window.ScaleValue(cCheckMinWidth), Window.FParts.CopyButton.Left - Window.ScaleValue(cCheckGap)),
    Window.ScaleValue(cCheckHeight));
end;

{ TAtlasSetupPainter }

procedure TAtlasSetupPainter.Dot(const ACenter: TPoint; ARadius: Integer; AState: TAtlasStatusState);
begin
  // Signalfarbe mit Rand (#1255), nicht die Textfarben Add/Warn/Error.
  TAtlasStatusDot.Paint(RowsCanvas, TAtlasStatusDot.AroundCenter(ACenter, ARadius),
    TAtlasStatusSignal.ForState(Window.FColors.Signals, AState));
end;

procedure TAtlasSetupPainter.Header;
var
  mPart: TRect;
  mText: string;
begin
  // Kopf: Titel und Fortschritt.
  Window.Canvas.Brush.Style := bsClear;
  mPart := Rect(Window.ScaleValue(cEdge), 0, Window.ClientWidth - Window.ScaleValue(cEdge), Metrics.HeaderHeight);
  Window.Canvas.Font.Style := [fsBold];
  Window.Canvas.Font.Color := ToColor(Window.FColors.Text);
  mText := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupTitle);
  DrawText(Window.Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  Window.Canvas.Font.Style := [];
  Window.Canvas.Font.Color := ToColor(Window.FColors.Muted);
  mText := TAtlasSetupTexts.ProgressText(Window.FResults);
  DrawText(Window.Canvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_RIGHT or DT_NOPREFIX);
  Window.Canvas.Pen.Color := ToColor(Window.FColors.Line);
  Window.Canvas.MoveTo(0, Metrics.HeaderHeight - Window.ScaleValue(2));
  Window.Canvas.LineTo(Window.ClientWidth, Metrics.HeaderHeight - Window.ScaleValue(2));
end;

const
  /// <summary>Unterzeile je Projekt (#2142), in Pixeln bei 96 dpi: Beginn des Namens, Rand rechts, Abstand
  /// zwischen den Spalten, halbe Höhe und Mindestbreite des Balkens.</summary>
  cProjectLeft = 50;
  cProjectRight = 12;
  cProjectGap = 10;
  cBarHalfHeight = 3;
  cBarMinWidth = 24;
  /// <summary>Der Name nimmt höchstens diesen Teil der Breite neben Punkt und Rändern.</summary>
  cNameShare = 3;

procedure TAtlasSetupPainter.ProjectColumns(const AItem: TAtlasSetupResult; out ANameWidth, AStatusWidth: Integer);
var
  mProject: TAtlasSetupProject;
begin
  // Gleiche Spalten für alle Projekte einer Prüfung: Name höchstens ein Drittel, Stand so breit wie nötig.
  ANameWidth := 0;
  AStatusWidth := 0;
  for mProject in AItem.Projects do
  begin
    ANameWidth := Max(ANameWidth, RowsCanvas.TextWidth(mProject.Name));
    AStatusWidth := Max(AStatusWidth, RowsCanvas.TextWidth(TAtlasSetupTexts.ProjectStatus(mProject)));
  end;
  ANameWidth := Min(ANameWidth, (Window.FGeometry.RowsWidth - Window.ScaleValue(cProjectLeft + cProjectRight)) div
    cNameShare);
end;

procedure TAtlasSetupPainter.Bar(const AArea: TRect; APercent: Integer);
var
  mFill: TRect;
begin
  // Schmaler Balken (#2142): Spur in der Linienfarbe, fertig grün, im Aufbau in der Akzentfarbe.
  RowsCanvas.Pen.Style := psClear;
  RowsCanvas.Brush.Style := bsSolid;
  RowsCanvas.Brush.Color := ToColor(Window.FColors.Line);
  RowsCanvas.Rectangle(AArea.Left, AArea.Top, AArea.Right + 1, AArea.Bottom + 1);
  if APercent > 0 then
  begin
    mFill := AArea;
    mFill.Right := AArea.Left + MulDiv(AArea.Width, APercent, 100);
    if APercent >= 100 then
    begin
      RowsCanvas.Brush.Color :=
        ToColor(TAtlasStatusSignal.ForState(Window.FColors.Signals, TAtlasStatusState.Green).Fill);
    end
    else
    begin
      RowsCanvas.Brush.Color := ToColor(Window.FColors.Accent);
    end;
    RowsCanvas.Rectangle(mFill.Left, mFill.Top, mFill.Right + 1, mFill.Bottom + 1);
  end;
  RowsCanvas.Pen.Style := psSolid;
end;

procedure TAtlasSetupPainter.ProjectLine(const ALine: TAtlasSetupLine; const AItem: TAtlasSetupResult);
var
  mProject: TAtlasSetupProject;
  mPart: TRect;
  mNameWidth, mStatusWidth, mLeft, mRight, mMiddle, mBar: Integer;
  mText: string;
begin
  // Unterzeile je Projekt (#619): kleiner Punkt, Name, Balken, rechts Prozent und Stufe (#2142).
  mProject := AItem.Projects[ALine.Project];
  Dot(Point(Window.ScaleValue(cProjectDotCenter), ALine.Top + ALine.Height div 2), Window.ScaleValue(cProjectDotRadius),
    TAtlasSetupTexts.ProjectState(mProject));
  RowsCanvas.Font.Color := ToColor(Window.FColors.Muted);
  ProjectColumns(AItem, mNameWidth, mStatusWidth);
  mLeft := Window.ScaleValue(cProjectLeft);
  mRight := Window.FGeometry.RowsWidth - Window.ScaleValue(cProjectRight);
  RowsCanvas.Brush.Style := bsClear;
  mPart := Rect(mLeft, ALine.Top, mLeft + mNameWidth, ALine.Top + ALine.Height);
  DrawText(RowsCanvas.Handle, PChar(mProject.Name), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
    DT_END_ELLIPSIS);
  mText := TAtlasSetupTexts.ProjectStatus(mProject);
  mPart := Rect(Max(mRight - mStatusWidth, mLeft + mNameWidth), ALine.Top, mRight, ALine.Top + ALine.Height);
  DrawText(RowsCanvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
    DT_END_ELLIPSIS);
  mBar := TAtlasSetupTexts.ProjectBar(mProject);
  mMiddle := ALine.Top + ALine.Height div 2;
  mPart := Rect(mLeft + mNameWidth + Window.ScaleValue(cProjectGap), mMiddle - Window.ScaleValue(cBarHalfHeight),
    mRight - mStatusWidth - Window.ScaleValue(cProjectGap), mMiddle + Window.ScaleValue(cBarHalfHeight));
  if (mBar >= 0) and (mPart.Width >= Window.ScaleValue(cBarMinWidth)) then
  begin
    Bar(mPart, mBar);
  end;
end;

procedure TAtlasSetupPainter.ResultLine(const ALine: TAtlasSetupLine; const AItem: TAtlasSetupResult);
var
  mPart: TRect;
  mText, mDetail: string;
  mRight: Integer;
  mButton: TButton;
begin
  Dot(Point(Window.ScaleValue(cDotCenter), ALine.Top + ALine.Height div 2), Window.ScaleValue(cDotRadius), AItem.State);
  RowsCanvas.Brush.Style := bsClear;
  mRight := Window.FGeometry.RowsWidth - Window.ScaleValue(cEdge);
  mButton := Window.FixButton(ALine.Result_);
  if (mButton <> nil) and mButton.Visible then
  begin
    mRight := mButton.Left - Window.ScaleValue(cFixButtonGap);
  end;
  mPart := Rect(Window.ScaleValue(cTextLeft), ALine.Top, mRight, ALine.Top + ALine.Height);
  mText := TAtlasSetupTexts.ResultText(AItem);
  RowsCanvas.Font.Color := ToColor(Window.FColors.Text);
  DrawText(RowsCanvas.Handle, PChar(mText), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
    DT_END_ELLIPSIS);
  mDetail := TAtlasSetupTexts.DetailText(AItem);
  mPart.Left := mPart.Left + RowsCanvas.TextWidth(mText) + Window.ScaleValue(cDetailGap);
  if (mDetail <> '') and (mPart.Left < mPart.Right) then
  begin
    RowsCanvas.Font.Color := ToColor(Window.FColors.Muted);
    DrawText(RowsCanvas.Handle, PChar(mDetail), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or
      DT_END_ELLIPSIS);
  end;
end;

procedure TAtlasSetupPainter.Note;
var
  mPart: TRect;
begin
  // Erklärung bzw. Hinweis.
  if Window.FNote = '' then
  begin
    Exit;
  end;
  mPart := Rect(Window.ScaleValue(cNoteMargin), Window.FGeometry.NoteTop + Window.ScaleValue(cNoteGap),
    Window.ClientWidth - Window.ScaleValue(cNoteMargin), Window.FGeometry.NoteTop + Window.FGeometry.NoteHeight);
  Window.Canvas.Font.Color := ToColor(Window.FColors.Muted);
  DrawText(Window.Canvas.Handle, PChar(Window.FNote), -1, mPart, DT_WORDBREAK or DT_NOPREFIX);
end;

procedure TAtlasSetupPainter.TryIt;
var
  mPart: TRect;
  mText, mBefore, mAfter, mKey: string;
  mKeyAt, mTop: Integer;
begin
  // Einstieg: „Probier es aus: Strg+Leertaste in einer Methode“, die Taste fett.
  mTop := Window.FGeometry.FooterTop;
  mKey := Window.FTryKey;
  Window.Canvas.Pen.Color := ToColor(Window.FColors.Line);
  Window.Canvas.MoveTo(0, mTop);
  Window.Canvas.LineTo(Window.ClientWidth, mTop);
  mText := TAtlasSetupStrings.Fmt(TAtlasSetupTextId.SetupTryIt, [mKey]);
  mKeyAt := Pos(mKey, mText);
  mBefore := mText;
  mAfter := '';
  if mKeyAt > 0 then
  begin
    mBefore := Copy(mText, 1, mKeyAt - 1);
    mAfter := Copy(mText, mKeyAt + Length(mKey), MaxInt);
  end;
  mPart := Rect(Window.ScaleValue(cEdge), mTop, Window.ClientWidth - Window.ScaleValue(cEdge),
    mTop + Metrics.RowHeight);
  Window.Canvas.Font.Color := ToColor(Window.FColors.Text);
  DrawText(Window.Canvas.Handle, PChar(mBefore), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  if mKeyAt > 0 then
  begin
    mPart.Left := mPart.Left + Window.Canvas.TextWidth(mBefore);
    Window.Canvas.Font.Style := [fsBold];
    DrawText(Window.Canvas.Handle, PChar(mKey), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
    mPart.Left := mPart.Left + Window.Canvas.TextWidth(mKey);
    Window.Canvas.Font.Style := [];
    DrawText(Window.Canvas.Handle, PChar(mAfter), -1, mPart, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX);
  end;
end;

{ TAtlasSetupWindow }

constructor TAtlasSetupWindow.CreateSetup(AOwner: TComponent; const AColors: TAtlasColors);
begin
  inherited CreateDialog(AOwner, TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupTitle), cMinClientWidth);
  FColors := AColors;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  KeyPreview := True;
  DoubleBuffered := True;
  Color := ToColor(FColors.Surface);
  OnClose := FormClose;
  FParts.Rows := TScrollBox.Create(Self);
  FParts.Rows.Parent := Self;
  FParts.Rows.BorderStyle := bsNone;
  FParts.Rows.HorzScrollBar.Visible := False;
  FParts.Rows.VertScrollBar.Tracking := True;
  FParts.RowsSurface := TAtlasPaintSurface.Create(Self);
  FParts.RowsSurface.Parent := FParts.Rows;
  FParts.RowsSurface.Align := alTop;
  FParts.RowsSurface.OnPaint := RowsPaint;
  FParts.CopyButton := NewButton(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupCopy));
  FParts.RecheckButton := NewButton(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupRecheck));
  FParts.CloseButton := NewButton(TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupClose));
  FParts.CloseButton.Cancel := True;
  FParts.ShowAtStart := TCheckBox.Create(Self);
  FParts.ShowAtStart.Parent := Self;
  FParts.ShowAtStart.Caption := TAtlasSetupStrings.Text(TAtlasSetupTextId.SetupShowAtStart);
  FParts.ShowAtStart.Checked := True;
  FParts.ShowAtStart.OnClick := ShowAtStartClick;
  FTryKey := 'Strg+Leertaste';
  Layout;
end;

function TAtlasSetupWindow.FixButton(AIndex: Integer): TButton;
begin
  Result := nil;
  if (AIndex >= 0) and (AIndex <= High(FFixButtons)) then
  begin
    Result := FFixButtons[AIndex];
  end;
end;

procedure TAtlasSetupWindow.RowsPaint(Sender: TObject);
var
  mPainter: TAtlasSetupPainter;
  mLine: TAtlasSetupLine;
  mClip: TRect;
begin
  mPainter.Window := Self;
  mPainter.Metrics.Window := Self;
  mPainter.RowsCanvas := FParts.RowsSurface.Canvas;
  mPainter.RowsCanvas.Font := Font;
  mPainter.RowsCanvas.Brush.Style := bsSolid;
  mPainter.RowsCanvas.Brush.Color := ToColor(FColors.Surface);
  mPainter.RowsCanvas.FillRect(FParts.RowsSurface.ClientRect);
  mClip := mPainter.RowsCanvas.ClipRect;
  for mLine in FGeometry.Lines do
  begin
    // Beim Rollen nur die sichtbaren Zeilen zeichnen.
    if (mLine.Top >= mClip.Bottom) or (mLine.Top + mLine.Height <= mClip.Top) then
    begin
      Continue;
    end;
    if mLine.Project >= 0 then
    begin
      mPainter.ProjectLine(mLine, FResults[mLine.Result_]);
    end
    else
    begin
      mPainter.ResultLine(mLine, FResults[mLine.Result_]);
    end;
  end;
end;

procedure TAtlasSetupWindow.Paint;
var
  mPainter: TAtlasSetupPainter;
begin
  inherited;
  mPainter.Window := Self;
  mPainter.Metrics.Window := Self;
  Canvas.Font := Font;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ToColor(FColors.Surface);
  Canvas.FillRect(ClientRect);
  mPainter.Header;
  mPainter.Note;
  mPainter.TryIt;
  Canvas.Pen.Color := ToColor(FColors.Line);
  Canvas.MoveTo(0, ClientHeight - mPainter.Metrics.ButtonsHeight);
  Canvas.LineTo(ClientWidth, ClientHeight - mPainter.Metrics.ButtonsHeight);
  Canvas.Brush.Style := bsSolid;
end;

procedure TAtlasSetupWindow.KeyDown(var Key: Word; Shift: TShiftState);
var
  mPage: Integer;
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
    Exit;
  end;
  if Key in [VK_PRIOR, VK_NEXT] then
  begin
    mPage := FParts.Rows.ClientHeight;
    if Key = VK_PRIOR then
    begin
      mPage := -mPage;
    end;
    FParts.Rows.VertScrollBar.Position := FParts.Rows.VertScrollBar.Position + mPage;
    Key := 0;
    Exit;
  end;
  inherited;
end;

function TAtlasSetupWindow.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  mMetrics: TAtlasSetupMetrics;
  mBar: TControlScrollBar;
  mBefore: Integer;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then
  begin
    Exit;
  end;
  mMetrics.Window := Self;
  mBar := FParts.Rows.VertScrollBar;
  mBefore := mBar.Position;
  mBar.Position := mBefore + TAtlasGridLayout.WheelPixels(FGeometry.WheelRest, WheelDelta, Mouse.WheelScrollLines,
    mMetrics.SubRowHeight, FParts.Rows.ClientHeight);
  Result := mBar.Position <> mBefore;
end;

procedure TAtlasSetupWindow.Resize;
begin
  inherited;
  // Im Konstruktor ändert schon CreateDialog die Größe, bevor es die Knöpfe gibt.
  if FParts.ShowAtStart = nil then
  begin
    Exit;
  end;
  Layout;
end;

procedure TAtlasSetupWindow.ThemeChanged;
begin
  SetColors(TAtlasUiTheme.Colors);
end;

function TAtlasSetupWindow.NewButton(const ACaption: string): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := ACaption;
  Result.OnClick := FooterClick;
end;

procedure TAtlasSetupWindow.Layout;
var
  mArranger: TAtlasSetupArranger;
  mMinWidth, mRowsHeight, mOldHeight: Integer;
begin
  if FGeometry.Arranging then
  begin
    Exit;
  end;
  FGeometry.Arranging := True;
  try
    mArranger.Window := Self;
    mArranger.Metrics.Window := Self;
    Canvas.Font := Font;
    // Breite bleibt, wie der Benutzer sie gezogen hat; die Höhe folgt dem Inhalt, soweit der Bildschirm reicht.
    mOldHeight := Height;
    Constraints.MinWidth := 0;
    Constraints.MinHeight := 0;
    Constraints.MaxHeight := 0;
    mMinWidth := mArranger.ContentWidth;
    mArranger.EnsureWidth(mMinWidth);
    mArranger.EnsureFixButtons;
    mRowsHeight := mArranger.AvailableRowsHeight;
    if mArranger.RowsHeight > mRowsHeight then
    begin
      mMinWidth := Min(mMinWidth + GetSystemMetrics(SM_CXVSCROLL), Monitor.WorkareaRect.Width - (Width - ClientWidth));
      mArranger.EnsureWidth(mMinWidth);
      mRowsHeight := mArranger.AvailableRowsHeight;
    end;
    mArranger.Note(mArranger.Rows(mRowsHeight));
    mArranger.Footer;
    Constraints.MinWidth := Width - ClientWidth + mMinWidth;
    Constraints.MinHeight := Height;
    Constraints.MaxHeight := Height;
    // Ein gewachsenes Fenster ragte sonst unten aus dem Bildschirm.
    if Visible and (Height > mOldHeight) then
    begin
      MakeFullyVisible(Monitor);
    end;
  finally
    FGeometry.Arranging := False;
  end;
  Invalidate;
  FParts.Rows.Invalidate;
end;

procedure TAtlasSetupWindow.FixClick(Sender: TObject);
var
  mIndex: Integer;
  mItem: TAtlasSetupResult;
begin
  mIndex := TButton(Sender).Tag;
  if (mIndex < 0) or (mIndex > High(FResults)) then
  begin
    Exit;
  end;
  mItem := FResults[mIndex];
  if mItem.Fix = TAtlasSetupFix.Explain then
  begin
    ShowNote(TAtlasSetupTexts.WhyText(mItem));
    Exit;
  end;
  // „Ganze Liste“ (#2993): die häufigsten Lücken als Erklärung hier, der Bericht aller Lücken im Editor.
  if mItem.Fix = TAtlasSetupFix.ShowIndexGaps then
  begin
    ShowNote(TAtlasSetupTexts.WhyText(mItem));
  end
  else
  begin
    ShowNote('');
  end;
  if Assigned(FEvents.Fix) then
  begin
    FEvents.Fix(mItem);
  end;
end;

procedure TAtlasSetupWindow.FooterClick(Sender: TObject);
begin
  if Sender = FParts.CloseButton then
  begin
    Close;
  end
  else if Sender = FParts.RecheckButton then
  begin
    ShowNote('');
    if Assigned(FEvents.Recheck) then
    begin
      FEvents.Recheck();
    end;
  end
  else if Assigned(FEvents.Copy) then
  begin
    FEvents.Copy();
  end;
end;

procedure TAtlasSetupWindow.ShowAtStartClick(Sender: TObject);
begin
  if not FUpdating and Assigned(FEvents.ShowAtStart) then
  begin
    FEvents.ShowAtStart(FParts.ShowAtStart.Checked);
  end;
end;

procedure TAtlasSetupWindow.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  // Die IDE-Schicht behält das Fenster und zeigt es beim nächsten Abruf wieder.
  Action := caHide;
end;

procedure TAtlasSetupWindow.SetResults(const AResults: TArray<TAtlasSetupResult>);
begin
  FResults := AResults;
  Layout;
end;

procedure TAtlasSetupWindow.SetColors(const AColors: TAtlasColors);
begin
  FColors := AColors;
  Color := ToColor(FColors.Surface);
  FParts.ShowAtStart.Font.Color := ToColor(FColors.Text);
  Invalidate;
  FParts.Rows.Invalidate;
end;

procedure TAtlasSetupWindow.SetTryKey(const AKey: string);
begin
  if AKey <> '' then
  begin
    FTryKey := AKey;
  end;
  Invalidate;
end;

procedure TAtlasSetupWindow.SetShowAtStart(AValue: Boolean);
begin
  FUpdating := True;
  try
    FParts.ShowAtStart.Checked := AValue;
  finally
    FUpdating := False;
  end;
end;

procedure TAtlasSetupWindow.ShowNote(const AText: string);
begin
  FNote := AText;
  Layout;
end;

end.
