/// <summary>Bereich „Projekte“: je Projekt eine gezeichnete Zeile mit Marken, Tooltip und Kontextmenü.</summary>
/// <remarks>
/// Bereich „Projekte“ der Willkommensseite (#592), ohne Open Tools API.
/// Je Projekt eine Zeile, selbst gezeichnet (eigene Marken sind mit den
/// Listen der IDE nicht möglich):
///   ● Name  Branch                        [Build 0/0/0] [3 geändert] [↑1 ↓0]
///     C:\…\Projekte\Demo.dproj · geöffnet 14.10.2026 17:45 · Stand vom …
/// Der Punkt vorn trägt die schlimmste Stufe der Marken (grün/gelb/rot). Der
/// Tooltip nennt Build, Prüfung, Versionsverwaltung und Regeltreffer im
/// Einzelnen. Klick auf die Zeile öffnet das Projekt, Klick auf eine rote
/// Marke öffnet es und springt zur ersten Meldung; das Kontextmenü bietet
/// „Öffnen“, „Ordner öffnen“ und „Aus Liste entfernen“ (nur dieser Bereich),
/// mit Arbeitskopie „Branch anlegen …“ (#1288) und mit vcs.externals.show
/// „Arbeitskopien …“ (#1292: Tabelle mit Externals bzw. Submodulen).
/// Mit Projektverlauf (#758, Selectable) wählt ein Klick die Zeile für den
/// Verlauf (hinterlegt), Doppelklick öffnet; rote Marken springen weiter.
/// Schnellaktionen (#764, Atlas.IDE.Welcome.Page.Hosting.QuickActions): In der Zeile unter
/// der Maus bzw. in der mit der Tastatur gewählten Zeile (hinterlegt) stehen
/// statt der Marken die Knöpfe „Öffnen und bauen“, „Tests“, „Startprofil ▾“,
/// „Pull“, „Ordner“, „Konsole“; ein laufender oder beendeter Lauf steht als
/// Marke links der übrigen („baut … 12 s“, „Tests: 57 ok“). Das Kontextmenü
/// bietet dieselben Aktionen samt „Bauen mit“ und „Starten mit“. Tastatur:
/// ↑/↓ Zeile (mit Projektverlauf zugleich die Auswahl), ←/→ Knopf, Enter
/// führt aus bzw. öffnet, Strg+B baut, Strg+T testet.
/// Daten und Aktionen kommen über IAtlasProjectsSource aus der IDE-Schicht;
/// Klicks gehen über die Nachrichtenschleife, weil die Quelle den Bereich
/// daraufhin neu füllt.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Projects;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.Menus,
  Vcl.Graphics,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.QuickActions,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Views,
  Atlas.IDE.Welcome.Page.Contract.Rules;

