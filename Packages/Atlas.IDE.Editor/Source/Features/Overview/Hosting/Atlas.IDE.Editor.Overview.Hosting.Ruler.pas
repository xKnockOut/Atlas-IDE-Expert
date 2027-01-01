/// <summary>Übersichtsleiste an der Scrollleiste in der IDE: je Editorfenster ein Streifen mit den Marken der
/// Datei.</summary>
/// <remarks>
/// Übersichtsleiste an der Scrollleiste (#519) in der IDE:
/// - Jedes Editorfenster bekommt rechts neben dem Editor (und damit neben
///   seiner Scrollleiste) einen Streifen (TAtlasOverviewRuler, alRight im
///   Eltern-Steuerelement des Editors „Editor“). Fenster, die später aufgehen,
///   bekommen ihn beim nächsten Takt.
/// - Ein Zeitgeber (200 ms) sammelt für die Ansicht vorn die Marken über
///   TAtlasIdeOverviewMarks: Befunde aus IAtlasProblemStore (#398; Fehler, Warnungen, Hinweise, ohne
///   inaktive Zweige und uses-Einträge), Treffer des markierten Texts (nach
///   einer Suche ist der Treffer markiert), Änderungen aus
///   IAtlasLineChangesLookup (#507, Modul Versionsverwaltung), Haltepunkte des Debuggers, die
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
/// deshalb ein eigener Streifen (docs/architektur/Plugin-Editor.md). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Overview.Hosting.Ruler;

interface

uses
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Plugin.Editor.SelectionMatches,
  Atlas.Vcl.Popup.TitledTip,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.IDE.Editor.Overview.Hosting.Layout,
  Atlas.IDE.Editor.Overview.Hosting.Marks,
  Atlas.IDE.Editor.Overview.Hosting.RulerView;

type
  /// <summary>Die Übersichtsleiste, solange sie eingeschaltet ist: hält die Streifen aller Editorfenster und führt sie
  /// nach. Beim Freigeben verschwinden die Streifen, der Editor bekommt seine Breite zurück.</summary>
  TAtlasIdeOverviewRuler = class
  private
    FMarks: TAtlasIdeOverviewMarks;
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
    /// <summary>Erster Quelltext-Editor offen: Takt an; letzter zu: Vorschau schließen und Takt aus.</summary>
    procedure OpenChanged;
    /// <summary>Takt des Zeitgebers: führt Update in der Sicherung aus.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Streifen des Editorfensters vorn; nil ohne.</summary>
    function ActiveRuler: TAtlasOverviewRuler;
    /// <summary>Neuer Streifen mit Farben und Rückrufen; er gehört dem Aufrufer.</summary>
    function CreateRuler: TAtlasOverviewRuler;
    /// <summary>Streifen ARuler rechts neben den Editor im Fenster AParent hängen.</summary>
    procedure Place(ARuler: TAtlasOverviewRuler; AParent: TWinControl);
    /// <summary>Streifen vorn auf den Stand des Editors bringen und eine fällige Vorschau zeigen.</summary>
    procedure Update;
    /// <summary>Treffer von ATerm in AView suchen, bei geändertem Text erst nach der Tipp-Pause; AKey steht für die
    /// Optionen AOptions, die nur mit AMatching gelten.</summary>
    procedure RefreshSearch(const AView: IOTAEditView; const ATerm, AKey: string; AMatching: Boolean;
      const AOptions: TAtlasSelectionMatchOptions);
    /// <summary>Marken der eingestellten Arten samt Treffern für AView mit ALineCount Zeilen.</summary>
    function Collect(const AView: IOTAEditView; ALineCount: Integer): TAtlasOverviewMarks;
    /// <summary>Vorschau schließen und zur Zeile ALine (0-basiert) springen, wenn ARuler vorn ist.</summary>
    procedure Jump(ARuler: TAtlasOverviewRuler; ALine: Integer);
    /// <summary>Maus über Zeile ALine und Marke AMark (-1 ohne) von ARuler: Die Vorschau kommt nach kurzer Zeit bei
    /// APoint.</summary>
    procedure Hover(ARuler: TAtlasOverviewRuler; ALine, AMark: Integer; const APoint: TPoint);
    /// <summary>Maus weg: Vorschau schließen und die Stelle vergessen.</summary>
    procedure HoverEnd;
    /// <summary>Vorschau mit Zeilennummer, Marke und Zeilentext links neben dem Streifen zeigen.</summary>
    procedure ShowPreview;
    /// <summary>Die IDE hat den Streifen ARuler freigegeben: Vorschau dazu beenden.</summary>
    procedure Removed(ARuler: TControl);
  public
    /// <summary>Legt Streifen und Takt an; AMarks sammelt die Marken und gehört dem Aufrufer.</summary>
    constructor Create(AMarks: TAtlasIdeOverviewMarks);
    destructor Destroy; override;
    /// <summary>Soll die Übersichtsleiste laufen (editor.overviewRuler, Sicherung nicht ausgelöst)?</summary>
    class function Active: Boolean; static;
    /// <summary>Geänderte Einstellungen anwenden: Arten neu lesen, Treffer neu suchen.</summary>
    procedure Reset;
    /// <summary>Thema der IDE geändert: Streifen neu einfärben.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Editor.Overview.Hosting.Settings,
  Atlas.IDE.Editor.Overview.Hosting.Texts,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Editor.Settings;

