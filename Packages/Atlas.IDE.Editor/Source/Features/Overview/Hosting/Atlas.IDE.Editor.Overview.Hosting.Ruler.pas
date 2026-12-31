/// <summary>Übersichtsleiste an der Scrollleiste in der IDE: je Editorfenster ein Streifen mit den Marken der
/// Datei.</summary>
/// <remarks>
/// Übersichtsleiste an der Scrollleiste (#519) in der IDE:
/// - Jedes Editorfenster bekommt rechts neben dem Editor (und damit neben
///   seiner Scrollleiste) einen Streifen (TAtlasOverviewRuler, alRight im
///   Eltern-Steuerelement des Editors „Editor“). Fenster, die später aufgehen,
///   bekommen ihn beim nächsten Takt.
/// - Ein Zeitgeber (200 ms) sammelt für die Ansicht vorn die Marken: Befunde
///   aus TAtlasProblemsController (#398; Fehler, Warnungen, Hinweise, ohne
///   inaktive Zweige und uses-Einträge), Treffer des markierten Texts (nach
///   einer Suche ist der Treffer markiert), Änderungen aus
///   TAtlasLineChangeMarks (#507, Modul Versionsverwaltung), Haltepunkte des Debuggers, die
///   Lesezeichen 0–9 der IDE (mit schnellen Lesezeichen, #1104, statt dessen
///   die Lesezeichen eines Moduls über IAtlasOverviewBookmarks, #1455) und den Cursor. Die Treffer sucht er erst nach
///   einer Tipp-Pause neu; der Streifen zeichnet nur bei geänderten Marken.
///   Mit „Gleichen Text hervorheben“ (#709, highlight.selectionMatches) gelten
///   dessen Mindestlänge, Groß-/Kleinschreibung, ganze Wörter und Obergrenze.
/// - Klick springt zur Marke bzw. zur Zeile; Überfahren zeigt nach kurzer
///   Zeit die Zeile und die Beschreibung der Marke (TAtlasTitledTip).
/// - editor.overviewRuler aus entfernt alle Streifen, editor.overviewRulerKinds
///   wählt die Arten.
/// - Anlegen je Editorfenster, Wächter, Freigabe nach der Sperre durch die
///   IDE, Ausblenden bei ausgelöster Sicherung und Abbau übernimmt
///   TAtlasEditorBarHost (#1248).
/// Minimap der IDE: Die Open Tools API bietet für sie keine Zeichen-Ereignisse,
/// deshalb ein eigener Streifen (docs/architektur/Plugin-Editor.md). Die Minimap (#873)
/// sammelt ihre Marken über CollectMarks (Atlas.IDE.Editor.Overview.Hosting.Marks). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Ruler;

interface

uses
  ToolsAPI,
  Atlas.IDE.Editor.Overview.Hosting.Layout;

type
  TAtlasIdeOverviewRuler = class
  private class var
    FState: TObject;
  public
    /// <summary>Meldet die Übersichtsleiste an, wenn sie eingeschaltet ist.</summary>
    class procedure Install; static;
    /// <summary>Meldet die Übersichtsleiste ab und entfernt ihre Streifen.</summary>
    class procedure Uninstall; static;
    /// <summary>Geänderte Einstellungen anwenden; aus geschaltet bekommt der Editor seine Breite zurück.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE geändert: Streifen neu einfärben.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Marken der Arten AKinds für AView (ALineCount Zeilen): Befunde, Treffer von ASearchTerm in den
    /// Zeilen ASearchLines, Änderungen, Haltepunkte, Lesezeichen, Cursor.</summary>
    class function CollectMarks(const AView: IOTAEditView; ALineCount: Integer; AKinds: TAtlasOverviewKinds;
      const ASearchTerm: string; const ASearchLines: TArray<Integer>): TAtlasOverviewMarks; static;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Editor.SelectionMatches,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Texts,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.IDE.Editor.Overview.Hosting.RulerView,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Editor.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Marks;

const
  cTickMs = 200;
  /// <summary>Tipp-Pause, bevor die Treffer neu gesucht werden.</summary>
  cQuietMs = 400;
  cHoverMs = 250;
  /// <summary>Höchstlänge der Zeile in der Vorschau.</summary>
  cMaxPreview = 160;