type

  TAtlasProjectsHit = record
    /// <summary>Zeile; -1 = keine.</summary>
    Row: Integer;
    /// <summary>Marke in der Zeile; -1 = keine.</summary>
    Pill: Integer;
  end;

  /// <summary>Texte und Farben des Bereichs „Projekte“, ohne Steuerelement.</summary>
  TAtlasProjectsTexts = class
  public
    /// <summary>Text einer Marke, z. B. „Build 0/0/0“ oder „2 Fehler“.</summary>
    class function PillText(const APill: TAtlasProjectPill): string; static;
    /// <summary>Farbe der Marken der Stufe ALevel.</summary>
    class function PillColor(ALevel: TAtlasProjectPillLevel): TColor; static;
    /// <summary>Zweite Zeile: gekürzter Pfad, letztes Öffnen und „Stand vom …“.</summary>
    class function DetailText(const AEntry: TAtlasProjectEntry; const ARules: IAtlasWelcomeProjectRules): string;
      static;
    /// <summary>Tooltip mit allen Angaben; letzte Zeile nennt den Klick (öffnet bzw. mit ASelectable wählt).
    /// </summary>
    class function HintFor(const AEntry: TAtlasProjectEntry): string; overload; static;
    /// <summary>Tooltip eines Projekts mit Build, Prüfung, Versionsverwaltung und Regeltreffern.</summary>
    class function HintFor(const AEntry: TAtlasProjectEntry; ASelectable: Boolean): string; overload; static;
    /// <summary>UTC-Zeit als lokale Kurzform; '' für 0.</summary>
    class function LocalText(AUtc: TDateTime): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Einträge des Kontextmenüs, die die Zeile an die Quelle geben.</summary>
  TAtlasProjectsMenuAction = (Open, OpenFolder, CreateBranch, WorkingCopies, Remove);
{$SCOPEDENUMS OFF}

  TAtlasProjectsMenuEvent = procedure(AAction: TAtlasProjectsMenuAction) of object;

  /// <summary>Kontextmenü einer Zeile: „Öffnen“, „Ordner öffnen“, „Branch anlegen …“, „Arbeitskopien …“, „Aus
  /// Liste entfernen“; dazu hängen die Schnellaktionen ihre Einträge an.</summary>
  TAtlasProjectsMenu = class(TPopupMenu)
  private
    FOpenItem: TMenuItem;
    FOpenFolderItem: TMenuItem;
    FCreateBranchItem: TMenuItem;
    FWorkingCopiesItem: TMenuItem;
    FRemoveItem: TMenuItem;
    FRow: Integer;
    FOnAction: TAtlasProjectsMenuEvent;
    /// <summary>Fügt einen Eintrag für die Aktion AAction hinzu.</summary>
    function NewItem(AAction: TAtlasProjectsMenuAction; const ACaption: string): TMenuItem;
    /// <summary>Klick auf einen Eintrag: Aktion melden.</summary>
    procedure ItemClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>„Öffnen“.</summary>
    property OpenItem: TMenuItem read FOpenItem;
    /// <summary>„Ordner öffnen“.</summary>
    property OpenFolderItem: TMenuItem read FOpenFolderItem;
    /// <summary>„Branch anlegen …“.</summary>
    property CreateBranchItem: TMenuItem read FCreateBranchItem;
    /// <summary>„Arbeitskopien …“.</summary>
    property WorkingCopiesItem: TMenuItem read FWorkingCopiesItem;
    /// <summary>„Aus Liste entfernen“.</summary>
    property RemoveItem: TMenuItem read FRemoveItem;
    /// <summary>Zeile des zuletzt geöffneten Kontextmenüs; -1 = keine.</summary>
    property Row: Integer read FRow write FRow;
    /// <summary>Gewählter Eintrag; die Zeile steht in Row.</summary>
    property OnAction: TAtlasProjectsMenuEvent read FOnAction write FOnAction;
  end;

  TAtlasWelcomeProjectsFrame = class(TAtlasWelcomeSectionFrame)
  public const
    cRowHeight = 44;
    cIndent = 8;
    cPillHeight = 18;
    cPillPadding = 6;
    cPillGap = 6;
    cDotSize = 10;
    cPathLength = 60;
  private
    FRules: IAtlasWelcomeProjectRules;
    FSource: IAtlasProjectsSource;
    FBox: TAtlasWelcomeCanvas;
    FEntries: TAtlasProjectEntries;
    FPills: TArray<TArray<TAtlasProjectPill>>;
    FPillRects: TArray<TArray<TRect>>;
    FMenu: TAtlasProjectsMenu;
    // Zeile und Knopf des gezeigten Tooltips.
    FHintKey: string;
    FQuick: TAtlasQuickActionsBar;
    // Lage des letzten Drückens für den Doppelklick (#758) und ob es der zweite Klick eines Doppelklicks war.
    FLastMouse: TPoint;
    FDoubleDown: Boolean;
    /// <summary>Setzt die Quelle der Projekte und füllt den Bereich neu.</summary>
    procedure SetSource(const AValue: IAtlasProjectsSource);
    /// <summary>Zeichnet die Zeilen; ohne Projekte einen Hinweis.</summary>
    procedure BoxPaint(Sender: TObject);
    /// <summary>Maus über der Liste: Zeiger, Hervorhebung und Tooltip nachführen.</summary>
    procedure BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    /// <summary>Klick: Knöpfe der Schnellaktionen, sonst Zeile oder Marke; nicht beim zweiten Klick eines
    /// Doppelklicks.</summary>
    procedure BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Maus gedrückt: Lage und Doppelklick merken; die Tastatur der Schnellaktionen übernimmt.</summary>
    procedure BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    /// <summary>Doppelklick auf eine Zeile öffnet das Projekt, nicht auf einem Knopf.</summary>
    procedure BoxDblClick(Sender: TObject);
    /// <summary>Maus verlässt die Liste: Hervorhebung und Tooltip zurücksetzen.</summary>
    procedure BoxMouseLeave(Sender: TObject);
    /// <summary>Kontextmenü geht auf: Zeile unter dem Klick merken und Einträge freigeben oder sperren.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Führt die Aktion AAction des Kontextmenüs für die gemerkte Zeile aus.</summary>
    procedure MenuAction(AAction: TAtlasProjectsMenuAction);
    /// <summary>Legt die Marken rechtsbündig in die erste Zeile; die Rechtecke dienen auch dem Treffertest.</summary>
    procedure LayoutPills;
    /// <summary>Obere Kante der Zeile ARow.</summary>
    function RowTop(ARow: Integer): Integer;
    /// <summary>Quelle der Schnellaktionen.</summary>
    function GetQuickActions: IAtlasQuickActionsSource;
    /// <summary>Setzt die Quelle der Schnellaktionen und füllt den Bereich neu.</summary>
    procedure SetQuickActions(const AValue: IAtlasQuickActionsSource);
    /// <summary>Öffnet das Projekt der Zeile ARow (Enter ohne Knopf).</summary>
    procedure QuickOpenRow(ARow: Integer);
    /// <summary>Wählt mit den Pfeiltasten das Projekt der Zeile ARow auch für den Projektverlauf.</summary>
    procedure QuickSelectRow(ARow: Integer);
    /// <summary>Öffnet das Kontextmenü an der Zeile ARow (Tastatur).</summary>
    procedure QuickRowMenu(ARow: Integer);
  protected
    function BodyHeight: Integer; override;
  public
    /// <summary>Leerer Bereich; Marken und Pfade nach ARules, Schnellaktionen nach AQuickRules.</summary>
    constructor Create(AOwner: TComponent; const ARules: IAtlasWelcomeProjectRules;
      const AQuickRules: IAtlasWelcomeQuickActionRules); reintroduce;
    procedure UpdateContent; override;
    /// <summary>Zeile und Marke an X, Y (Koordinaten der Zeichenfläche).</summary>
    function HitTest(AX, AY: Integer): TAtlasProjectsHit;
    /// <summary>Klick wie mit der Maus (auch für Tests).</summary>
    procedure ClickAt(const AHit: TAtlasProjectsHit);
    /// <summary>Doppelklick wie mit der Maus: öffnet die Zeile (auch für Tests).</summary>
    procedure DoubleClickAt(const AHit: TAtlasProjectsHit);
    /// <summary>Zeile des gewählten Projekts (#758); -1 = keine.</summary>
    function SelectedRow: Integer;
    /// <summary>Quelle der Projekte.</summary>
    property Source: IAtlasProjectsSource read FSource write SetSource;
    /// <summary>Schnellaktionen (#764); nil = keine Knöpfe.</summary>
    property QuickActions: IAtlasQuickActionsSource read GetQuickActions write SetQuickActions;
    /// <summary>Knopfleiste, Stand und Tastatur der Schnellaktionen (auch für Tests).</summary>
    property Quick: TAtlasQuickActionsBar read FQuick;
    /// <summary>Gezeigte Projekte.</summary>
    property Entries: TAtlasProjectEntries read FEntries;
    /// <summary>Kontextmenü der Zeilen.</summary>
    property Menu: TAtlasProjectsMenu read FMenu;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Hosting.QuickActions.Texts,
  System.UITypes,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  System.DateUtils,
  Vcl.Themes,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary.Json,
  Atlas.Text.Arrays,
  Atlas.Plugin.Calls.Optional;

