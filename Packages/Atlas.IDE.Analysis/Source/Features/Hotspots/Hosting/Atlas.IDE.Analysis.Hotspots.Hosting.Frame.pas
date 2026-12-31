/// <summary>Inhalt des Seitenfensters „Atlas-Hotspots“, reine VCL: Leiste, Blasendiagramm und drei Reiter.</summary>
/// <remarks>
/// Inhalt des Seitenfensters „Atlas-Hotspots“ (#1354), reine VCL: oben
/// „Neu berechnen“, „Bericht speichern …“ (HTML, Markdown oder JSON), die
/// Ebene (Units, Methoden) und ein Filter nach Unit- oder Methodennamen;
/// darunter das Blasendiagramm (TAtlasHotspotChartView), ein Teiler und drei
/// Reiter:
/// - Hotspots: Rangliste mit Unit bzw. Methode, Wert, Änderungen, Autoren,
///   Komplexität, Zeilen, Trend und letzter Änderung,
/// - Änderungskopplung: Paare ohne uses-Kante, die oft zusammen geändert
///   werden (gemeinsame Commits, Anteil),
/// - Verlauf: Commits der gewählten Zeile im Zeitraum (Revision, Datum, Autor,
///   Betreff, Zeilen).
/// Unten die Statuszeile (Stand der Versionsverwaltung bzw. ein Hinweis, etwa
/// „Keine Versionsverwaltung“ statt einer leeren Liste).
/// Klick in Diagramm oder Liste wählt die Zeile in beiden; Doppelklick oder
/// Enter springt zur Methode bzw. Unit (OnOpen, Zeile ab 1). Kontextmenü:
/// „Springen“, „Verlauf zeigen“ (Reiter Verlauf und Sprung, dort zeigt die
/// Zeilenhistorie des Editors den Rest) und „Auswirkungen anzeigen“ (OnImpact,
/// #1120). Doppelklick auf ein Kopplungspaar öffnet die erste Unit,
/// Strg+Doppelklick die zweite. Die DFM ist leer, weil TCustomFrame.Create für
/// abgeleitete Frames eine Ressource verlangt; aufgebaut wird im Code. Listen
/// und Auswahl der Ebene brauchen ein Fenster: gefüllt wird erst mit Fenster
/// (CreateWnd).</remarks>
unit Atlas.IDE.Analysis.Hotspots.Hosting.Frame;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Vcl.Menus,
  Atlas.Text.TestSeam,
  Atlas.IDE.Analysis.Hotspots.Contract,
  Atlas.IDE.Analysis.Hotspots.Hosting.Chart;