type
  TOverviewState = class
  private
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    FTip: TAtlasTitledTip;
    FKinds: TAtlasOverviewKinds;
    // Treffer: Text des Puffers und Suchtext, zu denen sie gehören.
    FFileName: string;
    FText: string;
    FChangedAt: UInt64;
    FLines: TArray<string>;
    FSearchText: string;
    FSearchTerm: string;
    /// <summary>Optionen von #709, mit denen die Treffer gesucht sind ('' = ohne #709).</summary>
    FSearchOptions: string;
    FSearchLines: TArray<Integer>;
    // Vorschau beim Überfahren.
    FHoverRuler: TAtlasOverviewRuler;
    FHoverLine: Integer;
    FHoverMark: Integer;
    FHoverPoint: TPoint;
    FHoverSince: UInt64;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Quelltext-Editor ruht der Takt.</summary>
    FOpenHandle: Integer;
    procedure OpenChanged;
    procedure Tick(Sender: TObject);
    function ActiveRuler: TAtlasOverviewRuler;
    function CreateRuler: TAtlasOverviewRuler;
    procedure Place(ARuler: TAtlasOverviewRuler; AParent: TWinControl);
    procedure Update;
    procedure RefreshSearch(const AView: IOTAEditView; const ATerm, AKey: string; AMatching: Boolean;
      const AOptions: TAtlasSelectionMatchOptions);
    function Collect(const AView: IOTAEditView; ALineCount: Integer): TAtlasOverviewMarks;
    procedure Jump(ARuler: TAtlasOverviewRuler; ALine: Integer);
    procedure Hover(ARuler: TAtlasOverviewRuler; ALine, AMark: Integer; const APoint: TPoint);
    procedure HoverEnd;
    procedure ShowPreview;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Removed(ARuler: TControl);
    procedure Reset;
    procedure ApplyTheme;
  end;

function Active: Boolean;
begin
  Result := TAtlasOverviewSettings.Current.OverviewRuler and not TAtlasGuard.Disabled(TAtlasFeature.OverviewRuler);
end;

{ TOverviewState }

constructor TOverviewState.Create;
begin
  inherited Create;
  FHost := TAtlasEditorBarHost.Create('Übersichtsleiste', TAtlasFeature.OverviewRuler,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateRuler;
    end,
    procedure(ABar: TControl; AEditorParent: TWinControl)
    begin
      Place(TAtlasOverviewRuler(ABar), AEditorParent);
    end);
  FHost.OnRemoved :=
    procedure(ABar: TControl)
    begin
      Removed(ABar);
    end;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.OverviewRuler;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  // Ohne Quelltext-Ansicht hat Update nichts zu zeigen (keine aktive Ansicht); der Takt lief sonst auch auf der
  // Willkommensseite.
  FOpenHandle := TAtlasIdeOpenWatch.Register(OpenChanged);
  FTimer.Enabled := TAtlasIdeOpenWatch.EditorOpen;
  Reset;
end;

destructor TOverviewState.Destroy;
begin
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FTimer.Free;
  FTip.Free;
  FHost.Free;
  inherited Destroy;
end;

procedure TOverviewState.OpenChanged;
begin
  if TAtlasIdeOpenWatch.EditorOpen then
  begin
    FTimer.Enabled := True;
    Exit;
  end;
  // Letzter Quelltext-Editor zu: Vorschau schließen, danach ruht der Takt.
  FTimer.Enabled := False;
  HoverEnd;
end;

procedure TOverviewState.Tick(Sender: TObject);
begin
  // Löst die Sicherung aus, blendet Guard die Streifen aus und danach wieder ein.
  if not TAtlasOverviewSettings.Current.OverviewRuler or not FHost.Guard then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.OverviewRuler,
    procedure
    begin
      Update;
    end);
end;

function TOverviewState.ActiveRuler: TAtlasOverviewRuler;
begin
  Result := TAtlasOverviewRuler(FHost.ActiveBar);
end;

/// <summary>Eigene Methode: Jeder Streifen braucht seine eigene gefangene Variable.</summary>
function TOverviewState.CreateRuler: TAtlasOverviewRuler;
var
  mRuler: TAtlasOverviewRuler;
begin
  mRuler := TAtlasOverviewRuler.Create(nil);
  Result := mRuler;
  mRuler.SetColors(TAtlasIdeStyle.Colors);
  mRuler.OnJump :=
    procedure(ALine: Integer)
    begin
      TAtlasGuard.Run(TAtlasFeature.OverviewRuler,
        procedure
        begin
          Jump(mRuler, ALine);
        end);
    end;
  mRuler.OnHover :=
    procedure(ALine, AMark: Integer; const APoint: TPoint)
    begin
      Hover(mRuler, ALine, AMark, APoint);
    end;
  mRuler.OnHoverEnd :=
    procedure
    begin
      HoverEnd;
    end;
end;