type
  /// <summary>Zeichnet die Zeilen des Bereichs: Punkt, Name, Branch, zweite Zeile, Stand der Schnellaktion und
  /// Marken bzw. in der aktiven Zeile die Knöpfe.</summary>
  TProjectsPainter = record
  private
    FFrame: TAtlasWelcomeProjectsFrame;
    FDot: Integer;
    FRadius: Integer;
    FSelected: Integer;
    FActive: Integer;
    function Scaled(AValue: Integer): Integer;
    /// <summary>Rechte Grenze der Texte: die Knopfleiste der aktiven Zeile bzw. der Rand.</summary>
    function TextLimit(ARow, ATop: Integer): Integer;
    procedure PaintMarker(ARow, ATop: Integer);
    procedure PaintTexts(ARow, ATop, ALimit: Integer);
    procedure PaintState(ARow, ATop: Integer);
    procedure PaintPills(ARow: Integer);
  public
    Canvas: TCanvas;
    TextColor: TColor;
    MutedColor: TColor;
    constructor Create(AFrame: TAtlasWelcomeProjectsFrame);
    procedure PaintRow(ARow: Integer);
  end;

function ProjectNames(const AEntries: TAtlasProjectEntries): TArray<string>;
begin
  Result := TTextArrays.Texts<TAtlasProjectEntry>(AEntries,
    function(AEntry: TAtlasProjectEntry): string
    begin
      Result := AEntry.Project;
    end);
end;

procedure AddFirstHint(ALines: TStrings; const ALocation: TAtlasProjectLocation);
begin
  if not ALocation.IsEmpty then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintFirst,
      [ExtractFileName(ALocation.FileName), ALocation.Line, Trim(ALocation.Code + ' ' + ALocation.Text)]));
  end;
end;

/// <summary>Zeilen der Versionsverwaltung im Tooltip: Art, Branch, Revision, Änderungen, Abstand, Stand.</summary>
procedure AddVcsHint(ALines: TStrings; const AEntry: TAtlasProjectEntry);
var
  mVcs: TAtlasProjectVcs;
begin
  mVcs := AEntry.Summary.Vcs;
  if not mVcs.InWorkingCopy then
  begin
    Exit;
  end;
  ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintVcs,
    [UpperCase(mVcs.Kind), AEntry.Branch, mVcs.Revision]));
  if mVcs.Changed >= 0 then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintChanged, [mVcs.Changed]));
  end;
  if (mVcs.Ahead >= 0) and (mVcs.Behind >= 0) then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintSync, [mVcs.Ahead, mVcs.Behind]));
  end;
  if AEntry.VcsStale and (mVcs.At > 0) then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsStale,
      [TAtlasProjectsTexts.LocalText(mVcs.At)]));
  end;
end;

/// <summary>Zeilen zu Build, Prüfung und Regeltreffern im Tooltip.</summary>
procedure AddCheckHint(ALines: TStrings; const ASummary: TAtlasProjectSummary);
begin
  if ASummary.Build.Known then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintBuild,
      [TAtlasProjectsTexts.LocalText(ASummary.Build.At), ASummary.Build.Kind, ASummary.Build.Configuration,
      ASummary.Build.Platform, ASummary.Build.Errors, ASummary.Build.Warnings, ASummary.Build.Hints]));
    AddFirstHint(ALines, ASummary.Build.First);
  end
  else
  begin
    ALines.Add(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsHintNoBuild));
  end;
  if ASummary.Check.Known then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintCheck,
      [TAtlasProjectsTexts.LocalText(ASummary.Check.At), ASummary.Check.Errors]));
    AddFirstHint(ALines, ASummary.Check.First);
  end;
  if ASummary.Rules.Known then
  begin
    ALines.Add(TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsHintRules, [ASummary.Rules.NewHits]));
  end;
end;

/// <summary>Tooltip der Zeile ARow samt Stand der letzten Schnellaktion (#764); '' ohne Zeile.</summary>
function RowHint(AFrame: TAtlasWelcomeProjectsFrame; ARow: Integer): string;
begin
  Result := '';
  if ARow >= 0 then
  begin
    Result := TAtlasProjectsTexts.HintFor(AFrame.FEntries[ARow], (AFrame.FSource <> nil) and
      AFrame.FSource.Selectable) + TAtlasQuickRowTexts.HintSuffix(AFrame.FQuick, ARow);
  end;
end;

procedure RunMenuAction(const ASource: IAtlasProjectsSource; AAction: TAtlasProjectsMenuAction;
  const AProject: string);
begin
  case AAction of
    TAtlasProjectsMenuAction.Open:
      ASource.Open(AProject);
    TAtlasProjectsMenuAction.OpenFolder:
      ASource.OpenFolder(AProject);
    TAtlasProjectsMenuAction.CreateBranch:
      ASource.CreateBranch(AProject);
    TAtlasProjectsMenuAction.WorkingCopies:
      ASource.ShowWorkingCopies(AProject);
  else
    ASource.Remove(AProject);
  end;
end;

{ TAtlasProjectsMenu }

