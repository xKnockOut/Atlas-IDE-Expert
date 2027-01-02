/// <summary>Bausteine für den Abschnitt Issue-Tracker im Optionsdialog: Zeilen, Haken zur IDE und Grundklasse der
/// Teile.</summary>
/// <remarks>
/// Bausteine für den Abschnitt Issue-Tracker im Optionsdialog (#1455):
/// - TAtlasTrackerSettingsRows legt Zeilen über IAtlasSettingsSectionHost an
///   (gebundene Felder, eigene Zeilen mit Beschriftung, Knöpfe, Tabellen,
///   Hinweise). Eigene Steuerelemente gehören einem Besitzer, den Detach
///   freigibt; danach legt nichts mehr Zeilen an.
/// - TAtlasTrackerSettingsHooks: Haken zur IDE (Token, Prüfung, Projekt, Werte
///   vom Tracker …). Atlas.IDE.Tracker.Shell.SettingsProvider setzt sie; ohne Haken keine
///   Prüfung, kein Token. Der Abschnitt gibt sie in Close frei (Regel 3).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.SettingsRows;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Hosting.ValueBox,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Projects,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTables,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts;

type
  /// <summary>Zustand des Tokens einer Tracker-Verbindung (#1260), ohne Netz.</summary>
  TAtlasTrackerStateEvent = reference to function(const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus;
  /// <summary>Knopf an einer Tracker-Verbindung (#1260): Token hinterlegen, prüfen, entfernen.</summary>
  TAtlasTrackerConnectionEvent = reference to procedure(const AConnection: TAtlasTrackerConnection);
  /// <summary>„Hinzufügen …“ der Tabelle Projekte (#1261): .dproj bzw. .groupproj (AFolder False) oder Ordner
  /// wählen; False bei Abbruch.</summary>
  TAtlasTrackerBrowseEvent = reference to function(AFolder: Boolean; out APath: string): Boolean;
  /// <summary>„Bearbeiten …“ der Tabelle Abfragen (#1263): AQuery im Dialog ändern; True bei OK. ATaken: Namen der
  /// übrigen Abfragen.</summary>
  TAtlasTrackerQueryEditEvent = reference to function(var AQuery: TAtlasTrackerQuery;
    const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>): Boolean;
  /// <summary>„Werte vom Tracker laden“ (#1266) für AConnection mit dem Zustandsfeld AStateField; das Ergebnis meldet
  /// TrackerValuesDone.</summary>
  TAtlasTrackerValuesEvent = reference to procedure(const AConnection: TAtlasTrackerConnection;
    const AStateField: string);
  /// <summary>„Prüfen“ der Arbeitskopien (#1926): je Ordner Art und Branch im Hintergrund; ADone bekommt je Ordner
  /// eine Zeile (Hauptthread).</summary>
  TAtlasTrackerPathsCheckEvent = reference to procedure(const AFolders: TArray<string>;
    const ADone: TProc<TArray<string>>);
  /// <summary>„Vorschlagen …“ (#1929): Dialog mit Funden für AMapping; True und die angehakten Ordner in APaths bei
  /// „Übernehmen“, True mit leerem APaths nach „Ordner selbst wählen …“.</summary>
  TAtlasTrackerPathsSuggestEvent = reference to function(const AMapping: TAtlasTrackerProjectMapping;
    out APaths: TArray<string>): Boolean;
  /// <summary>Eine Tabelle hat sich geändert; die folgenden bauen neu auf.</summary>
  TAtlasTrackerTableChanged = procedure of object;

  /// <summary>Haken des Abschnitts zur IDE (nil = Knopf gesperrt bzw. Vorgabe) und die Regeln hinter den Zeilen.
  /// </summary>
  TAtlasTrackerSettingsHooks = class
  private
    FTexts: IAtlasTrackerSettingsTexts;
    FPlan: IAtlasTrackerSettingsPlan;
    FOnState: TAtlasTrackerStateEvent;
    FOnToken: TAtlasTrackerConnectionEvent;
    FOnCheck: TAtlasTrackerConnectionEvent;
    FOnRemove: TAtlasTrackerConnectionEvent;
    FOnTeam: TFunc<TArray<TAtlasTrackerConnection>>;
    FOnValues: TAtlasTrackerValuesEvent;
    FOnQueryTest: TAtlasQueryTestEvent;
    FOnQueryAssist: TFunc<IAtlasQueryAssist>;
    FOnQueryEdit: TAtlasTrackerQueryEditEvent;
    FOnContext: TFunc<TAtlasTrackerProjectContext>;
    FOnBrowse: TAtlasTrackerBrowseEvent;
    FOnCheckPaths: TAtlasTrackerPathsCheckEvent;
    FOnSuggestPaths: TAtlasTrackerPathsSuggestEvent;
  public
    /// <summary>Haken ohne Ereignisse; ATexts und APlan: Umrechnungen und Regeln, nach denen die Zeilen arbeiten.
    /// </summary>
    constructor Create(const ATexts: IAtlasTrackerSettingsTexts; const APlan: IAtlasTrackerSettingsPlan);
    /// <summary>Umrechnung zwischen gespeicherten Werten und Eingabefeldern.</summary>
    property Texts: IAtlasTrackerSettingsTexts read FTexts;
    /// <summary>Regel, bei welchem Tracker eine Abfrage fragt.</summary>
    property Plan: IAtlasTrackerSettingsPlan read FPlan;
    /// <summary>Zustand je Server (ohne Netz); nil = „fehlt“.</summary>
    property OnState: TAtlasTrackerStateEvent read FOnState write FOnState;
    /// <summary>„Token hinterlegen …“ für die gewählte Verbindung; danach baut die Tabelle neu auf.</summary>
    property OnToken: TAtlasTrackerConnectionEvent read FOnToken write FOnToken;
    /// <summary>„Verbindung prüfen“ im Hintergrund; das Ergebnis meldet TrackerCheckDone.</summary>
    property OnCheck: TAtlasTrackerConnectionEvent read FOnCheck write FOnCheck;
    /// <summary>Vor dem Entfernen einer Verbindung: fragt, ob das Token mit entfernt werden soll.</summary>
    property OnRemove: TAtlasTrackerConnectionEvent read FOnRemove write FOnRemove;
    /// <summary>Verbindung aus der .atlas des aktiven Projekts; leer ohne.</summary>
    property OnTeam: TFunc<TArray<TAtlasTrackerConnection>> read FOnTeam write FOnTeam;
    /// <summary>„Werte vom Tracker laden“ (#1266) im Hintergrund; das Ergebnis meldet TrackerValuesDone.</summary>
    property OnValues: TAtlasTrackerValuesEvent read FOnValues write FOnValues;
    /// <summary>„Testen“ im Dialog „Abfrage bearbeiten“ (#1263); nil = Knopf gesperrt.</summary>
    property OnQueryTest: TAtlasQueryTestEvent read FOnQueryTest write FOnQueryTest;
    /// <summary>Hilfe beim Tippen einer Abfrage (#2438), gefragt je Zeile und Dialog; nil oder ohne Ergebnis = aus.
    /// </summary>
    property OnQueryAssist: TFunc<IAtlasQueryAssist> read FOnQueryAssist write FOnQueryAssist;
    /// <summary>Statt des Dialogs (Tests); nil = TAtlasTrackerQueryDialog.</summary>
    [TestSeam]
    property OnQueryEdit: TAtlasTrackerQueryEditEvent read FOnQueryEdit write FOnQueryEdit;
    /// <summary>Tabelle Projekte (#1261): aktives Projekt, geöffnete .groupproj und Zeile aus der .atlas.</summary>
    property OnContext: TFunc<TAtlasTrackerProjectContext> read FOnContext write FOnContext;
    /// <summary>„Hinzufügen …“ (#1261); nil = Datei- bzw. Ordnerauswahl von Windows.</summary>
    property OnBrowse: TAtlasTrackerBrowseEvent read FOnBrowse write FOnBrowse;
    /// <summary>„Prüfen“ der Arbeitskopien (#1926); nil = Knopf gesperrt.</summary>
    property OnCheckPaths: TAtlasTrackerPathsCheckEvent read FOnCheckPaths write FOnCheckPaths;
    /// <summary>„Vorschlagen …“ (#1929); nil = kein Knopf (auch mit issues.suggestPaths aus).</summary>
    property OnSuggestPaths: TAtlasTrackerPathsSuggestEvent read FOnSuggestPaths write FOnSuggestPaths;
  end;

  /// <summary>Zeilen des Abschnitts über den Host der Seite. Maße an den Bausteinen (Höhe, Breite, Lage) in
  /// logischen Pixeln (96 dpi); skaliert wird in den Bausteinen.</summary>
  TAtlasTrackerSettingsRows = class
  public const
    cRowHeight = 26;
    cButtonRow = 32;
    cNoteRow = 18;
    cHintRow = 34;
    cListRow = 110;
    cFieldLeft = 90;
    cFieldWidth = 180;
    cWideWidth = 376;
    cButtonWidth = 100;
    cWideButtonWidth = 140;
    cButtonGap = 6;
  private
    FHost: IAtlasSettingsSectionHost;
    FOwner: TComponent;
    /// <summary>Beschriftung ACaption auf AParent anlegen.</summary>
    function AddLabel(AParent: TWinControl; const ACaption: string): TLabel;
  public
    /// <summary>Zeilen über AHost; eigene Steuerelemente gehören einem eigenen Besitzer.</summary>
    constructor Create(const AHost: IAtlasSettingsSectionHost);
    destructor Destroy; override;
    /// <summary>Die Seite schließt: eigene Steuerelemente freigeben, den Host vergessen.</summary>
    procedure Detach;
    /// <summary>Ist der Host noch da (vor Detach)?</summary>
    function Active: Boolean;
    /// <summary>Überschrift ACaption anfügen.</summary>
    procedure AddTitle(const ACaption: string);
    /// <summary>Leere Zeile der Höhe AHeight anfügen.</summary>
    function AddPanel(AHeight: Integer): TWinControl;
    /// <summary>Eigene Zeile, deren Wert unter AKey steht (Punkt, Zurücksetzen, Sperre).</summary>
    function AddKeyedPanel(AHeight: Integer; const AKey: string): TWinControl;
    /// <summary>Gebundenen Schalter AKey anfügen.</summary>
    function AddCheck(const AKey, ACaption: string): TCheckBox;
    /// <summary>Schalter anfügen, den der Abschnitt selbst liest und schreibt; Punkt und Zurücksetzen nach AKey
    /// (mehrere Schalter für eine Liste).</summary>
    function AddOwnCheck(const AKey, ACaption: string): TCheckBox;
    /// <summary>Gebundenes Zahlenfeld AKey anfügen.</summary>
    function AddNumber(const AKey, ACaption: string): TEdit;
    /// <summary>Gebundenes Textfeld AKey anfügen.</summary>
    function AddText(const AKey, ACaption: string): TEdit;
    /// <summary>Gebundene Klappliste AKey mit Beschriftungen und Werten anfügen.</summary>
    function AddChoice(const AKey, ACaption: string; const ACaptions, AValues: TArray<string>): TAtlasChoiceBox;
    /// <summary>Zeile: Beschriftung links, AControl (Breite AWidth) rechts daneben.</summary>
    function AddLabelled(const ACaption: string; AControl: TWinControl; AWidth: Integer): TWinControl;
    /// <summary>Wie AddLabelled, AControl in voller Breite und Höhe AHeight.</summary>
    function AddTallLabelled(const ACaption: string; AControl: TWinControl; AHeight: Integer): TWinControl;
    /// <summary>Knopf in AParent an ALeft.</summary>
    function AddButton(AParent: TWinControl; ALeft, AWidth: Integer; const ACaption: string;
      AClick: TNotifyEvent): TButton;
    /// <summary>Tabelle in voller Größe von AParent; Zeilen erst mit Fenster (ListReady).</summary>
    function AddList(AParent: TWinControl; ASelect: TLVSelectItemEvent): TListView;
    /// <summary>Spalte ACaption mit Breite AWidth an AList anfügen.</summary>
    class procedure AddColumn(AList: TListView; const ACaption: string; AWidth: Integer); static;
    /// <summary>Zeile mit einem Hinweis unter den Feldern (Grund, warum eine Eingabe nicht greift) bei AAnchor.
    /// </summary>
    function AddNote(AAnchor: TControl): TLabel;
    /// <summary>Umbrochener grauer Hinweis bei AAnchor.</summary>
    procedure AddHint(const ACaption: string; AAnchor: TControl);
    /// <summary>Klappliste mit Werten vom Tracker in eigener Zeile unter AKey (#1266).</summary>
    function AddValueBox(const AKey, ACaption: string; ALeft: Integer): TAtlasValueBox;
    /// <summary>Eingabefeld mit Änderungsereignis AChange anlegen (noch ohne Zeile).</summary>
    function NewEdit(AChange: TNotifyEvent): TEdit;
    /// <summary>Zeile ARow unter AAnchor einordnen.</summary>
    procedure Attach(ARow, AAnchor: TControl);
    /// <summary>Über den Host: Eine Sperre durch den Hauptschalter bleibt bestehen.</summary>
    procedure Allow(AControl: TControl; AEnabled: Boolean);
    /// <summary>Hat AControl schon ein Fenster für Zeilen?</summary>
    function ListReady(AControl: TWinControl): Boolean;
    /// <summary>Zur Zeile AKey blättern; False, wenn es sie nicht gibt.</summary>
    function Reveal(const AKey: string): Boolean;
    /// <summary>Fokus auf AControl, wenn es ihn nehmen kann.</summary>
    class procedure Focus(AControl: TWinControl); static;
    /// <summary>Besitzer der eigenen Steuerelemente.</summary>
    property Owner: TComponent read FOwner;
  end;

  /// <summary>Gemeinsamer Teil der Seiten des Abschnitts (Verbindungen, Projekte, Abfragen, Bausteine, Ablauf):
  /// Zeilen, Hooks und Tabellen; FFilling ist gesetzt, während die Seite ihre Liste füllt.</summary>
  TAtlasTrackerSettingsPart = class
  protected
    FRows: TAtlasTrackerSettingsRows;
    FHooks: TAtlasTrackerSettingsHooks;
    FTables: IAtlasTrackerSettingsTables;
    FFilling: Boolean;
    /// <summary>Zuletzt geladene Werte vom Tracker.</summary>
    FLoaded: TAtlasTrackerValueSet;
    /// <summary>Name der Verbindung, von der FLoaded stammt.</summary>
    FLoadedFrom: string;
    /// <summary>Werte AValues der Verbindung AConnection für LoadedOf merken.</summary>
    procedure KeepLoaded(const AConnection: string; const AValues: TAtlasTrackerValueSet);
    /// <summary>Geladene Werte der Verbindung AConnection; leer, wenn die geladenen von einer anderen stammen.
    /// </summary>
    function LoadedOf(const AConnection: string): TAtlasTrackerValueSet;
    /// <summary>In der Liste gewählte Zeile AItem in ATable wählen, dann AFill. Nicht beim Füllen und nicht
    /// beim Abwählen.</summary>
    procedure TakeSelection(AItem: TListItem; ASelected: Boolean; const ATable: IAtlasTrackerSettingsTable;
      const AFill: TProc);
    /// <summary>Gewählte Zeile aus ATable entfernen und die Seite neu zeigen (ARefresh), wenn sie änderbar ist.
    /// </summary>
    class procedure RemoveSelected(const ATable: IAtlasTrackerRowTable; const ARefresh: TProc); static;
  public
    /// <summary>Teil über Zeilen, Haken und Tabellen.</summary>
    constructor Create(ARows: TAtlasTrackerSettingsRows; AHooks: TAtlasTrackerSettingsHooks;
      const ATables: IAtlasTrackerSettingsTables);
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.ListView.Rows,
  Atlas.Vcl.Options.RowButton,
  Atlas.Vcl.Theme.Service;

const
  cLabelTop = 5;
  cControlTop = 1;

{ TAtlasTrackerSettingsHooks }

constructor TAtlasTrackerSettingsHooks.Create(const ATexts: IAtlasTrackerSettingsTexts;
  const APlan: IAtlasTrackerSettingsPlan);
begin
  inherited Create;
  FTexts := ATexts;
  FPlan := APlan;
end;

{ TAtlasTrackerSettingsRows }

constructor TAtlasTrackerSettingsRows.Create(const AHost: IAtlasSettingsSectionHost);
begin
  inherited Create;
  FHost := AHost;
  FOwner := TComponent.Create(nil);
end;

destructor TAtlasTrackerSettingsRows.Destroy;
begin
  Detach;
  inherited Destroy;
end;

function TAtlasTrackerSettingsRows.AddLabel(AParent: TWinControl; const ACaption: string): TLabel;
begin
  Result := TLabel.Create(FOwner);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := 0;
  Result.Top := Result.ScaleValue(cLabelTop);
end;

procedure TAtlasTrackerSettingsRows.Detach;
begin
  FHost := nil;
  // Die Zeilen gehören der Seite; die Elemente darin dem Abschnitt.
  FreeAndNil(FOwner);
end;

function TAtlasTrackerSettingsRows.Active: Boolean;
begin
  Result := FHost <> nil;
end;

procedure TAtlasTrackerSettingsRows.AddTitle(const ACaption: string);
begin
  FHost.AddTitle(ACaption);
end;

function TAtlasTrackerSettingsRows.AddPanel(AHeight: Integer): TWinControl;
begin
  Result := FHost.AddRow(AHeight, nil) as TWinControl;
end;

function TAtlasTrackerSettingsRows.AddKeyedPanel(AHeight: Integer; const AKey: string): TWinControl;
begin
  Result := FHost.AddRow(AHeight, TArray<string>.Create(AKey)) as TWinControl;
end;

function TAtlasTrackerSettingsRows.AddCheck(const AKey, ACaption: string): TCheckBox;
begin
  Result := FHost.AddSwitch(AKey, ACaption) as TCheckBox;
end;

function TAtlasTrackerSettingsRows.AddOwnCheck(const AKey, ACaption: string): TCheckBox;
begin
  Result := FHost.AddOwnCheck(ACaption, TArray<string>.Create(AKey)) as TCheckBox;
end;

function TAtlasTrackerSettingsRows.AddNumber(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddNumber(AKey, ACaption) as TEdit;
end;

function TAtlasTrackerSettingsRows.AddText(const AKey, ACaption: string): TEdit;
begin
  Result := FHost.AddText(AKey, ACaption) as TEdit;
end;

function TAtlasTrackerSettingsRows.AddChoice(const AKey, ACaption: string;
  const ACaptions, AValues: TArray<string>): TAtlasChoiceBox;
begin
  Result := FHost.AddChoice(AKey, ACaption, ACaptions, AValues) as TAtlasChoiceBox;
end;

function TAtlasTrackerSettingsRows.AddLabelled(const ACaption: string; AControl: TWinControl;
  AWidth: Integer): TWinControl;
begin
  Result := AddPanel(cRowHeight);
  AddLabel(Result, ACaption + ':');
  AControl.Parent := Result;
  AControl.Left := AControl.ScaleValue(cFieldLeft);
  AControl.Top := cControlTop;
  AControl.Width := AControl.ScaleValue(AWidth);
  if AWidth >= cWideWidth then
  begin
    AControl.Anchors := [akLeft, akTop, akRight];
  end;
end;

function TAtlasTrackerSettingsRows.AddTallLabelled(const ACaption: string; AControl: TWinControl;
  AHeight: Integer): TWinControl;
begin
  Result := AddPanel(AHeight);
  AddLabel(Result, ACaption + ':');
  AControl.Parent := Result;
  AControl.Left := AControl.ScaleValue(cFieldLeft);
  AControl.Top := cControlTop;
  AControl.Width := AControl.ScaleValue(cWideWidth);
  AControl.Height := AControl.ScaleValue(AHeight - cControlTop - cControlTop);
  AControl.Anchors := [akLeft, akTop, akRight];
end;

function TAtlasTrackerSettingsRows.AddButton(AParent: TWinControl; ALeft, AWidth: Integer; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := TAtlasSettingsRowButton.New(FOwner, AParent, ALeft, AWidth, ACaption, AClick);
end;

function TAtlasTrackerSettingsRows.AddList(AParent: TWinControl; ASelect: TLVSelectItemEvent): TListView;
begin
  Result := TAtlasListView.Create(FOwner);
  Result.Parent := AParent;
  Result.Align := alClient;
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  // Klick auf den Spaltenkopf sortiert (#3878); Zuordnung über TAtlasListRows.RowIndexOf bzw. FindRow.
  TAtlasListView.MakeSortable(Result);
  Result.OnSelectItem := ASelect;
end;

class procedure TAtlasTrackerSettingsRows.AddColumn(AList: TListView; const ACaption: string; AWidth: Integer);
begin
  TAtlasListView.AddColumnTo(AList, ACaption, AWidth);
end;

function TAtlasTrackerSettingsRows.AddNote(AAnchor: TControl): TLabel;
var
  mPanel: TWinControl;
begin
  mPanel := AddPanel(cNoteRow);
  Result := TLabel.Create(FOwner);
  Result.Parent := mPanel;
  Result.Left := Result.ScaleValue(cFieldLeft);
  Result.Top := cControlTop;
  Result.Font.Color := clRed;
  Attach(mPanel, AAnchor);
end;

procedure TAtlasTrackerSettingsRows.AddHint(const ACaption: string; AAnchor: TControl);
var
  mPanel: TWinControl;
  mHint: TLabel;
begin
  mPanel := AddPanel(cHintRow);
  mHint := TAtlasWrapLabel.Create(FOwner);
  mHint.Parent := mPanel;
  mHint.Align := alClient;
  TAtlasUiTheme.UseFontColor(mHint, clGrayText);
  mHint.Caption := ACaption;
  Attach(mPanel, AAnchor);
end;

function TAtlasTrackerSettingsRows.AddValueBox(const AKey, ACaption: string; ALeft: Integer): TAtlasValueBox;
var
  mPanel: TWinControl;
begin
  mPanel := AddKeyedPanel(cRowHeight, AKey);
  AddLabel(mPanel, ACaption);
  Result := TAtlasValueBox.Create(FOwner);
  Result.Parent := mPanel;
  Result.Left := Result.ScaleValue(ALeft);
  Result.Top := cControlTop;
  Result.Width := Result.ScaleValue(cFieldWidth);
end;

function TAtlasTrackerSettingsRows.NewEdit(AChange: TNotifyEvent): TEdit;
begin
  Result := TEdit.Create(FOwner);
  Result.OnChange := AChange;
end;

procedure TAtlasTrackerSettingsRows.Attach(ARow, AAnchor: TControl);
begin
  FHost.Attach(ARow, AAnchor);
end;

procedure TAtlasTrackerSettingsRows.Allow(AControl: TControl; AEnabled: Boolean);
begin
  if FHost <> nil then
  begin
    FHost.Allow(AControl, AEnabled);
  end
  else
  begin
    AControl.Enabled := AEnabled;
  end;
end;

function TAtlasTrackerSettingsRows.ListReady(AControl: TWinControl): Boolean;
begin
  Result := (FHost <> nil) and FHost.ListReady(AControl);
end;

function TAtlasTrackerSettingsRows.Reveal(const AKey: string): Boolean;
begin
  Result := (FHost <> nil) and FHost.Reveal(AKey);
end;

class procedure TAtlasTrackerSettingsRows.Focus(AControl: TWinControl);
begin
  if AControl.CanFocus and AControl.Showing then
  begin
    AControl.SetFocus;
  end;
end;

{ TAtlasTrackerSettingsPart }

constructor TAtlasTrackerSettingsPart.Create(ARows: TAtlasTrackerSettingsRows; AHooks: TAtlasTrackerSettingsHooks;
  const ATables: IAtlasTrackerSettingsTables);
begin
  inherited Create;
  FRows := ARows;
  FHooks := AHooks;
  FTables := ATables;
end;

procedure TAtlasTrackerSettingsPart.KeepLoaded(const AConnection: string; const AValues: TAtlasTrackerValueSet);
begin
  FLoaded := AValues;
  FLoadedFrom := AConnection;
end;

function TAtlasTrackerSettingsPart.LoadedOf(const AConnection: string): TAtlasTrackerValueSet;
begin
  Result := Default(TAtlasTrackerValueSet);
  if SameText(AConnection, FLoadedFrom) then
  begin
    Result := FLoaded;
  end;
end;

procedure TAtlasTrackerSettingsPart.TakeSelection(AItem: TListItem; ASelected: Boolean;
  const ATable: IAtlasTrackerSettingsTable; const AFill: TProc);
begin
  if FFilling or not ASelected or (AItem = nil) then
  begin
    Exit;
  end;
  ATable.Select(TAtlasListRows.RowIndexOf(AItem));
  AFill();
end;

class procedure TAtlasTrackerSettingsPart.RemoveSelected(const ATable: IAtlasTrackerRowTable; const ARefresh: TProc);
begin
  if ATable.Editable then
  begin
    ATable.Remove;
    ARefresh();
  end;
end;

end.