type
  TAtlasHotspotsFrame = class(TFrame)
  private type
    /// <summary>Steuerelemente des Frames.</summary>
    TParts = record
      Top: TFlowPanel;
      Refresh: TButton;
      Save: TButton;
      Level: TComboBox;
      Filter: TEdit;
      Chart: TAtlasHotspotChartView;
      Splitter: TSplitter;
      Pages: TPageControl;
      /// <summary>Reiter in Reihenfolge; CreateWnd hängt sie ein (das braucht das Fenster des PageControls).
      /// </summary>
      Sheets: TArray<TTabSheet>;
      HotspotSheet: TTabSheet;
      CouplingSheet: TTabSheet;
      HistorySheet: TTabSheet;
      Hotspots: TListView;
      Coupling: TListView;
      HistoryInfo: TLabel;
      History: TListView;
      Status: TLabel;
      Menu: TPopupMenu;
      MenuOpen: TMenuItem;
      MenuHistory: TMenuItem;
      MenuImpact: TMenuItem;
    end;

    /// <summary>Rückrufe an die IDE-Schicht.</summary>
    THandlers = record
      OnRefresh: TProc;
      OnSave: TProc<string>;
      OnLevelChanged: TProc<string>;
      OnOpen: TProc<string, Integer>;
      OnImpact: TProc<string, Integer, string>;
    end;

    /// <summary>Gezeigte Daten und Auswahl.</summary>
    TState = record
      Model: TAtlasHotspotModel;
      HasModel: Boolean;
      MessageText: string;
      /// <summary>'unit' oder 'method'; gilt auch ohne Fenster.</summary>
      LevelValue: string;
      Updating: Boolean;
      /// <summary>Gezeigte Zeilen der Rangliste (Nummern in Entries).</summary>
      Rows: TArray<Integer>;
      Pairs: TArray<Integer>;
      /// <summary>Gewählte Zeile (Nummer in Entries), -1 = keine.</summary>
      Selected: Integer;
      /// <summary>Zeile, deren Verlauf der Reiter zeigt, -1 = keine.</summary>
      HistoryEntry: Integer;
    end;

    /// <summary>Ereignisse der Steuerelemente; gehört dem Frame.</summary>
    TEvents = class(TComponent)
    private
      FFrame: TAtlasHotspotsFrame;
    public
      /// <summary>Erzeugt die Ereignisse des Frames AFrame; der Frame ist Besitzer.</summary>
      constructor Create(AFrame: TAtlasHotspotsFrame); reintroduce;
      /// <summary>„Neu berechnen“: ruft OnRefresh.</summary>
      procedure RefreshClick(Sender: TObject);
      /// <summary>„Bericht speichern …“: fragt nach einer Datei (HTML, Markdown oder JSON) und reicht sie an
      /// OnSave.</summary>
      procedure SaveClick(Sender: TObject);
      /// <summary>Ebene (Units, Methoden) gewechselt: übernimmt sie und meldet sie an OnLevelChanged.</summary>
      procedure LevelChange(Sender: TObject);
      /// <summary>Filter geändert: füllt die Listen neu und stellt die Auswahl wieder her.</summary>
      procedure FilterChange(Sender: TObject);
      /// <summary>Zeile der Rangliste gewählt: merkt den Eintrag und wählt die Blase im Diagramm.</summary>
      procedure HotspotsSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
      /// <summary>Doppelklick in der Rangliste: öffnet den gewählten Eintrag.</summary>
      procedure HotspotsDblClick(Sender: TObject);
      /// <summary>Doppelklick in „Änderungskopplung“: öffnet die erste Datei des Paars, mit Strg die zweite.</summary>
      procedure CouplingDblClick(Sender: TObject);
      /// <summary>Enter in einer Liste wirkt wie ein Doppelklick.</summary>
      procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      /// <summary>Kontextmenü: Einträge nur mit gültiger Auswahl, „Auswirkung“ nur mit Rückruf OnImpact.</summary>
      procedure MenuPopup(Sender: TObject);
      /// <summary>Kontextmenü „Öffnen“.</summary>
      procedure MenuOpenClick(Sender: TObject);
      /// <summary>Kontextmenü „Verlauf“: zeigt die Commits des gewählten Eintrags.</summary>
      procedure MenuHistoryClick(Sender: TObject);
      /// <summary>Kontextmenü „Auswirkung“: reicht den gewählten Eintrag an OnImpact.</summary>
      procedure MenuImpactClick(Sender: TObject);
    end;
  private
    FParts: TParts;
    FHandlers: THandlers;
    FState: TState;
    /// <summary>Setzt die Ebene ("unit" oder "method"), füllt die Listen und behält die Auswahl nach Namen.</summary>
    procedure SetLevelValue(const AValue: string);
  protected
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Neue Daten zeigen; Ebene, Filter und Reiter bleiben, die Auswahl nach Name.</summary>
    procedure SetModel(const AModel: TAtlasHotspotModel);
    /// <summary>Statt der Daten ein Hinweis in der Statuszeile (kein Projekt, kein Server, keine
    /// Versionsverwaltung, Rechnen läuft); AKeep: bisherige Daten stehen lassen.</summary>
    procedure SetMessage(const AText: string; AKeep: Boolean);
    /// <summary>Zeile wählen (Nummer in Entries) und in Diagramm und Liste zeigen.</summary>
    procedure Select(AEntry: Integer);
    /// <summary>Zur Zeile springen (OnOpen).</summary>
    procedure OpenEntry(AEntry: Integer);
    /// <summary>Verlauf der Zeile im Reiter „Verlauf“ zeigen und hinspringen.</summary>
    procedure ShowHistory(AEntry: Integer);
    /// <summary>„Auswirkungen anzeigen“ für die Zeile (OnImpact).</summary>
    procedure ShowImpact(AEntry: Integer);
    /// <summary>Zeile für Zeile der Text einer Liste (für Tests und Bildschirmleser).</summary>
    function HotspotText: TArray<string>;
    /// <summary>Zeilen der Liste „Änderungskopplung“ als Text (für Tests).</summary>
    [TestSeam]
    function CouplingText: TArray<string>;
    /// <summary>Zeilen der Liste „Verlauf“ als Text (für Tests).</summary>
    [TestSeam]
    function HistoryText: TArray<string>;
    /// <summary>Gezeigte Daten der letzten Antwort.</summary>
    property Model: TAtlasHotspotModel read FState.Model;
    /// <summary>True, sobald Daten gezeigt werden.</summary>
    property HasModel: Boolean read FState.HasModel;
    /// <summary>Blasendiagramm.</summary>
    property Chart: TAtlasHotspotChartView read FParts.Chart;
    /// <summary>Reiter unter dem Diagramm.</summary>
    property Pages: TPageControl read FParts.Pages;
    /// <summary>Knopf „Neu berechnen“.</summary>
    property RefreshButton: TButton read FParts.Refresh;
    /// <summary>Knopf „Bericht speichern …“.</summary>
    property SaveButton: TButton read FParts.Save;
    /// <summary>Filter nach Unit- oder Methodennamen.</summary>
    property Filter: TEdit read FParts.Filter;
    /// <summary>Rangliste der Hotspots.</summary>
    property HotspotList: TListView read FParts.Hotspots;
    /// <summary>Angabe über dem Verlauf.</summary>
    property HistoryInfo: TLabel read FParts.HistoryInfo;
    /// <summary>Statuszeile.</summary>
    property StatusLabel: TLabel read FParts.Status;
    /// <summary>Kontextmenü der Rangliste und des Diagramms.</summary>
    property Menu: TPopupMenu read FParts.Menu;
    /// <summary>Gewählter Eintrag (Index, -1 = keiner).</summary>
    property Selected: Integer read FState.Selected;
    /// <summary>'unit' oder 'method'.</summary>
    property LevelValue: string read FState.LevelValue write SetLevelValue;
    /// <summary>„Neu berechnen“ gedrückt.</summary>
    property OnRefresh: TProc read FHandlers.OnRefresh write FHandlers.OnRefresh;
    /// <summary>Gewählte Zieldatei (.html, .md oder .json).</summary>
    property OnSave: TProc<string> read FHandlers.OnSave write FHandlers.OnSave;
    /// <summary>Ebene im Fenster gewechselt ('unit' oder 'method').</summary>
    property OnLevelChanged: TProc<string> read FHandlers.OnLevelChanged write FHandlers.OnLevelChanged;
    /// <summary>Vollständiger Pfad und Zeile ab 1 (1 = Anfang der Unit).</summary>
    property OnOpen: TProc<string, Integer> read FHandlers.OnOpen write FHandlers.OnOpen;
    /// <summary>Vollständiger Pfad, Zeile ab 1 und Methode (TFoo.Bar; '' auf Unit-Ebene).</summary>
    property OnImpact: TProc<string, Integer, string> read FHandlers.OnImpact write FHandlers.OnImpact;
  end;

implementation