constructor TAtlasProjectsMenu.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRow := -1;
  FOpenItem := NewItem(TAtlasProjectsMenuAction.Open,
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsOpen));
  FOpenItem.Default := True;
  FOpenFolderItem := NewItem(TAtlasProjectsMenuAction.OpenFolder,
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsOpenFolder));
  // Branch anlegen (#1288): nur für Zeilen mit Arbeitskopie.
  FCreateBranchItem := NewItem(TAtlasProjectsMenuAction.CreateBranch,
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsCreateBranch));
  // Arbeitskopien (#1292): Wurzel, Externals und Submodule; nur mit vcs.externals.show.
  FWorkingCopiesItem := NewItem(TAtlasProjectsMenuAction.WorkingCopies,
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsWorkingCopies));
  FRemoveItem := NewItem(TAtlasProjectsMenuAction.Remove,
    TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsRemove));
end;

function TAtlasProjectsMenu.NewItem(AAction: TAtlasProjectsMenuAction; const ACaption: string): TMenuItem;
begin
  Result := TMenuItem.Create(Self);
  Result.Caption := ACaption;
  Result.Tag := Ord(AAction);
  Result.OnClick := ItemClick;
  Items.Add(Result);
end;

procedure TAtlasProjectsMenu.ItemClick(Sender: TObject);
begin
  if Assigned(FOnAction) then
  begin
    FOnAction(TAtlasProjectsMenuAction((Sender as TMenuItem).Tag));
  end;
end;

{ TProjectsPainter }

constructor TProjectsPainter.Create(AFrame: TAtlasWelcomeProjectsFrame);
begin
  FFrame := AFrame;
  Canvas := AFrame.FBox.Canvas;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(AFrame.Font);
  // Farben des IDE-Themas (hell oder dunkel).
  TextColor := StyleServices(AFrame).GetSystemColor(clWindowText);
  MutedColor := StyleServices(AFrame).GetSystemColor(clGrayText);
  Canvas.Font.Color := TextColor;
  FDot := Scaled(TAtlasWelcomeProjectsFrame.cDotSize);
  FRadius := Scaled(TAtlasWelcomeProjectsFrame.cPillHeight);
  FSelected := AFrame.SelectedRow;
  FActive := AFrame.FQuick.ActiveRow;
end;

function TProjectsPainter.Scaled(AValue: Integer): Integer;
begin
  Result := FFrame.ScaleValue(AValue);
end;

function TProjectsPainter.TextLimit(ARow, ATop: Integer): Integer;
var
  mWidth: Integer;
begin
  mWidth := FFrame.FBox.Width;
  Result := mWidth - Scaled(TAtlasWelcomeProjectsFrame.cIndent);
  if ARow = FActive then
  begin
    Canvas.Font.Assign(FFrame.Font);
    Canvas.Font.Size := FFrame.Font.Size - 1;
    Result := FFrame.FQuick.LayoutRow(Canvas, ARow, Rect(Scaled(TAtlasWelcomeProjectsFrame.cIndent) + FDot +
      Scaled(TAtlasWelcomeRow.cQuickActionsLeft), ATop, mWidth - Scaled(TAtlasWelcomeProjectsFrame.cIndent),
      ATop + Scaled(TAtlasWelcomeProjectsFrame.cRowHeight) - Scaled(2))) - Scaled(TAtlasWelcomeProjectsFrame.cIndent);
  end;
end;

procedure TProjectsPainter.PaintMarker(ARow, ATop: Integer);
var
  mLeft: Integer;
begin
  // Für den Projektverlauf gewählte Zeile hinterlegen (#758), in der Markierungsfarbe des Themas.
  if ARow = FSelected then
  begin
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := StyleServices(FFrame).GetSystemColor(clHighlight);
    Canvas.Pen.Color := Canvas.Brush.Color;
    Canvas.FillRect(Rect(0, ATop, Scaled(TAtlasWelcomeRow.cSelectionBar),
      ATop + Scaled(TAtlasWelcomeProjectsFrame.cRowHeight) - Scaled(2)));
    Canvas.Brush.Style := bsClear;
  end;
  // Punkt mit der schlimmsten Stufe; ohne Angaben grau.
  mLeft := Scaled(TAtlasWelcomeProjectsFrame.cIndent);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TAtlasProjectsTexts.PillColor(FFrame.FRules.Level(FFrame.FPills[ARow]));
  Canvas.Pen.Color := Canvas.Brush.Color;
  Canvas.Ellipse(mLeft, ATop + Scaled(TAtlasWelcomeRow.cDotTop), mLeft + FDot,
    ATop + Scaled(TAtlasWelcomeRow.cDotTop) + FDot);
  Canvas.Brush.Style := bsClear;
end;

procedure TProjectsPainter.PaintTexts(ARow, ATop, ALimit: Integer);
var
  mEntry: TAtlasProjectEntry;
  mLeft, mTextLeft, mNameTop, mNameBottom, mDetailTop: Integer;