procedure TOverviewState.Place(ARuler: TAtlasOverviewRuler; AParent: TWinControl);
begin
  if ARuler.Parent = AParent then
  begin
    Exit;
  end;
  // Rechts neben dem Editor: zuerst ganz rechts einhängen, dann rechts ausrichten.
  ARuler.Left := AParent.ClientWidth;
  ARuler.Align := alRight;
  ARuler.Parent := AParent;
end;

/// <summary>Treffer von ATerm neu suchen: neuer Suchtext sofort, geänderter Text erst nach der Tipp-Pause; nur
/// dann kostet der Text des Puffers etwas.</summary>
procedure TOverviewState.RefreshSearch(const AView: IOTAEditView; const ATerm, AKey: string; AMatching: Boolean;
  const AOptions: TAtlasSelectionMatchOptions);
var
  mText: string;
begin
  if not TPathKeys.Same(FFileName, AView.Buffer.FileName) then
  begin
    FFileName := AView.Buffer.FileName;
    FText := '';
    FSearchText := '';
    FSearchLines := nil;
    FChangedAt := 0;
  end;
  if ATerm = '' then
  begin
    FSearchTerm := '';
    FSearchLines := nil;
    Exit;
  end;
  mText := TAtlasEditorSnapshots.Get(AView).Text;
  if mText <> FText then
  begin
    FText := mText;
    FChangedAt := TThread.GetTickCount64;
  end;
  if (ATerm = FSearchTerm) and (AKey = FSearchOptions) and
    ((FText = FSearchText) or (TThread.GetTickCount64 - FChangedAt < cQuietMs)) then
  begin
    Exit;
  end;
  FLines := TTextLines.SplitLines(FText);
  if AMatching then
  begin
    FSearchLines := TAtlasSelectionMatches.Lines(TAtlasSelectionMatches.Find(FLines, ATerm, AOptions));
  end
  else
  begin
    FSearchLines := TAtlasOverview.Occurrences(FLines, ATerm);
  end;
  FSearchOptions := AKey;
  FSearchTerm := ATerm;
  FSearchText := FText;
end;

function TOverviewState.Collect(const AView: IOTAEditView; ALineCount: Integer): TAtlasOverviewMarks;
begin
  Result := TAtlasIdeOverviewRuler.CollectMarks(AView, ALineCount, FKinds, FSearchTerm, FSearchLines);
end;

procedure TOverviewState.Jump(ARuler: TAtlasOverviewRuler; ALine: Integer);
var
  mView: IOTAEditView;
begin
  HoverEnd;
  mView := TAtlasEditorBuffer.ActiveView;
  if (ARuler <> ActiveRuler) or (mView = nil) or (mView.Buffer = nil) or (ALine < 0) then
  begin
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(mView.Buffer.FileName, ALine, 0);
end;

{ TAtlasIdeOverviewRuler }

class procedure TAtlasIdeOverviewRuler.Install;
begin
  FreeAndNil(FState);
  if Active then
  begin
    FState := TOverviewState.Create;
  end;
end;

/// <summary>Suchtext aus der einzeiligen Markierung von AView ('' ohne); mit „Gleichen Text hervorheben“
/// (AMatching) nach dessen Optionen AOptions, AKey beschreibt sie.</summary>
function SearchTermOf(const AView: IOTAEditView; AKinds: TAtlasOverviewKinds; out AMatching: Boolean;
  out AOptions: TAtlasSelectionMatchOptions; out AKey: string): string;
var
  mBlock: IOTAEditBlock;
  mNavigateF3: Boolean;
begin
  Result := '';
  AMatching := TAtlasEditorSettings.SelectionMatchesOn(AOptions, mNavigateF3);
  AKey := '';
  if AMatching then
  begin
    AKey := AOptions.Key;
  end;
  if not (TAtlasOverviewKind.Search in AKinds) then
  begin
    Exit;
  end;
  mBlock := AView.Block;
  if (mBlock = nil) or not mBlock.IsValid or (mBlock.Size <= 0) or (mBlock.StartingRow <> mBlock.EndingRow) then
  begin
    Exit;
  end;
  if AMatching then
  begin
    TAtlasSelectionMatches.Term(mBlock.Text, AOptions, Result);
  end
  else
  begin
    TAtlasOverview.SearchTerm(mBlock.Text, Result);
  end;
end;

procedure TOverviewState.Update;
var
  mRuler: TAtlasOverviewRuler;
  mView: IOTAEditView;
  mTerm, mKey: string;
  mLineCount: Integer;
  mMatching: Boolean;
  mOptions: TAtlasSelectionMatchOptions;