uses
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.SplitPane,
  System.StrUtils,
  Winapi.Windows,
  System.Math,
  Vcl.Dialogs,
  Atlas.IDE.Analysis.Hotspots.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.BarCustomizer;

{$R *.dfm}

const
  cLevelValues: array[0..1] of string = ('unit', 'method');
  /// <summary>Feste Breite des Filterfelds bei 96 dpi; in der fließenden Leiste bricht es um.</summary>
  cFilterWidth = 200;
  /// <summary>Spaltenbreiten der Tabellen bei 96 dpi.</summary>
  cRankWidth = 36;
  cMethodWidth = 220;
  cUnitWidth = 220;
  cScoreWidth = 60;
  cChangesWidth = 80;
  cAuthorsWidth = 60;
  cComplexityWidth = 85;
  cLinesWidth = 60;
  cTrendWidth = 70;
  cLastWidth = 90;
  cFirstWidth = 200;
  cSecondWidth = 200;
  cSharedWidth = 80;
  cRatioWidth = 70;
  cRevisionWidth = 80;
  /// <summary>Breiten der Leiste bei 96 dpi.</summary>
  cRefreshWidth = 110;
  cSaveWidth = 130;
  cLevelWidth = 110;
  /// <summary>Höhe der Grafik und kleinste Höhe beim Ziehen des Teilers bei 96 dpi.</summary>
  cChartHeight = 220;
  cSplitterMinSize = 80;
  cDateWidth = 90;
  cAuthorWidth = 120;
  cSummaryWidth = 300;
  cHistoryLinesWidth = 70;

type
  THotspotsFrame = TAtlasHotspotsFrame;

function Entries(AFrame: THotspotsFrame): TArray<TAtlasHotspotEntry>;
begin
  Result := AFrame.FState.Model.Entries;
end;

function ValidEntry(AFrame: THotspotsFrame; AEntry: Integer): Boolean;
begin
  Result := (AEntry >= 0) and (AEntry < Length(Entries(AFrame)));
end;

function NewSheet(AFrame: THotspotsFrame; AText: TAtlasHotspotsTextId): TTabSheet;
begin
  // Ohne Reiter einhängen; CreateWnd zeigt ihn.
  Result := TAtlasControls.NewHiddenSheet(AFrame, AFrame.FParts.Pages, TAtlasHotspotsStrings.Text(AText));
  AFrame.FParts.Sheets := AFrame.FParts.Sheets + [Result];
end;

function NewList(AFrame: THotspotsFrame; AParent: TWinControl; AEvents: THotspotsFrame.TEvents): TListView;
begin
  Result := TAtlasListView.Create(AFrame);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.ViewStyle := vsReport;
  Result.RowSelect := True;
  Result.ReadOnly := True;
  Result.HideSelection := False;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung zu den Daten über TAtlasListRows.RowIndexOf.
  TAtlasListView.MakeSortable(Result);
  Result.OnKeyDown := AEvents.ListKeyDown;
end;

procedure AddColumn(AList: TListView; AText: TAtlasHotspotsTextId; AWidth96: Integer);
begin
  TAtlasListView.AddColumnTo(AList, TAtlasHotspotsStrings.Text(AText), AWidth96);
end;

procedure FillHotspotColumns(AFrame: THotspotsFrame);
var
  mList: TListView;
begin
  mList := AFrame.FParts.Hotspots;
  mList.Columns.BeginUpdate;
  try
    mList.Columns.Clear;
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColRank, cRankWidth);
    if AFrame.FState.LevelValue = cLevelValues[1] then
    begin
      AddColumn(mList, TAtlasHotspotsTextId.HotspotsColMethod, cMethodWidth);
    end
    else
    begin
      AddColumn(mList, TAtlasHotspotsTextId.HotspotsColUnit, cUnitWidth);
    end;
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColScore, cScoreWidth);
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColChanges, cChangesWidth);
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColAuthors, cAuthorsWidth);
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColComplexity, cComplexityWidth);
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColLines, cLinesWidth);
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColTrend, cTrendWidth);
    AddColumn(mList, TAtlasHotspotsTextId.HotspotsColLast, cLastWidth);
  finally
    mList.Columns.EndUpdate;
  end;
end;

function CanFill(AControl: TWinControl): Boolean;
begin
  Result := AControl.HandleAllocated or (GetParentForm(AControl) <> nil);
end;

procedure FillLevel(AFrame: THotspotsFrame);
var
  mLevel: TComboBox;
begin
  mLevel := AFrame.FParts.Level;
  if not CanFill(mLevel) then
  begin
    Exit;
  end;
  AFrame.FState.Updating := True;
  try
    mLevel.Items.BeginUpdate;
    try
      mLevel.Items.Clear;
      mLevel.Items.Add(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsLevelUnits));
      mLevel.Items.Add(TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsLevelMethods));
    finally
      mLevel.Items.EndUpdate;
    end;
    if AFrame.FState.LevelValue = cLevelValues[1] then
    begin
      mLevel.ItemIndex := 1;
    end
    else
    begin
      mLevel.ItemIndex := 0;
    end;
  finally
    AFrame.FState.Updating := False;
  end;
end;

function TrendCaption(const ATrend: string): string;
const
  cTrends: array[0..3] of string = ('rising', 'steady', 'falling', 'new');
  cTexts: array[0..3] of TAtlasHotspotsTextId = (TAtlasHotspotsTextId.HotspotsTrendRising,
    TAtlasHotspotsTextId.HotspotsTrendSteady, TAtlasHotspotsTextId.HotspotsTrendFalling,
    TAtlasHotspotsTextId.HotspotsTrendNew);
var
  mIndex: Integer;
begin
  Result := '';
  mIndex := IndexStr(ATrend, cTrends);
  if mIndex >= 0 then
  begin
    Result := TAtlasHotspotsStrings.Text(cTexts[mIndex]);
  end;