begin
  mEntry := FFrame.FEntries[ARow];
  mNameTop := ATop + Scaled(TAtlasWelcomeRow.cNameTop);
  mNameBottom := ATop + Scaled(TAtlasWelcomeRow.cNameBottom);
  mDetailTop := ATop + Scaled(TAtlasWelcomeRow.cDetailTop);
  mTextLeft := Scaled(TAtlasWelcomeProjectsFrame.cIndent) + FDot + Scaled(TAtlasWelcomeRow.cDotGap);
  mLeft := mTextLeft;
  Canvas.Font.Assign(FFrame.Font);
  Canvas.Font.Color := TextColor;
  Canvas.Font.Style := [fsBold];
  Canvas.TextRect(Rect(mLeft, mNameTop, ALimit, mNameBottom), mLeft, mNameTop, mEntry.Name);
  Inc(mLeft, Canvas.TextWidth(mEntry.Name) + Scaled(TAtlasWelcomeRow.cNameGap));
  Canvas.Font.Style := [];
  if (mEntry.Branch <> '') and (mLeft < ALimit) then
  begin
    Canvas.Font.Color := MutedColor;
    Canvas.TextRect(Rect(mLeft, mNameTop, ALimit, mNameBottom), mLeft, mNameTop, mEntry.Branch);
  end;
  // Zweite Zeile.
  Canvas.Font.Assign(FFrame.Font);
  Canvas.Font.Color := MutedColor;
  Canvas.TextRect(Rect(mTextLeft, mDetailTop, ALimit, ATop + Scaled(TAtlasWelcomeRow.cDetailBottom)), mTextLeft,
    mDetailTop,
    TAtlasProjectsTexts.DetailText(mEntry, FFrame.FRules));
end;

procedure TProjectsPainter.PaintState(ARow, ATop: Integer);
var
  mState: TAtlasQuickActionState;
  mText: string;
  mRight: Integer;
  mRect: TRect;
begin
  // Stand der letzten Schnellaktion links der Marken („baut … 12 s“, „Tests: 57 ok“).
  mState := FFrame.FQuick.StateOf(ARow);
  mText := TAtlasQuickRowTexts.StateText(FFrame.FQuick, ARow);
  if mText = '' then
  begin
    Exit;
  end;
  mRight := FFrame.FBox.Width - Scaled(TAtlasWelcomeProjectsFrame.cIndent);
  if Length(FFrame.FPillRects[ARow]) > 0 then
  begin
    mRight := FFrame.FPillRects[ARow][0].Left - Scaled(TAtlasWelcomeProjectsFrame.cPillGap);
  end;
  mRect := Rect(mRight - Canvas.TextWidth(mText) - 2 * Scaled(TAtlasWelcomeProjectsFrame.cPillPadding),
    ATop + Scaled(TAtlasWelcomeRow.cNameTop), mRight,
    ATop + Scaled(TAtlasWelcomeRow.cNameTop) + Scaled(TAtlasWelcomeProjectsFrame.cPillHeight));
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TAtlasQuickActionTexts.StateColor(mState);
  Canvas.Pen.Color := Canvas.Brush.Color;
  Canvas.RoundRect(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, FRadius, FRadius);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := clWhite;
  Canvas.Font.Style := [];
  Canvas.TextOut(mRect.Left + Scaled(TAtlasWelcomeProjectsFrame.cPillPadding),
    mRect.Top + (mRect.Height - Canvas.TextHeight(mText)) div 2, mText);
end;

procedure TProjectsPainter.PaintPills(ARow: Integer);
var
  mIndex: Integer;
  mPill: TAtlasProjectPill;
  mRect: TRect;
  mText: string;
begin
  for mIndex := 0 to High(FFrame.FPills[ARow]) do
  begin
    mPill := FFrame.FPills[ARow][mIndex];
    mRect := FFrame.FPillRects[ARow][mIndex];
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := TAtlasProjectsTexts.PillColor(mPill.Level);
    Canvas.Pen.Color := Canvas.Brush.Color;
    Canvas.RoundRect(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, FRadius, FRadius);
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := clWhite;
    if mPill.Clickable then
    begin
      Canvas.Font.Style := [fsUnderline];
    end
    else
    begin
      Canvas.Font.Style := [];
    end;
    mText := TAtlasProjectsTexts.PillText(mPill);
    Canvas.TextOut(mRect.Left + Scaled(TAtlasWelcomeProjectsFrame.cPillPadding),
      mRect.Top + (mRect.Height - Canvas.TextHeight(mText)) div 2, mText);
  end;
end;

procedure TProjectsPainter.PaintRow(ARow: Integer);
var
  mTop, mLimit: Integer;
begin
  mTop := FFrame.RowTop(ARow);
  // Schnellaktionen (#764): aktive Zeile hinterlegt, Fokusrahmen der Tastatur.
  FFrame.FQuick.PaintBackground(Canvas, ARow, Rect(0, mTop, FFrame.FBox.Width,
    mTop + Scaled(TAtlasWelcomeProjectsFrame.cRowHeight) - Scaled(2)));
  // Rechte Grenze für Name, Branch und zweite Zeile: die Knopfleiste der aktiven Zeile bzw. die Marken.
  mLimit := TextLimit(ARow, mTop);
  PaintMarker(ARow, mTop);
  PaintTexts(ARow, mTop, mLimit);
  // Aktive Zeile: Knöpfe statt Marken.
  Canvas.Font.Size := FFrame.Font.Size - 1;
  if ARow = FActive then
  begin
    FFrame.FQuick.PaintRow(Canvas, ARow);
    Exit;
  end;
  PaintState(ARow, mTop);
  PaintPills(ARow);
end;

{ TAtlasWelcomeProjectsFrame }

constructor TAtlasWelcomeProjectsFrame.Create(AOwner: TComponent; const ARules: IAtlasWelcomeProjectRules;
  const AQuickRules: IAtlasWelcomeQuickActionRules);