begin
  FHost.Ensure;
  mRuler := ActiveRuler;
  mView := TAtlasEditorBuffer.ActiveView;
  if (mRuler = nil) or (mView = nil) or (mView.Buffer = nil) then
  begin
    Exit;
  end;
  mLineCount := mView.Buffer.GetLinesInBuffer;
  mTerm := SearchTermOf(mView, FKinds, mMatching, mOptions, mKey);
  RefreshSearch(mView, mTerm, mKey, mMatching, mOptions);
  mRuler.SetMarks(Collect(mView, mLineCount), mLineCount, mView.TopRow - 1, mView.BottomRow - 1);
  // Vorschau nach kurzer Zeit über der Marke.
  if (FHoverRuler <> nil) and (FHoverLine >= 0) and not FTip.IsShown and
    (TThread.GetTickCount64 - FHoverSince >= cHoverMs) then
  begin
    ShowPreview;
  end;
end;

procedure TOverviewState.Hover(ARuler: TAtlasOverviewRuler; ALine, AMark: Integer; const APoint: TPoint);
begin
  if FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
  FHoverRuler := ARuler;
  FHoverLine := ALine;
  FHoverMark := AMark;
  FHoverPoint := APoint;
  FHoverSince := TThread.GetTickCount64;
end;

procedure TOverviewState.HoverEnd;
begin
  FHoverRuler := nil;
  FHoverLine := -1;
  FHoverMark := -1;
  if (FTip <> nil) and FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
end;

procedure TOverviewState.ShowPreview;
const
  cTipGap = 12;
var
  mView: IOTAEditView;
  mTitle, mText: string;
  mWidth: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (FHoverRuler <> ActiveRuler) or (mView = nil) or (mView.Buffer = nil) then
  begin
    HoverEnd;
    Exit;
  end;
  mTitle := TAtlasOverviewTexts.Fmt(TAtlasOverviewTextId.OverviewLine, [FHoverLine + 1]);
  mText := Trim(TAtlasEditorBuffer.LineText(mView, FHoverLine + 1));
  if Length(mText) > cMaxPreview then
  begin
    mText := Copy(mText, 1, cMaxPreview) + '…';
  end;
  if (FHoverMark >= 0) and (FHoverMark <= High(FHoverRuler.Marks)) and (FHoverRuler.Marks[FHoverMark].Text <> '') then
  begin
    mTitle := mTitle + ' · ' + FHoverRuler.Marks[FHoverMark].Text;
  end;
  if mText = '' then
  begin
    mText := ' ';
  end;
  TAtlasIdeStyle.Apply(FTip, TRect.Create(FHoverPoint, FHoverPoint));
  // Links neben dem Streifen, damit die Maus ihn nicht verdeckt.
  mWidth := FTip.Measure(mTitle, mText).cx;
  FTip.ShowNote(mTitle, mText, Point(FHoverPoint.X - mWidth - MulDiv(cTipGap, FHoverRuler.CurrentPPI, 96),
    FHoverPoint.Y));
end;

procedure TOverviewState.Removed(ARuler: TControl);
begin
  if FHoverRuler = ARuler then
  begin
    HoverEnd;
  end;
end;

procedure TOverviewState.Reset;
begin
  FFileName := '';
  FText := '';
  FLines := nil;
  FSearchText := '';
  FSearchTerm := '';
  FSearchLines := nil;
  FKinds := TAtlasOverview.Kinds(TAtlasOverviewSettings.Current.OverviewRulerKinds);
  HoverEnd;
end;

procedure TOverviewState.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasOverviewRuler(ABar).SetColors(TAtlasIdeStyle.Colors);
    end);
end;

{ TAtlasIdeOverviewRuler }

class procedure TAtlasIdeOverviewRuler.Uninstall;
begin
  FreeAndNil(FState);
end;

class procedure TAtlasIdeOverviewRuler.ApplySettings;
begin
  // Aus: alle Streifen weg, der Editor bekommt seine Breite zurück.
  if not Active then
  begin
    FreeAndNil(FState);
    Exit;
  end;
  if FState = nil then
  begin
    FState := TOverviewState.Create;
  end
  else
  begin
    TOverviewState(FState).Reset;
  end;
end;

class procedure TAtlasIdeOverviewRuler.ThemeChanged;
begin
  if FState <> nil then
  begin
    TOverviewState(FState).ApplyTheme;
  end;
end;

class function TAtlasIdeOverviewRuler.CollectMarks(const AView: IOTAEditView; ALineCount: Integer;
  AKinds: TAtlasOverviewKinds; const ASearchTerm: string; const ASearchLines: TArray<Integer>): TAtlasOverviewMarks;
begin
  Result := TAtlasIdeOverviewMarks.Collect(AView, ALineCount, AKinds, ASearchTerm, ASearchLines);
end;

end.