end;

procedure AddHotspotItem(AList: TListView; const AEntry: TAtlasHotspotEntry; ARank: Integer; ASelected: Boolean);
var
  mItem: TListItem;
begin
  mItem := AList.Items.Add;
  // Rang in der ganzen Liste, nicht in der gefilterten.
  mItem.Caption := IntToStr(ARank);
  mItem.SubItems.Add(AEntry.Caption);
  mItem.SubItems.Add(FormatFloat('0.00', AEntry.Score, FormatSettings));
  mItem.SubItems.Add(IntToStr(AEntry.Changes));
  mItem.SubItems.Add(IntToStr(AEntry.Authors));
  mItem.SubItems.Add(IntToStr(AEntry.Complexity));
  mItem.SubItems.Add(IntToStr(AEntry.Lines));
  mItem.SubItems.Add(TrendCaption(AEntry.Trend));
  mItem.SubItems.Add(Copy(AEntry.LastChange, 1, 10));
  if ASelected then
  begin
    mItem.Selected := True;
  end;
end;

procedure FillHotspots(AFrame: THotspotsFrame);
var
  mIndex: Integer;
  mAll: TArray<TAtlasHotspotEntry>;
  mRows: TArray<Integer>;
  mList: TListView;
begin
  mList := AFrame.FParts.Hotspots;
  if not CanFill(mList) then
  begin
    Exit;
  end;
  mAll := Entries(AFrame);
  mRows := AFrame.FState.Rows;
  AFrame.FState.Updating := True;
  mList.Items.BeginUpdate;
  try
    mList.Items.Clear;
    for mIndex := 0 to High(mRows) do
    begin
      AddHotspotItem(mList, mAll[mRows[mIndex]], mRows[mIndex] + 1, mRows[mIndex] = AFrame.FState.Selected);
    end;
  finally
    mList.Items.EndUpdate;
    TAtlasListView.ResortList(mList);
    AFrame.FState.Updating := False;
  end;
end;

procedure FillCoupling(AFrame: THotspotsFrame);
var
  mIndex: Integer;
  mItem: TListItem;
  mPair: TAtlasHotspotPair;
  mList: TListView;
begin
  mList := AFrame.FParts.Coupling;
  if not CanFill(mList) then
  begin
    Exit;
  end;
  mList.Items.BeginUpdate;
  try
    mList.Items.Clear;
    for mIndex in AFrame.FState.Pairs do
    begin
      mPair := AFrame.FState.Model.Coupling[mIndex];
      mItem := mList.Items.Add;
      mItem.Caption := mPair.FirstUnit;
      mItem.SubItems.Add(mPair.SecondUnit);
      mItem.SubItems.Add(IntToStr(mPair.Shared));
      mItem.SubItems.Add(IntToStr(Round(mPair.Ratio * 100)) + ' %');
    end;
  finally
    mList.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(mList);
end;

procedure AddCommitItem(AList: TListView; const ACommit: TAtlasHotspotCommit; const AVcs: string);
var
  mItem: TListItem;
begin
  mItem := AList.Items.Add;
  mItem.Caption := ACommit.ShortRevision(AVcs);
  mItem.SubItems.Add(Copy(ACommit.Date, 1, 10));
  mItem.SubItems.Add(ACommit.Author);
  mItem.SubItems.Add(ACommit.Summary);
  if ACommit.Added < 0 then
  begin
    mItem.SubItems.Add('');
  end
  else
  begin
    mItem.SubItems.Add('+' + IntToStr(ACommit.Added) + ' −' + IntToStr(ACommit.Deleted));
  end;
end;

procedure FillHistory(AFrame: THotspotsFrame);
var
  mEntry: TAtlasHotspotEntry;
  mCommit: TAtlasHotspotCommit;
  mList: TListView;
begin
  if not ValidEntry(AFrame, AFrame.FState.HistoryEntry) then
  begin
    AFrame.FState.HistoryEntry := -1;
    AFrame.FParts.HistoryInfo.Caption := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsHistoryNone);
  end
  else
  begin
    mEntry := Entries(AFrame)[AFrame.FState.HistoryEntry];
    AFrame.FParts.HistoryInfo.Caption := TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsHistoryOf,
      [mEntry.Caption, mEntry.Changes]);
  end;
  mList := AFrame.FParts.History;
  if not CanFill(mList) then
  begin
    Exit;
  end;
  mList.Items.BeginUpdate;
  try
    mList.Items.Clear;
    if AFrame.FState.HistoryEntry >= 0 then
    begin
      for mCommit in Entries(AFrame)[AFrame.FState.HistoryEntry].History do
      begin
        AddCommitItem(mList, mCommit, AFrame.FState.Model.Vcs);
      end;
    end;
  finally
    mList.Items.EndUpdate;
  end;
  TAtlasListView.ResortList(mList);
end;

function StatusText(const AState: THotspotsFrame.TState): string;
var
  mRange: string;
begin
  if AState.MessageText <> '' then
  begin
    Exit(AState.MessageText);
  end;
  Result := '';
  if not AState.HasModel then
  begin
    Exit;
  end;
  mRange := 'Git';
  if SameText(AState.Model.Vcs, 'svn') then
  begin
    mRange := 'SVN';
  end;
  mRange := TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsRange,
    [mRange, AState.Model.Months, Copy(AState.Model.Since, 1, 10), AState.Model.Commits]);
  Result := TAtlasHotspotsStrings.Fmt(TAtlasHotspotsTextId.HotspotsStatus, [mRange, Length(AState.Model.Units),
    Length(AState.Model.Methods), Length(AState.Model.Coupling)]);
end;

procedure UpdateStatus(AFrame: THotspotsFrame);
begin
  AFrame.FParts.Status.Caption := StatusText(AFrame.FState);
end;