begin
  inherited Create(AOwner);
  FRules := ARules;
  FBox := TAtlasWelcomeCanvas.Create(Self);
  FBox.Parent := Body;
  FBox.Align := alClient;
  FBox.ShowHint := True;
  FBox.OnPaint := BoxPaint;
  FBox.OnMouseMove := BoxMouseMove;
  FBox.OnMouseUp := BoxMouseUp;
  FBox.OnMouseDown := BoxMouseDown;
  FBox.OnDblClick := BoxDblClick;
  FBox.OnMouseLeave := BoxMouseLeave;
  FMenu := TAtlasProjectsMenu.Create(Self);
  FMenu.OnPopup := MenuPopup;
  FMenu.OnAction := MenuAction;
  FBox.PopupMenu := FMenu;
  // Schnellaktionen (#764): Knopfleiste, Tastatur und Einträge im Kontextmenü.
  FQuick := TAtlasQuickActionsBar.Create(Self, FBox, Body, AQuickRules);
  FQuick.OnScale :=
    function(AValue: Integer): Integer
    begin
      Result := ScaleValue(AValue);
    end;
  FQuick.OnOpenRow := QuickOpenRow;
  FQuick.OnSelectRow := QuickSelectRow;
  FQuick.OnRowMenu := QuickRowMenu;
  FQuick.Menus.Attach(FMenu);
end;

procedure TAtlasWelcomeProjectsFrame.SetSource(const AValue: IAtlasProjectsSource);
begin
  FSource := AValue;
  TAtlasCalls.ShowSource(FSource, UpdateContent);
end;

function TAtlasWelcomeProjectsFrame.GetQuickActions: IAtlasQuickActionsSource;
begin
  Result := FQuick.Source;
end;

procedure TAtlasWelcomeProjectsFrame.SetQuickActions(const AValue: IAtlasQuickActionsSource);
begin
  FQuick.Source := AValue;
  UpdateContent;
end;

function TAtlasWelcomeProjectsFrame.BodyHeight: Integer;
var
  mRows: Integer;
begin
  mRows := Length(FEntries);
  if mRows < 1 then
  begin
    mRows := 1;
  end;
  Result := mRows * ScaleValue(cRowHeight) + ScaleValue(cIndent);
end;

procedure TAtlasWelcomeProjectsFrame.UpdateContent;
var
  mCount, mIndex: Integer;
begin
  mCount := Length(FEntries);
  FEntries := nil;
  if FSource <> nil then
  begin
    FEntries := FSource.Entries;
  end;
  SetLength(FPills, Length(FEntries));
  for mIndex := 0 to High(FEntries) do
  begin
    FPills[mIndex] := FRules.Pills(FEntries[mIndex]);
  end;
  // Die Rechtecke der Marken entstehen beim Zeichnen: Erst dann gibt es eine Zeichenfläche.
  FPillRects := nil;
  FHintKey := '';
  FQuick.SetRows(ProjectNames(FEntries));
  FBox.Invalidate;
  inherited;
  // Andere Anzahl Zeilen: Der Frame „Atlas“ ordnet die Spalten neu.
  if mCount <> Length(FEntries) then
  begin
    HeightChanged;
  end;
end;

procedure TAtlasWelcomeProjectsFrame.BoxPaint(Sender: TObject);
var
  mPainter: TProjectsPainter;
  mRow: Integer;
begin
  mPainter := TProjectsPainter.Create(Self);
  if Length(FEntries) = 0 then
  begin
    mPainter.Canvas.Font.Color := mPainter.MutedColor;
    mPainter.Canvas.TextOut(ScaleValue(cIndent), RowTop(0) + ScaleValue(TAtlasWelcomeRow.cEmptyTop),
      TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsEmpty));
    Exit;
  end;
  LayoutPills;
  for mRow := 0 to High(FEntries) do
  begin
    mPainter.PaintRow(mRow);
  end;
end;

procedure TAtlasWelcomeProjectsFrame.BoxMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  mHit: TAtlasProjectsHit;
  mQuickRow, mQuickButton: Integer;
  mOnMenu: Boolean;
  mKey, mHint: string;
begin
  mHit := HitTest(X, Y);
  FQuick.MouseMove(mHit.Row, X, Y);
  if mHit.Row >= 0 then
  begin
    FBox.Cursor := crHandPoint;
  end
  else
  begin
    FBox.Cursor := crDefault;
  end;
  if not FQuick.HitTest(X, Y, mQuickRow, mQuickButton, mOnMenu) then
  begin
    mQuickButton := -1;
  end;
  mKey := Format('%d/%d', [mHit.Row, mQuickButton]);
  if mKey = FHintKey then
  begin
    Exit;
  end;
  FHintKey := mKey;
  if (mQuickButton >= 0) and FQuick.HintAt(X, Y, mHint) then
  begin
    FBox.Hint := mHint;
  end
  else
  begin
    FBox.Hint := RowHint(Self, mHit.Row);
  end;
  Application.CancelHint;
end;

procedure TAtlasWelcomeProjectsFrame.BoxMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  // Der zweite Klick eines Doppelklicks wählt nicht noch einmal: BoxDblClick öffnet. Knöpfe der Schnellaktionen
  // (#764) handeln selbst.
  if (Button = mbLeft) and not FDoubleDown and not FQuick.ClickAt(X, Y) then
  begin
    ClickAt(HitTest(X, Y));
  end;
  FDoubleDown := False;
end;

procedure TAtlasWelcomeProjectsFrame.BoxMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  FLastMouse := Point(X, Y);
  FDoubleDown := ssDouble in Shift;
  // Die Tastatur der Schnellaktionen übernimmt Zeile und Fokus (#764).
  FQuick.MouseDown(HitTest(X, Y).Row);
end;

{ TAtlasProjectsTexts }

class function TAtlasProjectsTexts.PillText(const APill: TAtlasProjectPill): string;
begin
  case APill.Kind of
    TAtlasProjectPillKind.Build:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsBuild, [APill.A, APill.B, APill.C]);
    TAtlasProjectPillKind.BuildErrors:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsErrors, [APill.A]);
    TAtlasProjectPillKind.CheckErrors:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsCheckErrors, [APill.A]);
    TAtlasProjectPillKind.Changes:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsChanged, [APill.A]);
    TAtlasProjectPillKind.Sync:
      Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsSync, [APill.A, APill.B]);
  else
    Result := TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsRules, [APill.A]);
  end;