const
  cTickMs = 200;
  /// <summary>Tipp-Pause, bevor die Treffer neu gesucht werden.</summary>
  cQuietMs = 400;
  cHoverMs = 250;
  /// <summary>Höchstlänge der Zeile in der Vorschau.</summary>
  cMaxPreview = 160;

{ TAtlasIdeOverviewRuler }

class function TAtlasIdeOverviewRuler.Active: Boolean;
begin
  Result := TAtlasOverviewSettings.Current.OverviewRuler and not TAtlasGuard.Disabled(TAtlasFeature.OverviewRuler);
end;

constructor TAtlasIdeOverviewRuler.Create(AMarks: TAtlasIdeOverviewMarks);
begin
  inherited Create;
  FMarks := AMarks;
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

destructor TAtlasIdeOverviewRuler.Destroy;
begin
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FreeAndNil(FTimer);
  // Auf nil: Ein Streifen, der beim Freigeben noch das Ende des Überfahrens meldet, findet keine Vorschau mehr.
  FreeAndNil(FTip);
  FreeAndNil(FHost);
  inherited Destroy;
end;

procedure TAtlasIdeOverviewRuler.OpenChanged;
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

procedure TAtlasIdeOverviewRuler.Tick(Sender: TObject);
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

function TAtlasIdeOverviewRuler.ActiveRuler: TAtlasOverviewRuler;
begin
  Result := TAtlasOverviewRuler(FHost.ActiveBar);
end;

/// <summary>Eigene Methode: Jeder Streifen braucht seine eigene gefangene Variable.</summary>
function TAtlasIdeOverviewRuler.CreateRuler: TAtlasOverviewRuler;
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

procedure TAtlasIdeOverviewRuler.Place(ARuler: TAtlasOverviewRuler; AParent: TWinControl);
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
procedure TAtlasIdeOverviewRuler.RefreshSearch(const AView: IOTAEditView; const ATerm, AKey: string; AMatching: Boolean;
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

function TAtlasIdeOverviewRuler.Collect(const AView: IOTAEditView; ALineCount: Integer): TAtlasOverviewMarks;
begin
  Result := FMarks.Collect(AView, ALineCount, FKinds, FSearchTerm, FSearchLines);
end;

procedure TAtlasIdeOverviewRuler.Jump(ARuler: TAtlasOverviewRuler; ALine: Integer);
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

procedure TAtlasIdeOverviewRuler.Update;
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

procedure TAtlasIdeOverviewRuler.Hover(ARuler: TAtlasOverviewRuler; ALine, AMark: Integer; const APoint: TPoint);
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

procedure TAtlasIdeOverviewRuler.HoverEnd;
begin
  FHoverRuler := nil;
  FHoverLine := -1;
  FHoverMark := -1;
  if (FTip <> nil) and FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
end;

procedure TAtlasIdeOverviewRuler.ShowPreview;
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

procedure TAtlasIdeOverviewRuler.Removed(ARuler: TControl);
begin
  if FHoverRuler = ARuler then
  begin
    HoverEnd;
  end;
end;

procedure TAtlasIdeOverviewRuler.Reset;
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

procedure TAtlasIdeOverviewRuler.ApplyTheme;
begin
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasOverviewRuler(ABar).SetColors(TAtlasIdeStyle.Colors);
    end);
end;

end.