procedure FillAll(AFrame: THotspotsFrame);
var
  mChart: TAtlasHotspotChartView;
begin
  AFrame.FState.Rows := AFrame.FState.Model.Filter(AFrame.FParts.Filter.Text);
  AFrame.FState.Pairs := AFrame.FState.Model.FilterCoupling(AFrame.FParts.Filter.Text);
  mChart := AFrame.FParts.Chart;
  if AFrame.FState.HasModel and (Length(Entries(AFrame)) = 0) then
  begin
    mChart.EmptyText := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsNoEntries);
  end
  else
  begin
    mChart.EmptyText := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsChartHint);
  end;
  mChart.SetEntries(Entries(AFrame), AFrame.FState.Rows);
  mChart.SelectEntry(AFrame.FState.Selected);
  FillHotspots(AFrame);
  FillCoupling(AFrame);
  FillHistory(AFrame);
  UpdateStatus(AFrame);
end;

procedure SelectRow(AFrame: THotspotsFrame; AEntry: Integer);
var
  mIndex: Integer;
  mList: TListView;
begin
  mList := AFrame.FParts.Hotspots;
  if not CanFill(mList) then
  begin
    Exit;
  end;
  AFrame.FState.Updating := True;
  try
    for mIndex := 0 to High(AFrame.FState.Rows) do
    begin
      if (AFrame.FState.Rows[mIndex] = AEntry) and (mIndex < mList.Items.Count) then
      begin
        TAtlasListRows.SelectRowIn(mList, mIndex, False, True);
        Exit;
      end;
    end;
    mList.Selected := nil;
  finally
    AFrame.FState.Updating := False;
  end;
end;

/// <summary>Neu berechnen, Bericht speichern, Ebene und Filter.</summary>
procedure BuildTop(AFrame: THotspotsFrame; AEvents: THotspotsFrame.TEvents);
var
  mTop: TFlowPanel;
  mFilterBar: TAtlasFilterBar;
begin
  // Fließende Leiste: bei schmalem Fenster brechen die Bedienelemente in weitere Zeilen um.
  mTop := TFlowPanel.Create(AFrame);
  mTop.Parent := AFrame;
  mTop.Align := alTop;
  mTop.BevelOuter := bvNone;
  mTop.ShowCaption := False;
  mTop.AutoWrap := True;
  mTop.AutoSize := True;
  TAtlasControlScaling.SetPadding(mTop, 2, 2, 2, 2);
  AFrame.FParts.Top := mTop;
  AFrame.FParts.Refresh := TButton.Create(AFrame);
  AFrame.FParts.Refresh.Parent := mTop;
  AFrame.FParts.Refresh.AlignWithMargins := True;
  AFrame.FParts.Refresh.Caption := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsRefresh);
  AFrame.FParts.Refresh.Width := AFrame.FParts.Refresh.ScaleValue(cRefreshWidth);
  AFrame.FParts.Refresh.OnClick := AEvents.RefreshClick;
  AFrame.FParts.Save := TButton.Create(AFrame);
  AFrame.FParts.Save.Parent := mTop;
  AFrame.FParts.Save.AlignWithMargins := True;
  AFrame.FParts.Save.Caption := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsSaveReport);
  AFrame.FParts.Save.Width := AFrame.FParts.Save.ScaleValue(cSaveWidth);
  AFrame.FParts.Save.OnClick := AEvents.SaveClick;
  AFrame.FParts.Level := TComboBox.Create(AFrame);
  AFrame.FParts.Level.Parent := mTop;
  AFrame.FParts.Level.AlignWithMargins := True;
  AFrame.FParts.Level.Style := csDropDownList;
  AFrame.FParts.Level.Width := AFrame.FParts.Level.ScaleValue(cLevelWidth);
  AFrame.FParts.Level.OnChange := AEvents.LevelChange;
  mFilterBar := TAtlasFilterBar.Create(AFrame);
  mFilterBar.Parent := mTop;
  mFilterBar.FitToEdit;
  // Feste Breite statt alClient, damit das Feld in der fließenden Leiste umbrechen kann.
  mFilterBar.Width := mFilterBar.ScaleValue(cFilterWidth);
  mFilterBar.Delay := 0;
  mFilterBar.OnFilter := AEvents.FilterChange;
  AFrame.FParts.Filter := mFilterBar.Edit;
  AFrame.FParts.Filter.TextHint := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsFilterHint);
end;