end;

class function TAtlasProjectsTexts.PillColor(ALevel: TAtlasProjectPillLevel): TColor;
begin
  case ALevel of
    TAtlasProjectPillLevel.Good:
      Result := TAtlasWelcomeMarks.cGood;
    TAtlasProjectPillLevel.Warning:
      Result := TAtlasWelcomeMarks.cWarning;
    TAtlasProjectPillLevel.Error:
      Result := TAtlasWelcomeMarks.cError;
  else
    Result := TAtlasWelcomeMarks.cNeutral;
  end;
end;

class function TAtlasProjectsTexts.DetailText(const AEntry: TAtlasProjectEntry;
  const ARules: IAtlasWelcomeProjectRules): string;
begin
  Result := ARules.ShortPath(AEntry.Project, TAtlasWelcomeProjectsFrame.cPathLength);
  if AEntry.Summary.LastOpened > 0 then
  begin
    Result := Result + ' · ' + TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsOpened,
      [LocalText(AEntry.Summary.LastOpened)]);
  end;
  if AEntry.VcsQuerying and not AEntry.Summary.Vcs.InWorkingCopy then
  begin
    Result := Result + ' · ' + TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsQuerying);
  end
  else if AEntry.VcsStale and (AEntry.Summary.Vcs.At > 0) then
  begin
    Result := Result + ' · ' + TAtlasWelcomeStrings.Fmt(TAtlasWelcomeTextId.WelcomeProjectsStale,
      [LocalText(AEntry.Summary.Vcs.At)]);
  end;
end;

class function TAtlasProjectsTexts.HintFor(const AEntry: TAtlasProjectEntry): string;
begin
  Result := HintFor(AEntry, False);
end;

class function TAtlasProjectsTexts.HintFor(const AEntry: TAtlasProjectEntry; ASelectable: Boolean): string;
var
  mLines: TStringList;
begin
  mLines := TStringList.Create;
  try
    mLines.Add(AEntry.Project);
    AddVcsHint(mLines, AEntry);
    AddCheckHint(mLines, AEntry.Summary);
    if ASelectable then
    begin
      mLines.Add(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsHintSelect));
    end
    else
    begin
      mLines.Add(TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeProjectsHintClick));
    end;
    Result := TrimRight(mLines.Text);
  finally
    mLines.Free;
  end;
end;

class function TAtlasProjectsTexts.LocalText(AUtc: TDateTime): string;
begin
  Result := TAtlasWelcomeStrings.LocalTime(AUtc);
end;

procedure TAtlasWelcomeProjectsFrame.BoxDblClick(Sender: TObject);
var
  mQuickRow, mQuickButton: Integer;
  mOnMenu: Boolean;
begin
  // Doppelklick auf einen Knopf öffnet nicht zusätzlich das Projekt.
  if FQuick.HitTest(FLastMouse.X, FLastMouse.Y, mQuickRow, mQuickButton, mOnMenu) then
  begin
    Exit;
  end;
  DoubleClickAt(HitTest(FLastMouse.X, FLastMouse.Y));
end;

procedure TAtlasWelcomeProjectsFrame.BoxMouseLeave(Sender: TObject);
begin
  FQuick.MouseLeave;
  FHintKey := '';
end;

procedure TAtlasWelcomeProjectsFrame.MenuPopup(Sender: TObject);
var
  mPosition: TPoint;
  mRow: Integer;
begin
  mPosition := FBox.ScreenToClient(FMenu.PopupPoint);
  mRow := HitTest(mPosition.X, mPosition.Y).Row;
  FMenu.Row := mRow;
  FMenu.OpenItem.Enabled := mRow >= 0;
  FMenu.OpenFolderItem.Enabled := mRow >= 0;
  FMenu.CreateBranchItem.Enabled := (mRow >= 0) and (mRow <= High(FEntries)) and (FEntries[mRow].Branch <> '');
  FMenu.WorkingCopiesItem.Visible := (FSource <> nil) and FSource.WorkingCopies;
  FMenu.WorkingCopiesItem.Enabled := FMenu.CreateBranchItem.Enabled;
  FMenu.RemoveItem.Enabled := mRow >= 0;
  // Schnellaktionen der Zeile (#764): nur eingestellte Knöpfe, gesperrte grau.
  FQuick.Menus.Prepare(mRow);
end;

procedure TAtlasWelcomeProjectsFrame.MenuAction(AAction: TAtlasProjectsMenuAction);
var
  mSource: IAtlasProjectsSource;
  mProject: string;
begin
  if (FSource = nil) or (FMenu.Row < 0) or (FMenu.Row > High(FEntries)) then
  begin
    Exit;
  end;
  mSource := FSource;
  mProject := FEntries[FMenu.Row].Project;
  // Die Quelle füllt den Bereich danach neu (und öffnet Dialoge): nicht im Klick des Eintrags.
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      RunMenuAction(mSource, AAction, mProject);
    end);
end;

procedure TAtlasWelcomeProjectsFrame.LayoutPills;
var
  mRow, mIndex, mRight, mWidth, mTop: Integer;
  mCanvas: TCanvas;