function NewMenuItem(AMenu: TPopupMenu; AText: TAtlasHotspotsTextId; const AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TAtlasMenus.Add(AMenu, TAtlasHotspotsStrings.Text(AText), AOnClick);
end;

/// <summary>Statuszeile und Kontextmenü.</summary>
procedure BuildStatusAndMenu(AFrame: THotspotsFrame; AEvents: THotspotsFrame.TEvents);
var
  mMenu: TPopupMenu;
begin
  AFrame.FParts.Status := TLabel.Create(AFrame);
  AFrame.FParts.Status.Parent := AFrame;
  AFrame.FParts.Status.Align := alBottom;
  AFrame.FParts.Status.AlignWithMargins := True;
  AFrame.FParts.Status.ShowAccelChar := False;
  AFrame.FParts.Status.EllipsisPosition := epEndEllipsis;
  AFrame.FParts.Status.Caption := '';
  mMenu := TPopupMenu.Create(AFrame);
  mMenu.OnPopup := AEvents.MenuPopup;
  AFrame.FParts.Menu := mMenu;
  AFrame.FParts.MenuOpen := NewMenuItem(mMenu, TAtlasHotspotsTextId.HotspotsMenuOpen, AEvents.MenuOpenClick);
  AFrame.FParts.MenuOpen.Default := True;
  AFrame.FParts.MenuHistory := NewMenuItem(mMenu, TAtlasHotspotsTextId.HotspotsMenuHistory,
    AEvents.MenuHistoryClick);
  AFrame.FParts.MenuImpact := NewMenuItem(mMenu, TAtlasHotspotsTextId.HotspotsMenuImpact, AEvents.MenuImpactClick);
end;

function ChartSelectHandler(AFrame: THotspotsFrame): TProc<Integer>;
begin
  Result :=
    procedure(AEntry: Integer)
    begin
      AFrame.Select(AEntry);
    end;
end;

function ChartOpenHandler(AFrame: THotspotsFrame): TProc<Integer>;
begin
  Result :=
    procedure(AEntry: Integer)
    begin
      AFrame.OpenEntry(AEntry);
    end;
end;

/// <summary>Blasendiagramm, Teiler und das PageControl der Reiter.</summary>
procedure BuildChart(AFrame: THotspotsFrame);
var
  mChart: TAtlasHotspotChartView;
begin
  mChart := TAtlasHotspotChartView.Create(AFrame);
  mChart.Parent := AFrame;
  mChart.Align := alTop;
  mChart.AlignWithMargins := True;
  mChart.Height := MulDiv(cChartHeight, AFrame.CurrentPPI, 96);
  mChart.EmptyText := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsChartHint);
  mChart.PopupMenu := AFrame.FParts.Menu;
  mChart.OnSelect := ChartSelectHandler(AFrame);
  mChart.OnOpen := ChartOpenHandler(AFrame);
  AFrame.FParts.Chart := mChart;
  AFrame.FParts.Splitter := TAtlasSplitPane.Place(AFrame, AFrame, mChart, alTop, cSplitterMinSize);
  AFrame.FParts.Pages := TPageControl.Create(AFrame);
  AFrame.FParts.Pages.Parent := AFrame;
  AFrame.FParts.Pages.Align := alClient;
  AFrame.FParts.Pages.AlignWithMargins := True;
end;

/// <summary>Reiter Hotspots, Änderungskopplung und Verlauf.</summary>
procedure BuildSheets(AFrame: THotspotsFrame; AEvents: THotspotsFrame.TEvents);
begin
  AFrame.FParts.HotspotSheet := NewSheet(AFrame, TAtlasHotspotsTextId.HotspotsTabHotspots);
  AFrame.FParts.Hotspots := NewList(AFrame, AFrame.FParts.HotspotSheet, AEvents);
  AFrame.FParts.Hotspots.PopupMenu := AFrame.FParts.Menu;
  AFrame.FParts.Hotspots.OnSelectItem := AEvents.HotspotsSelect;
  AFrame.FParts.Hotspots.OnDblClick := AEvents.HotspotsDblClick;
  AFrame.FParts.CouplingSheet := NewSheet(AFrame, TAtlasHotspotsTextId.HotspotsTabCoupling);
  AFrame.FParts.Coupling := NewList(AFrame, AFrame.FParts.CouplingSheet, AEvents);
  AFrame.FParts.Coupling.OnDblClick := AEvents.CouplingDblClick;
  AddColumn(AFrame.FParts.Coupling, TAtlasHotspotsTextId.HotspotsColFirst, cFirstWidth);
  AddColumn(AFrame.FParts.Coupling, TAtlasHotspotsTextId.HotspotsColSecond, cSecondWidth);
  AddColumn(AFrame.FParts.Coupling, TAtlasHotspotsTextId.HotspotsColShared, cSharedWidth);
  AddColumn(AFrame.FParts.Coupling, TAtlasHotspotsTextId.HotspotsColRatio, cRatioWidth);
  AFrame.FParts.HistorySheet := NewSheet(AFrame, TAtlasHotspotsTextId.HotspotsTabHistory);
  AFrame.FParts.HistoryInfo := TLabel.Create(AFrame);
  AFrame.FParts.HistoryInfo.Parent := AFrame.FParts.HistorySheet;
  AFrame.FParts.HistoryInfo.Align := alTop;
  AFrame.FParts.HistoryInfo.AlignWithMargins := True;
  AFrame.FParts.HistoryInfo.ShowAccelChar := False;
  AFrame.FParts.HistoryInfo.EllipsisPosition := epEndEllipsis;
  AFrame.FParts.HistoryInfo.Caption := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsHistoryNone);
  AFrame.FParts.History := NewList(AFrame, AFrame.FParts.HistorySheet, AEvents);
  AddColumn(AFrame.FParts.History, TAtlasHotspotsTextId.HotspotsColRevision, cRevisionWidth);
  AddColumn(AFrame.FParts.History, TAtlasHotspotsTextId.HotspotsColDate, cDateWidth);
  AddColumn(AFrame.FParts.History, TAtlasHotspotsTextId.HotspotsColAuthor, cAuthorWidth);
  AddColumn(AFrame.FParts.History, TAtlasHotspotsTextId.HotspotsColSummary, cSummaryWidth);
  AddColumn(AFrame.FParts.History, TAtlasHotspotsTextId.HotspotsColLines, cHistoryLinesWidth);
end;

{ TAtlasHotspotsFrame.TEvents }

constructor TAtlasHotspotsFrame.TEvents.Create(AFrame: TAtlasHotspotsFrame);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
end;

procedure TAtlasHotspotsFrame.TEvents.RefreshClick(Sender: TObject);
begin
  if Assigned(FFrame.FHandlers.OnRefresh) then
  begin
    FFrame.FHandlers.OnRefresh();
  end;
end;

procedure TAtlasHotspotsFrame.TEvents.SaveClick(Sender: TObject);
var
  mDialog: TSaveDialog;
begin
  mDialog := TSaveDialog.Create(nil);
  try
    mDialog.Filter := TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsSaveFilter);
    mDialog.DefaultExt := 'html';
    mDialog.Options := mDialog.Options + [ofOverwritePrompt, ofPathMustExist];
    if FFrame.FState.Model.Title <> '' then
    begin
      mDialog.FileName := 'Hotspots-' + FFrame.FState.Model.Title + '.html';
    end;
    if mDialog.Execute and Assigned(FFrame.FHandlers.OnSave) then
    begin
      FFrame.FHandlers.OnSave(mDialog.FileName);
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasHotspotsFrame.TEvents.LevelChange(Sender: TObject);
begin
  if FFrame.FState.Updating or (FFrame.FParts.Level.ItemIndex < 0) then
  begin
    Exit;
  end;
  FFrame.LevelValue := cLevelValues[EnsureRange(FFrame.FParts.Level.ItemIndex, 0, High(cLevelValues))];
  if Assigned(FFrame.FHandlers.OnLevelChanged) then
  begin
    FFrame.FHandlers.OnLevelChanged(FFrame.FState.LevelValue);
  end;
end;

procedure TAtlasHotspotsFrame.TEvents.FilterChange(Sender: TObject);
begin
  FillAll(FFrame);
  FFrame.Select(FFrame.FState.Selected);
end;

procedure TAtlasHotspotsFrame.TEvents.HotspotsSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if FFrame.FState.Updating or not Selected or (Item = nil) or
    (TAtlasListRows.RowIndexOf(Item) > High(FFrame.FState.Rows)) then
  begin
    Exit;
  end;
  FFrame.FState.Selected := FFrame.FState.Rows[TAtlasListRows.RowIndexOf(Item)];
  FFrame.FParts.Chart.SelectEntry(FFrame.FState.Selected);
end;

procedure TAtlasHotspotsFrame.TEvents.HotspotsDblClick(Sender: TObject);
begin
  FFrame.OpenEntry(FFrame.FState.Selected);
end;

procedure TAtlasHotspotsFrame.TEvents.CouplingDblClick(Sender: TObject);
var
  mPair: TAtlasHotspotPair;
  mList: TListView;
begin
  mList := FFrame.FParts.Coupling;
  if (mList.Selected = nil) or (TAtlasListRows.RowIndexOf(mList.Selected) > High(FFrame.FState.Pairs))
    or not Assigned(FFrame.FHandlers.OnOpen) then
  begin
    Exit;
  end;
  mPair := FFrame.FState.Model.Coupling[FFrame.FState.Pairs[TAtlasListRows.RowIndexOf(mList.Selected)]];
  if GetKeyState(VK_CONTROL) < 0 then
  begin
    FFrame.FHandlers.OnOpen(mPair.SecondFile, 1);
  end
  else
  begin
    FFrame.FHandlers.OnOpen(mPair.FirstFile, 1);
  end;
end;

procedure TAtlasHotspotsFrame.TEvents.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key <> VK_RETURN then
  begin
    Exit;
  end;
  if Sender = FFrame.FParts.Hotspots then
  begin
    HotspotsDblClick(Sender);
  end
  else if Sender = FFrame.FParts.Coupling then
  begin
    CouplingDblClick(Sender);
  end;
  Key := 0;
end;

procedure TAtlasHotspotsFrame.TEvents.MenuPopup(Sender: TObject);
var
  mHas: Boolean;
begin
  mHas := ValidEntry(FFrame, FFrame.FState.Selected);
  FFrame.FParts.MenuOpen.Enabled := mHas;
  FFrame.FParts.MenuHistory.Enabled := mHas;
  FFrame.FParts.MenuImpact.Enabled := mHas and Assigned(FFrame.FHandlers.OnImpact);
end;

procedure TAtlasHotspotsFrame.TEvents.MenuOpenClick(Sender: TObject);
begin
  FFrame.OpenEntry(FFrame.FState.Selected);
end;

procedure TAtlasHotspotsFrame.TEvents.MenuHistoryClick(Sender: TObject);
begin
  FFrame.ShowHistory(FFrame.FState.Selected);
end;

procedure TAtlasHotspotsFrame.TEvents.MenuImpactClick(Sender: TObject);
begin
  FFrame.ShowImpact(FFrame.FState.Selected);
end;

{ TAtlasHotspotsFrame }

/// <summary>Leiste anpassen (#3546): obere Leiste und Statuszeile; der Weg zurück auch im Kontextmenü der Listen.
/// </summary>
procedure CustomizeHotspotsBar(AFrame: TAtlasHotspotsFrame);
var
  mBars: TAtlasBarCustomizer;
begin
  mBars := TAtlasBarCustomizer.Create(AFrame, 'analysis.hotspots');
  mBars.AddControl('refresh', AFrame.FParts.Refresh);
  mBars.AddControl('saveReport', AFrame.FParts.Save);
  mBars.EndGroup;
  mBars.Add('level', TAtlasHotspotsStrings.Text(TAtlasHotspotsTextId.HotspotsLevelCaption), [AFrame.FParts.Level]);
  mBars.Add('filter', TAtlasBarCustomizer.Text(TAtlasBarTextId.SearchField), [AFrame.FParts.Filter.Parent]);
  mBars.SetOnHide('filter',
    procedure
    begin
      AFrame.FParts.Filter.Text := '';
    end);
  mBars.EndGroup;
  mBars.Add('status', TAtlasBarCustomizer.Text(TAtlasBarTextId.StatusLine), [AFrame.FParts.Status]);
  mBars.AddBars([AFrame.FParts.Top]);
  mBars.AttachMenu(AFrame.FParts.Status);
  mBars.AddToMenu(AFrame.FParts.Menu, -1);
  mBars.Load;
end;

constructor TAtlasHotspotsFrame.Create(AOwner: TComponent);
var
  mEvents: TEvents;
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FState.LevelValue := cLevelValues[0];
  FState.Selected := -1;
  FState.HistoryEntry := -1;
  mEvents := TEvents.Create(Self);
  BuildTop(Self, mEvents);
  BuildStatusAndMenu(Self, mEvents);
  BuildChart(Self);
  BuildSheets(Self, mEvents);
  FillHotspotColumns(Self);
  CustomizeHotspotsBar(Self);