begin
  // Marken rechtsbündig in der ersten Zeile; die Rechtecke dienen auch dem Treffertest. Nur beim Zeichnen.
  SetLength(FPillRects, Length(FEntries));
  mCanvas := FBox.Canvas;
  mCanvas.Font.Assign(Font);
  mCanvas.Font.Size := Font.Size - 1;
  for mRow := 0 to High(FEntries) do
  begin
    SetLength(FPillRects[mRow], Length(FPills[mRow]));
    mRight := FBox.Width - ScaleValue(cIndent);
    mTop := RowTop(mRow) + ScaleValue(TAtlasWelcomeRow.cNameTop);
    for mIndex := High(FPills[mRow]) downto 0 do
    begin
      mWidth := mCanvas.TextWidth(TAtlasProjectsTexts.PillText(FPills[mRow][mIndex])) + 2 * ScaleValue(cPillPadding);
      FPillRects[mRow][mIndex] := Rect(mRight - mWidth, mTop, mRight, mTop + ScaleValue(cPillHeight));
      Dec(mRight, mWidth + ScaleValue(cPillGap));
    end;
  end;
end;

function TAtlasWelcomeProjectsFrame.RowTop(ARow: Integer): Integer;
begin
  Result := ScaleValue(cIndent) div 2 + ARow * ScaleValue(cRowHeight);
end;

procedure TAtlasWelcomeProjectsFrame.QuickOpenRow(ARow: Integer);
var
  mSource: IAtlasProjectsSource;
  mProject: string;
begin
  // Enter ohne Knopf öffnet (wie Doppelklick bzw. Klick ohne Projektverlauf).
  if (FSource = nil) or (ARow < 0) or (ARow > High(FEntries)) then
  begin
    Exit;
  end;
  mSource := FSource;
  mProject := FEntries[ARow].Project;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.Open(mProject);
    end);
end;

procedure TAtlasWelcomeProjectsFrame.QuickSelectRow(ARow: Integer);
var
  mSource: IAtlasProjectsSource;
  mProject: string;
begin
  // Mit Projektverlauf (#758) wählen die Pfeiltasten auch das Projekt des Verlaufs.
  if (FSource = nil) or (ARow < 0) or (ARow > High(FEntries)) or not FSource.Selectable then
  begin
    Exit;
  end;
  mSource := FSource;
  mProject := FEntries[ARow].Project;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.Select(mProject);
    end);
end;

procedure TAtlasWelcomeProjectsFrame.QuickRowMenu(ARow: Integer);
var
  mPosition: TPoint;
begin
  if (ARow < 0) or (ARow > High(FEntries)) then
  begin
    Exit;
  end;
  mPosition := FBox.ClientToScreen(Point(ScaleValue(cIndent), RowTop(ARow) + ScaleValue(cRowHeight) div 2));
  FMenu.PopupComponent := FBox;
  FMenu.Popup(mPosition.X, mPosition.Y);
end;

function TAtlasWelcomeProjectsFrame.HitTest(AX, AY: Integer): TAtlasProjectsHit;
var
  mIndex: Integer;
begin
  Result.Row := -1;
  Result.Pill := -1;
  if (AY < RowTop(0)) or (Length(FEntries) = 0) then
  begin
    Exit;
  end;
  Result.Row := (AY - RowTop(0)) div ScaleValue(cRowHeight);
  if Result.Row > High(FEntries) then
  begin
    Result.Row := -1;
    Exit;
  end;
  if Result.Row > High(FPillRects) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FPillRects[Result.Row]) do
  begin
    if FPillRects[Result.Row][mIndex].Contains(Point(AX, AY)) then
    begin
      Result.Pill := mIndex;
    end;
  end;
end;

procedure TAtlasWelcomeProjectsFrame.ClickAt(const AHit: TAtlasProjectsHit);
var
  mSource: IAtlasProjectsSource;
  mProject: string;
  mTarget: TAtlasProjectLocation;
  mJump, mChoose: Boolean;
begin
  if (FSource = nil) or (AHit.Row < 0) or (AHit.Row > High(FEntries)) then
  begin
    Exit;
  end;
  mSource := FSource;
  mProject := FEntries[AHit.Row].Project;
  mJump := (AHit.Pill >= 0) and (AHit.Pill <= High(FPills[AHit.Row])) and FPills[AHit.Row][AHit.Pill].Clickable;
  mTarget := Default(TAtlasProjectLocation);
  if mJump then
  begin
    mTarget := FPills[AHit.Row][AHit.Pill].Target;
  end;
  // Mit Projektverlauf wählt der Klick (#758); rote Marken springen weiter zur Meldung.
  mChoose := not mJump and mSource.Selectable;
  // Die Quelle füllt den Bereich danach neu: nicht im eigenen Mausereignis.
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      if mJump then
      begin
        mSource.OpenAt(mProject, mTarget);
      end
      else if mChoose then
      begin
        mSource.Select(mProject);
      end
      else
      begin
        mSource.Open(mProject);
      end;
    end);
end;

procedure TAtlasWelcomeProjectsFrame.DoubleClickAt(const AHit: TAtlasProjectsHit);
var
  mSource: IAtlasProjectsSource;
  mProject: string;
begin
  // Ohne Auswahl öffnet schon der einfache Klick; ein zweites Öffnen wäre doppelt.
  if (FSource = nil) or (AHit.Row < 0) or (AHit.Row > High(FEntries)) or not FSource.Selectable then
  begin
    Exit;
  end;
  mSource := FSource;
  mProject := FEntries[AHit.Row].Project;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      mSource.Open(mProject);
    end);
end;

function TAtlasWelcomeProjectsFrame.SelectedRow: Integer;
var
  mWanted: string;
  mRow: Integer;
begin
  Result := -1;
  if (FSource = nil) or not FSource.Selectable or (Length(FEntries) = 0) then
  begin
    Exit;
  end;
  mWanted := SummaryNormalizedPath(FSource.Selected);
  for mRow := 0 to High(FEntries) do
  begin
    if SummaryNormalizedPath(FEntries[mRow].Project) = mWanted then
    begin
      Exit(mRow);
    end;
  end;
  // Ohne (gültige) Auswahl zeigt der Verlauf das oberste Projekt.
  Result := 0;
end;

end.