end;

procedure TAtlasHotspotsFrame.CreateWnd;
var
  mSheet: TTabSheet;
begin
  inherited CreateWnd;
  for mSheet in FParts.Sheets do
  begin
    mSheet.TabVisible := True;
  end;
  if (FParts.Pages.ActivePage = nil) and (Length(FParts.Sheets) > 0) then
  begin
    FParts.Pages.ActivePage := FParts.Sheets[0];
  end;
  // Combo und Listen halten ihre Einträge im Fenster: erst jetzt füllen.
  FillLevel(Self);
  FillAll(Self);
end;

/// <summary>Erste (höchstbewertete) Zeile der Unit AUnitName; -1 ohne.</summary>
function FirstOfUnit(AFrame: THotspotsFrame; const AUnitName: string): Integer;
var
  mIndex: Integer;
  mAll: TArray<TAtlasHotspotEntry>;
begin
  mAll := Entries(AFrame);
  for mIndex := 0 to High(mAll) do
  begin
    if SameText(mAll[mIndex].UnitName, AUnitName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasHotspotsFrame.SetLevelValue(const AValue: string);
var
  mValue: string;
  mSelected: string;
begin
  mValue := cLevelValues[0];
  if AValue = cLevelValues[1] then
  begin
    mValue := cLevelValues[1];
  end;
  if mValue = FState.LevelValue then
  begin
    FillLevel(Self);
    Exit;
  end;
  // Die Auswahl bleibt über die Unit erhalten, wenn es sie auf der anderen Ebene gibt.
  mSelected := '';
  if ValidEntry(Self, FState.Selected) then
  begin
    mSelected := Entries(Self)[FState.Selected].UnitName;
  end;
  FState.LevelValue := mValue;
  FState.Model.Level := mValue;
  FState.Selected := -1;
  FState.HistoryEntry := -1;
  FillLevel(Self);
  FillHotspotColumns(Self);
  FillAll(Self);
  if (mSelected <> '') and (FirstOfUnit(Self, mSelected) >= 0) then
  begin
    Select(FirstOfUnit(Self, mSelected));
  end;
end;

procedure TAtlasHotspotsFrame.SetModel(const AModel: TAtlasHotspotModel);
var
  mCaption: string;
  mIndex: Integer;
  mAll: TArray<TAtlasHotspotEntry>;
begin
  mCaption := '';
  if ValidEntry(Self, FState.Selected) then
  begin
    mCaption := Entries(Self)[FState.Selected].Caption + #1 + Entries(Self)[FState.Selected].Path;
  end;
  FState.Model := AModel;
  FState.Model.Level := FState.LevelValue;
  FState.HasModel := True;
  FState.MessageText := '';
  FState.Selected := -1;
  FState.HistoryEntry := -1;
  FillAll(Self);
  if mCaption = '' then
  begin
    Exit;
  end;
  mAll := Entries(Self);
  for mIndex in FState.Model.Filter('') do
  begin
    if mAll[mIndex].Caption + #1 + mAll[mIndex].Path = mCaption then
    begin
      Select(mIndex);
      Break;
    end;
  end;
end;

procedure TAtlasHotspotsFrame.SetMessage(const AText: string; AKeep: Boolean);
begin
  FState.MessageText := AText;
  if not AKeep then
  begin
    FState.Model := Default(TAtlasHotspotModel);
    FState.Model.Level := FState.LevelValue;
    FState.HasModel := False;
    FState.Selected := -1;
    FState.HistoryEntry := -1;
    FillAll(Self);
  end;
  UpdateStatus(Self);
end;

procedure TAtlasHotspotsFrame.Select(AEntry: Integer);
begin
  if not ValidEntry(Self, AEntry) then
  begin
    AEntry := -1;
  end;
  FState.Selected := AEntry;
  FParts.Chart.SelectEntry(AEntry);
  SelectRow(Self, AEntry);
end;

procedure TAtlasHotspotsFrame.OpenEntry(AEntry: Integer);
var
  mEntry: TAtlasHotspotEntry;
begin
  if not ValidEntry(Self, AEntry) or not Assigned(FHandlers.OnOpen) then
  begin
    Exit;
  end;
  mEntry := Entries(Self)[AEntry];
  FHandlers.OnOpen(mEntry.FileName, Max(1, mEntry.Line));
end;

procedure TAtlasHotspotsFrame.ShowHistory(AEntry: Integer);
begin
  if not ValidEntry(Self, AEntry) then
  begin
    Exit;
  end;
  Select(AEntry);
  FState.HistoryEntry := AEntry;
  FillHistory(Self);
  FParts.Pages.ActivePage := FParts.HistorySheet;
  OpenEntry(AEntry);
end;

procedure TAtlasHotspotsFrame.ShowImpact(AEntry: Integer);
var
  mEntry: TAtlasHotspotEntry;
begin
  if not ValidEntry(Self, AEntry) or not Assigned(FHandlers.OnImpact) then
  begin
    Exit;
  end;
  mEntry := Entries(Self)[AEntry];
  FHandlers.OnImpact(mEntry.FileName, Max(1, mEntry.Line), mEntry.Method);
end;

function TAtlasHotspotsFrame.HotspotText: TArray<string>;
begin
  Result := TAtlasListView.RowsText(FParts.Hotspots);
end;

function TAtlasHotspotsFrame.CouplingText: TArray<string>;
begin
  Result := TAtlasListView.RowsText(FParts.Coupling);
end;

function TAtlasHotspotsFrame.HistoryText: TArray<string>;
begin
  Result := TAtlasListView.RowsText(FParts.History);
end;

end.
