/// <summary>Inhalt des Fensters „Bau-Zwilling“ (VCL, im Code gebaut): Befehle, Filter, Projekte, Meldungen und
/// Statuszeile.</summary>
/// <remarks>
/// Inhalt des Fensters „Bau-Zwilling“ (#2303), im Code gebaut. Von oben nach unten: Befehle (Jetzt bauen, Abbrechen,
/// Optionen …), Filterzeile (Nur Auffälliges, Suche), gebauter Stand, Grund eines gescheiterten Laufs, laufender
/// Schritt mit Fortschritt, Liste der Projekte, Ziehleiste, Meldungen der gewählten Zeile mit ihren Knöpfen,
/// Statuszeile und Tastenzeile. Die Meldungen geben bei wenig Platz zuerst nach (nie unter 60, die Liste nie unter 100
/// logische Pixel); darunter rollt der ganze Inhalt.
/// Der Frame zeigt den Stand, den die IDE-Schicht mit ShowState liefert; Texte und Auswahl rechnen
/// Atlas.IDE.Build.Twin.Hosting.Format und .View. Während eines Laufs kommt jede Sekunde ein neuer Stand: Die Listen
/// behalten ihre Zeilen und ändern nur Zellen, damit Auswahl und Bildlauf stehen bleiben. Nach dem Lauf ist die erste
/// Zeile mit Fehlern gewählt, wenn nicht schon eine gewählt ist.
/// Tasten der Listen: Enter öffnet die Meldung in der eigenen IDE; Strg+C kopiert die Meldungen und F5 baut, beide als
/// Kürzel des Kontextmenüs, weil die IDE sie sonst vor der Liste bekommt (#1243).</remarks>
unit Atlas.IDE.Build.Twin.Hosting.Frame;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Menus,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.StatusLine,
  Atlas.Vcl.Controls.EmptyNote,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.Vcl.Controls.ToolRow,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Steuerelemente des Fensters, von oben nach unten.</summary>
  TAtlasTwinFrameParts = record
    /// <summary>Befehlszeile ganz oben.</summary>
    Commands: TAtlasToolRow;
    /// <summary>Knopf „Jetzt bauen“.</summary>
    Build: TButton;
    /// <summary>Knopf „Abbrechen“.</summary>
    Cancel: TButton;
    /// <summary>Knopf „Optionen …“.</summary>
    Options: TButton;
    /// <summary>Filterzeile mit dem Suchfeld.</summary>
    Search: TAtlasFilterBar;
    /// <summary>Filter „Nur Auffälliges“.</summary>
    OnlyNotable: TCheckBox;
    /// <summary>Projekt, Stand und Profil des Laufs.</summary>
    Head: TAtlasStatusLabel;
    /// <summary>Warum der letzte Lauf nicht startete oder abbrach; sonst unsichtbar.</summary>
    Error: TAtlasWrapLabel;
    /// <summary>Laufender Schritt und Fortschritt; nur während eines Laufs zu sehen.</summary>
    Run: TPanel;
    /// <summary>Laufender Schritt.</summary>
    Step: TAtlasStatusLabel;
    /// <summary>Anteil der fertigen Projekte.</summary>
    Progress: TProgressBar;
    /// <summary>Projekte und Testläufe des Laufs.</summary>
    Projects: TAtlasListView;
    /// <summary>Hinweis an der Stelle der Liste, solange sie leer ist.</summary>
    Empty: TAtlasEmptyNote;
    /// <summary>Zieht die Grenze zwischen Projekten und Meldungen.</summary>
    Splitter: TSplitter;
    /// <summary>Unterer Teil: Überschrift, Meldungen der gewählten Zeile und ihre Befehle.</summary>
    Lower: TPanel;
    /// <summary>Überschrift der Meldungen.</summary>
    Title: TAtlasStatusLabel;
    /// <summary>Meldungen der gewählten Zeile.</summary>
    Messages: TAtlasListView;
    /// <summary>Warum es keine Meldungen gibt.</summary>
    Note: TAtlasEmptyNote;
    /// <summary>Befehlszeile unter den Meldungen.</summary>
    Actions: TAtlasToolRow;
    /// <summary>Knopf „In meiner IDE öffnen“.</summary>
    Open: TButton;
    /// <summary>Knopf „Meldungen kopieren“.</summary>
    Copy: TButton;
    /// <summary>Statuszeile: Zusammenfassung des Laufs.</summary>
    Status: TAtlasStatusLabel;
    /// <summary>Tastenzeile.</summary>
    Keys: TAtlasWrapLabel;
    /// <summary>Kontextmenü beider Listen mit den Tastenkürzeln.</summary>
    Menu: TPopupMenu;
    /// <summary>Menüeintrag „In meiner IDE öffnen“.</summary>
    OpenItem: TMenuItem;
    /// <summary>Menüeintrag „Meldungen kopieren“.</summary>
    CopyItem: TMenuItem;
    /// <summary>Menüeintrag „Jetzt bauen“.</summary>
    BuildItem: TMenuItem;
  end;

  /// <summary>Stelle einer Meldung in der eigenen IDE öffnen.</summary>
  TAtlasTwinOpenEvent = reference to procedure(const AMessage: TAtlasCompilerMessage);

  /// <summary>Inhalt des Fensters „Bau-Zwilling“: oben die Projekte, unten die Meldungen des gewählten.</summary>
  TAtlasTwinFrame = class(TFrame)
  private type
    /// <summary>Was die Befehle des Fensters auslösen.</summary>
    TEvents = record
      /// <summary>Startet einen Lauf.</summary>
      Build: TProc;
      /// <summary>Bricht den Lauf ab.</summary>
      Cancel: TProc;
      /// <summary>Öffnet die Atlas-Optionen.</summary>
      Options: TProc;
      /// <summary>Öffnet die Stelle einer Meldung.</summary>
      Open: TAtlasTwinOpenEvent;
    end;
    /// <summary>Was das Fenster gerade zeigt.</summary>
    TData = record
      /// <summary>Stand des Laufs.</summary>
      State: TAtlasTwinRunState;
      /// <summary>Zeit, zu der er gezeigt wird.</summary>
      Now: TDateTime;
      /// <summary>Nummern der gezeigten Zeilen in State.Rows.</summary>
      Shown: TArray<Integer>;
      /// <summary>Zeile, deren Meldungen zu sehen sind; HasRow False = keine.</summary>
      Row: TAtlasMatrixRow;
      /// <summary>Ist eine Zeile gewählt?</summary>
      HasRow: Boolean;
      /// <summary>Gezeigte Meldungen.</summary>
      Messages: TArray<TAtlasCompilerMessage>;
      /// <summary>Gewünschte Höhe der Meldungen bei 96 dpi, nach dem Ziehen der Leiste.</summary>
      Wanted: Integer;
      /// <summary>Sind die Spalten beider Listen angelegt?</summary>
      ColumnsBuilt: Boolean;
      /// <summary>Die Listen werden gerade gefüllt; die Auswahl ist dann keine des Benutzers.</summary>
      Filling: Boolean;
    end;
  private
    /// <summary>Steuerelemente.</summary>
    FParts: TAtlasTwinFrameParts;
    /// <summary>Ziele der Befehle.</summary>
    FEvents: TEvents;
    /// <summary>Gezeigter Stand.</summary>
    FData: TData;
    /// <summary>Haben beide Listen ein Fenster (bei Bedarf angelegt)?</summary>
    function ListsReady: Boolean;
    /// <summary>Füllt beide Listen und alle Texte aus dem Stand.</summary>
    procedure Fill;
    /// <summary>Zeilen der Projekte nach Filter; die gewählte Zeile bleibt gewählt.</summary>
    procedure FillProjects;
    /// <summary>Meldungen der gewählten Zeile mit Überschrift bzw. dem Grund, warum es keine gibt.</summary>
    procedure FillMessages;
    /// <summary>Texte über und unter den Listen und die Knöpfe.</summary>
    procedure UpdateDisplay;
    /// <summary>Verteilt die Höhe zwischen Projekten und Meldungen.</summary>
    procedure ShareHeight;
    /// <summary>Gewählte Zeile; False ohne Auswahl.</summary>
    function SelectedRow(out ARow: TAtlasMatrixRow): Boolean;
    /// <summary>Filter oder Suche geändert.</summary>
    procedure FilterChanged(Sender: TObject);
    /// <summary>Andere Projektzeile gewählt: zeigt ihre Meldungen.</summary>
    procedure ProjectSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Andere Meldung gewählt: gibt die Knöpfe frei.</summary>
    procedure MessageSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
    /// <summary>Enter in einer der beiden Listen öffnet die Meldung.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Knopf, Menüeintrag oder Doppelklick (Tag: cCommand…) führt seinen Befehl aus.</summary>
    procedure CommandClick(Sender: TObject);
    /// <summary>Ziehleiste losgelassen: merkt sich die gewünschte Höhe der Meldungen.</summary>
    procedure SplitterMoved(Sender: TObject);
    /// <summary>Ergebnis eines Projekts in seiner Tönung.</summary>
    procedure ProjectsDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Art einer Meldung (erste Spalte) in ihrer Tönung.</summary>
    procedure MessagesDrawKind(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    /// <summary>Übrige Spalten der Meldungen in den Farben der Liste.</summary>
    procedure MessagesDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer; State: TCustomDrawState;
      var DefaultDraw: Boolean);
  protected
    procedure CreateWnd; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Zeigt den Stand AState; ANow bestimmt Alter und laufende Dauern.</summary>
    procedure ShowState(const AState: TAtlasTwinRunState; ANow: TDateTime);
    /// <summary>Öffnet die gewählte Meldung, ohne Auswahl die erste.</summary>
    procedure OpenMessage;
    /// <summary>Meldungen der gewählten Zeile in die Zwischenablage.</summary>
    procedure CopyMessages;
    /// <summary>Steuerelemente des Fensters.</summary>
    property Parts: TAtlasTwinFrameParts read FParts;
    /// <summary>Startet einen Lauf.</summary>
    property OnBuild: TProc read FEvents.Build write FEvents.Build;
    /// <summary>Bricht den Lauf ab.</summary>
    property OnCancel: TProc read FEvents.Cancel write FEvents.Cancel;
    /// <summary>Öffnet die Optionen des Bau-Zwillings.</summary>
    property OnOptions: TProc read FEvents.Options write FEvents.Options;
    /// <summary>Öffnet die Stelle einer Meldung in der eigenen IDE.</summary>
    property OnOpen: TAtlasTwinOpenEvent read FEvents.Open write FEvents.Open;
  end;

implementation

uses
  Winapi.Windows,
  System.Math,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Clipbrd,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service,
  Atlas.Vcl.Controls.Helpers,
  Atlas.Vcl.Controls.Menus,
  Atlas.Vcl.Controls.SplitPane,
  Atlas.IDE.Build.Twin.Hosting.Format,
  Atlas.IDE.Build.Twin.Hosting.View,
  Atlas.IDE.Build.Twin.Hosting.WindowTexts;

{$R *.dfm}

type
  /// <summary>Kurzname für die Texte des Fensters.</summary>
  TId = TAtlasTwinWindowTextId;

const
  /// <summary>Registry-Profil der zweiten IDE (Tools/Build-Ide.ps1).</summary>
  cProfile = 'AtlasBuild';
  // Maße in logischen Pixeln bei 96 dpi; Knöpfe: Textbreite plus 32 am längeren Text (deutsch, englisch).
  /// <summary>Breite von „Jetzt bauen“.</summary>
  cBuildWidth = 104;
  /// <summary>Breite von „Abbrechen“.</summary>
  cCancelWidth = 89;
  /// <summary>Breite von „Optionen …“.</summary>
  cOptionsWidth = 95;
  /// <summary>Breite von „In meiner IDE öffnen“.</summary>
  cOpenWidth = 152;
  /// <summary>Breite von „Meldungen kopieren“.</summary>
  cCopyWidth = 150;
  /// <summary>Breite von „Nur Auffälliges“.</summary>
  cNotableWidth = 118;
  /// <summary>Höhe einer Zeile mit Knöpfen.</summary>
  cButtonRow = 30;
  /// <summary>Spalte Projekt.</summary>
  cProjectWidth = 220;
  /// <summary>Spalte Plattform.</summary>
  cTargetWidth = 110;
  /// <summary>Spalte Ergebnis.</summary>
  cResultWidth = 180;
  /// <summary>Spalte Dauer.</summary>
  cDurationWidth = 64;
  /// <summary>Spalte Art.</summary>
  cKindWidth = 64;
  /// <summary>Spalte Datei.</summary>
  cFileWidth = 190;
  /// <summary>Spalte Zeile.</summary>
  cLineWidth = 50;
  /// <summary>Spalte Meldung.</summary>
  cTextWidth = 260;
  /// <summary>Höhe von Schritt und Fortschritt zusammen.</summary>
  cRunHeight = 32;
  /// <summary>Höhe des Fortschritts.</summary>
  cProgressHeight = 6;
  /// <summary>Höhe der Meldungen, solange niemand die Leiste zieht.</summary>
  cMessagesWanted = 190;
  /// <summary>Auflösung, auf die sich die Maße beziehen.</summary>
  cBaseDpi = 96;
  // Reihenfolge der alTop- und alBottom-Elemente (Top ordnet; bei alBottom ist größer weiter unten).
  /// <summary>Lage der Filterzeile.</summary>
  cSearchTop = 100;
  /// <summary>Lage der Kopfzeile.</summary>
  cHeadTop = 200;
  /// <summary>Lage des Fehlers.</summary>
  cErrorTop = 300;
  /// <summary>Lage des Fortschritts.</summary>
  cRunTop = 400;
  /// <summary>Lage des unteren Teils.</summary>
  cLowerTop = 1000;
  /// <summary>Lage der Befehlszeile unter den Meldungen.</summary>
  cActionsTop = 2000;
  /// <summary>Lage der Statuszeile.</summary>
  cStatusTop = 3000;
  /// <summary>Lage der Tastenzeile.</summary>
  cKeysTop = 4000;
  // Spalten der Projekte und der Meldungen.
  /// <summary>Spalte Projekt.</summary>
  cColumnProject = 0;
  /// <summary>Spalte Ergebnis der Projekte.</summary>
  cColumnResult = 2;
  /// <summary>Spalte mit dem Text der Meldung.</summary>
  cColumnText = 3;
  /// <summary>Unterspalten eines Projekts.</summary>
  cProjectCells = 3;
  /// <summary>Unterspalten einer Meldung.</summary>
  cMessageCells = 3;
  // Befehle der Knöpfe und Menüeinträge (Tag); die Listen selbst tragen cCommandOpen für den Doppelklick.
  /// <summary>Bauen.</summary>
  cCommandBuild = 1;
  /// <summary>Abbrechen.</summary>
  cCommandCancel = 2;
  /// <summary>Optionen öffnen.</summary>
  cCommandOptions = 3;
  /// <summary>Stelle der Meldung öffnen.</summary>
  cCommandOpen = 4;
  /// <summary>Meldungen kopieren.</summary>
  cCommandCopy = 5;

{ Aufbau }

/// <summary>Knopfzeile an der Seite AAlign; ATop ordnet sie ein.</summary>
function AddButtonRow(AFrame: TAtlasTwinFrame; AAlign: TAlign; ATop: Integer): TAtlasToolRow;
begin
  Result := TAtlasToolRow.Create(AFrame);
  Result.RowHeight := cButtonRow;
  // Top und Höhe vor Align und Parent: Die VCL ordnet nach der Lage.
  Result.Height := Result.ScaleValue(cButtonRow);
  Result.Top := ATop;
  Result.Align := AAlign;
  Result.Parent := AFrame;
end;

/// <summary>Knopf des Befehls ACommand in der Zeile ARow.</summary>
function AddButton(AFrame: TAtlasTwinFrame; ARow: TAtlasToolRow; AText: TId; ACommand: Integer;
  const AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(AFrame);
  Result.Caption := TAtlasTwinWindowStrings.Text(AText);
  Result.Tag := ACommand;
  Result.OnClick := AClick;
  Result.Parent := ARow;
end;

/// <summary>Einzeilige Textzeile an der Seite AAlign in AParent, die mit „…“ kürzt.</summary>
function AddLine(AFrame: TAtlasTwinFrame; AParent: TWinControl; AAlign: TAlign; ATop: Integer): TAtlasStatusLabel;
begin
  Result := TAtlasStatusLabel.Create(AFrame);
  Result.ShowFull := True;
  Result.Top := ATop;
  Result.Align := AAlign;
  Result.Parent := AParent;
end;

/// <summary>Umbrechende Textzeile an der Seite AAlign.</summary>
function AddWrapped(AFrame: TAtlasTwinFrame; AAlign: TAlign; ATop: Integer): TAtlasWrapLabel;
begin
  Result := TAtlasWrapLabel.Create(AFrame);
  Result.AutoSize := True;
  Result.AlignWithMargins := True;
  Result.Top := ATop;
  Result.Align := AAlign;
  Result.Parent := AFrame;
end;

/// <summary>Liste mit ganzer Zeile als Auswahl und Kontextmenü; Doppelklick öffnet die Meldung.</summary>
function AddList(AFrame: TAtlasTwinFrame; AParent: TWinControl; AMenu: TPopupMenu): TAtlasListView;
begin
  Result := TAtlasListView.Create(AFrame);
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.HideSelection := False;
  Result.PopupMenu := AMenu;
  Result.Tag := cCommandOpen;
  Result.Align := alClient;
  Result.Parent := AParent;
end;

/// <summary>Befehle, Filterzeile, gebauter Stand und Fehlerzeile.</summary>
procedure BuildTop(AFrame: TAtlasTwinFrame; var AParts: TAtlasTwinFrameParts);
begin
  AParts.Commands := AddButtonRow(AFrame, alTop, 0);
  AParts.Build := AddButton(AFrame, AParts.Commands, TId.BuildNow, cCommandBuild, AFrame.CommandClick);
  AParts.Cancel := AddButton(AFrame, AParts.Commands, TId.CancelRun, cCommandCancel, AFrame.CommandClick);
  AParts.Options := AddButton(AFrame, AParts.Commands, TId.Options, cCommandOptions, AFrame.CommandClick);
  AParts.Commands.MinFirst := cBuildWidth;
  AParts.Commands.SetItems([AParts.Build, AParts.Cancel, AParts.Options], [],
    [cBuildWidth, cCancelWidth, cOptionsWidth]);
  AParts.Search := TAtlasFilterBar.Create(AFrame);
  AParts.Search.Top := cSearchTop;
  AParts.Search.Align := alTop;
  AParts.Search.Parent := AFrame;
  AParts.OnlyNotable := TCheckBox.Create(AFrame);
  AParts.OnlyNotable.Caption := TAtlasTwinWindowStrings.Text(TId.OnlyNotable);
  AParts.OnlyNotable.Width := AParts.OnlyNotable.ScaleValue(cNotableWidth);
  AParts.OnlyNotable.AlignWithMargins := True;
  AParts.OnlyNotable.Align := alLeft;
  AParts.OnlyNotable.Parent := AParts.Search;
  AParts.OnlyNotable.OnClick := AFrame.FilterChanged;
  // Das Feld der Leiste ist älter, steht aber rechts davon.
  AParts.OnlyNotable.TabOrder := 0;
  AParts.Search.Edit.TextHint := TAtlasTwinWindowStrings.Text(TId.SearchHint);
  AParts.Search.OnFilter := AFrame.FilterChanged;
  AParts.Search.FitToEdit;
  AParts.Head := AddLine(AFrame, AFrame, alTop, cHeadTop);
  TAtlasUiTheme.UseFontColor(AParts.Head, clWindowText);
  AParts.Error := AddWrapped(AFrame, alTop, cErrorTop);
  AParts.Error.Visible := False;
end;

/// <summary>Laufender Schritt mit Fortschritt.</summary>
procedure BuildRun(AFrame: TAtlasTwinFrame; var AParts: TAtlasTwinFrameParts);
begin
  AParts.Run := TPanel.Create(AFrame);
  AParts.Run.BevelOuter := bvNone;
  AParts.Run.ShowCaption := False;
  AParts.Run.ParentBackground := True;
  AParts.Run.Height := AParts.Run.ScaleValue(cRunHeight);
  AParts.Run.Top := cRunTop;
  AParts.Run.Align := alTop;
  AParts.Run.Visible := False;
  AParts.Run.Parent := AFrame;
  AParts.Step := AddLine(AFrame, AParts.Run, alTop, 0);
  TAtlasUiTheme.UseFontColor(AParts.Step, clWindowText);
  AParts.Progress := TProgressBar.Create(AFrame);
  AParts.Progress.AlignWithMargins := True;
  AParts.Progress.Height := AParts.Progress.ScaleValue(cProgressHeight);
  AParts.Progress.Align := alBottom;
  AParts.Progress.Parent := AParts.Run;
end;

/// <summary>Liste der Projekte mit Kontextmenü und Leertext.</summary>
procedure BuildProjects(AFrame: TAtlasTwinFrame; var AParts: TAtlasTwinFrameParts);
begin
  AParts.Menu := TPopupMenu.Create(AFrame);
  AParts.OpenItem := TAtlasMenus.Add(AParts.Menu, TAtlasTwinWindowStrings.Text(TId.OpenInIde), cCommandOpen,
    AFrame.CommandClick);
  AParts.OpenItem.Default := True;
  AParts.CopyItem := TAtlasMenus.Add(AParts.Menu, TAtlasTwinWindowStrings.Text(TId.CopyMessages), cCommandCopy,
    AFrame.CommandClick);
  AParts.CopyItem.ShortCut := ShortCut(Ord('C'), [ssCtrl]);
  AParts.BuildItem := TAtlasMenus.Add(AParts.Menu, TAtlasTwinWindowStrings.Text(TId.BuildNow), cCommandBuild,
    AFrame.CommandClick);
  AParts.BuildItem.ShortCut := ShortCut(VK_F5, []);
  AParts.Projects := AddList(AFrame, AFrame, AParts.Menu);
  AParts.Projects.Sortable := True;
  AParts.Projects.OnSelectItem := AFrame.ProjectSelected;
  AParts.Projects.OnKeyDown := AFrame.ListKeyDown;
  AParts.Projects.OnDblClick := AFrame.CommandClick;
  AParts.Projects.OnCustomDrawSubItem := AFrame.ProjectsDrawCell;
  AParts.Search.ListTarget := AParts.Projects;
  AParts.Empty := TAtlasEmptyNote.Create(AFrame);
  AParts.Empty.Parent := AFrame;
  AParts.Empty.List := AParts.Projects;
end;

/// <summary>Meldungen der gewählten Zeile mit Ziehleiste darüber.</summary>
procedure BuildMessages(AFrame: TAtlasTwinFrame; var AParts: TAtlasTwinFrameParts);
begin
  AParts.Lower := TPanel.Create(AFrame);
  AParts.Lower.BevelOuter := bvNone;
  AParts.Lower.ShowCaption := False;
  AParts.Lower.ParentBackground := True;
  AParts.Lower.Height := AParts.Lower.ScaleValue(cMessagesWanted);
  AParts.Lower.Top := cLowerTop;
  AParts.Lower.Align := alBottom;
  AParts.Lower.Parent := AFrame;
  AParts.Splitter := TAtlasSplitPane.Place(AFrame, AFrame, AParts.Lower, alBottom, TAtlasTwinView.cMessagesMinimum);
  AParts.Splitter.OnMoved := AFrame.SplitterMoved;
  AParts.Title := AddLine(AFrame, AParts.Lower, alTop, 0);
  TAtlasUiTheme.UseFontColor(AParts.Title, clWindowText);
  AParts.Messages := AddList(AFrame, AParts.Lower, AParts.Menu);
  AParts.Messages.OnSelectItem := AFrame.MessageSelected;
  AParts.Messages.OnKeyDown := AFrame.ListKeyDown;
  AParts.Messages.OnDblClick := AFrame.CommandClick;
  AParts.Messages.OnCustomDrawItem := AFrame.MessagesDrawKind;
  AParts.Messages.OnCustomDrawSubItem := AFrame.MessagesDrawCell;
  AParts.Note := TAtlasEmptyNote.Create(AFrame);
  AParts.Note.Parent := AParts.Lower;
  AParts.Note.List := AParts.Messages;
end;

/// <summary>Knöpfe der Meldungen, Statuszeile und Tastenzeile.</summary>
procedure BuildBottom(AFrame: TAtlasTwinFrame; var AParts: TAtlasTwinFrameParts);
begin
  AParts.Actions := AddButtonRow(AFrame, alBottom, cActionsTop);
  AParts.Open := AddButton(AFrame, AParts.Actions, TId.OpenInIde, cCommandOpen, AFrame.CommandClick);
  AParts.Copy := AddButton(AFrame, AParts.Actions, TId.CopyMessages, cCommandCopy, AFrame.CommandClick);
  AParts.Actions.MinFirst := cOpenWidth;
  AParts.Actions.SetItems([AParts.Open, AParts.Copy], [], [cOpenWidth, cCopyWidth]);
  AParts.Status := AddLine(AFrame, AFrame, alBottom, cStatusTop);
  AParts.Keys := AddWrapped(AFrame, alBottom, cKeysTop);
  AParts.Keys.Caption := TAtlasTwinWindowStrings.Text(TId.Keys);
  TAtlasUiTheme.UseFontColor(AParts.Keys, clGrayText);
end;

{ Zeilen }

/// <summary>Bringt AList auf ACount Zeilen mit ACells Unterspalten, ohne die übrigen neu anzulegen.</summary>
procedure SetRowCount(AList: TAtlasListView; ACount, ACells: Integer);
var
  mItem: TListItem;
  mCell: Integer;
begin
  if AList.Items.Count = ACount then
  begin
    Exit;
  end;
  AList.Items.BeginUpdate;
  try
    // Von hinten: Die Nummer einer Zeile ist ihre Stelle beim Anfügen, auch wenn die Liste sortiert ist.
    while AList.Items.Count > ACount do
    begin
      AList.ItemOfRow(AList.Items.Count - 1).Delete;
    end;
    while AList.Items.Count < ACount do
    begin
      mItem := AList.Items.Add;
      for mCell := 1 to ACells do
      begin
        mItem.SubItems.Add('');
      end;
    end;
  finally
    AList.Items.EndUpdate;
  end;
end;

/// <summary>Setzt die Zellen einer Zeile; unveränderte bleiben unberührt, damit nichts flackert.</summary>
procedure PutCells(AItem: TListItem; const ACells: TArray<string>);
var
  mIndex: Integer;
begin
  if AItem.Caption <> ACells[0] then
  begin
    AItem.Caption := ACells[0];
  end;
  for mIndex := 1 to High(ACells) do
  begin
    if AItem.SubItems[mIndex - 1] <> ACells[mIndex] then
    begin
      AItem.SubItems[mIndex - 1] := ACells[mIndex];
    end;
  end;
end;

/// <summary>Wählt Zeile ARow (Nummer beim Anfügen); -1 = keine. Ist sie schon gewählt, rollt die Liste nicht.
/// </summary>
procedure SelectRowIn(AList: TAtlasListView; ARow: Integer);
begin
  if ARow < 0 then
  begin
    AList.Selected := nil;
  end
  else if AList.SelectedRow <> ARow then
  begin
    AList.SelectDataRow(ARow);
  end;
end;

/// <summary>Farben einer Zelle: gewählt wie die Auswahl, sonst in der Tönung ATone.</summary>
procedure PaintCell(ACanvas: TCanvas; AList: TControl; ASelected: Boolean; ATone: TAtlasTwinTone);
begin
  TAtlasUiTheme.RowColors(ACanvas, AList, ASelected, ATone = TAtlasTwinTone.Muted);
  if ASelected or (ATone in [TAtlasTwinTone.Plain, TAtlasTwinTone.Muted]) then
  begin
    Exit;
  end;
  case ATone of
    TAtlasTwinTone.Good: ACanvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Ok);
    TAtlasTwinTone.Warn: ACanvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
    TAtlasTwinTone.Active: ACanvas.Font.Color := TColor(TAtlasUiTheme.WindowColors(AList).Accent);
  else
    // Fehler: rot und fett.
    ACanvas.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
    ACanvas.Font.Style := [fsBold];
  end;
end;

/// <summary>Höhe von AControl samt Rand; 0, wenn es nicht zu sehen ist.</summary>
function OuterHeight(AControl: TControl): Integer;
begin
  Result := 0;
  if AControl.Visible then
  begin
    Result := AControl.Height;
    if AControl.AlignWithMargins then
    begin
      Inc(Result, AControl.Margins.Top + AControl.Margins.Bottom);
    end;
  end;
end;

/// <summary>Zeigt oder verbirgt AControl; beim Zeigen steht es unter AAbove, wo die VCL es sonst an seiner alten Lage
/// einordnet.</summary>
procedure ShowBelow(AControl, AAbove: TControl; AVisible: Boolean);
begin
  if AVisible and not AControl.Visible then
  begin
    AControl.Top := AAbove.Top + AAbove.Height + 1;
  end;
  AControl.Visible := AVisible;
end;

{ TAtlasTwinFrame }

constructor TAtlasTwinFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  // Der Name aus der DFM stört, wenn mehrere Frames denselben Besitzer haben.
  Name := '';
  FData.Wanted := cMessagesWanted;
  // Reihenfolge der Anlage = Tabulatorreihenfolge.
  BuildTop(Self, FParts);
  BuildRun(Self, FParts);
  BuildProjects(Self, FParts);
  BuildMessages(Self, FParts);
  BuildBottom(Self, FParts);
  TAtlasUiTheme.Subscribe(Self,
    procedure
    begin
      UpdateDisplay;
    end);
  ShowState(FData.State, 0);
end;

destructor TAtlasTwinFrame.Destroy;
begin
  TAtlasUiTheme.Unsubscribe(Self);
  inherited;
end;

function TAtlasTwinFrame.ListsReady: Boolean;
begin
  if HandleAllocated then
  begin
    FParts.Projects.HandleNeeded;
    FParts.Messages.HandleNeeded;
  end;
  Result := FParts.Projects.HandleAllocated and FParts.Messages.HandleAllocated;
end;

/// <summary>Spalten beider Listen; sie brauchen ein Fenster.</summary>
procedure BuildColumns(const AParts: TAtlasTwinFrameParts);
begin
  AParts.Projects.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColProject), cProjectWidth);
  AParts.Projects.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColTarget), cTargetWidth);
  AParts.Projects.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColResult), cResultWidth);
  AParts.Projects.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColDuration), cDurationWidth, taRightJustify);
  AParts.Projects.FillColumn(cColumnProject, cProjectWidth div 2);
  AParts.Messages.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColKind), cKindWidth);
  AParts.Messages.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColFile), cFileWidth);
  AParts.Messages.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColLine), cLineWidth, taRightJustify);
  AParts.Messages.AddColumn(TAtlasTwinWindowStrings.Text(TId.ColText), cTextWidth);
  AParts.Messages.FillColumn(cColumnText, cTextWidth div 2);
end;

procedure TAtlasTwinFrame.CreateWnd;
begin
  inherited CreateWnd;
  Fill;
end;

procedure TAtlasTwinFrame.Resize;
begin
  inherited Resize;
  if FParts.Keys <> nil then
  begin
    ShareHeight;
  end;
end;

procedure TAtlasTwinFrame.ShareHeight;
var
  mFixed, mSpace, mLeast: Integer;
begin
  mFixed := OuterHeight(FParts.Commands) + OuterHeight(FParts.Search) + OuterHeight(FParts.Head) +
    OuterHeight(FParts.Error) + OuterHeight(FParts.Run) + OuterHeight(FParts.Splitter) +
    OuterHeight(FParts.Actions) + OuterHeight(FParts.Status) + OuterHeight(FParts.Keys);
  // Unter dieser Höhe rollt der Inhalt, statt dass die Liste verschwindet.
  mLeast := mFixed + ScaleValue(TAtlasTwinView.cListMinimum + TAtlasTwinView.cMessagesMinimum);
  if VertScrollBar.Range <> mLeast then
  begin
    VertScrollBar.Range := mLeast;
  end;
  mSpace := Max(Height, mLeast) - mFixed;
  FParts.Lower.Height := ScaleValue(TAtlasTwinView.MessagesHeight(
    MulDiv(mSpace, cBaseDpi, Max(CurrentPPI, 1)), FData.Wanted));
end;

procedure TAtlasTwinFrame.SplitterMoved(Sender: TObject);
begin
  FData.Wanted := MulDiv(FParts.Lower.Height, cBaseDpi, Max(CurrentPPI, 1));
  ShareHeight;
end;

procedure TAtlasTwinFrame.ShowState(const AState: TAtlasTwinRunState; ANow: TDateTime);
begin
  FData.State := AState;
  FData.Now := ANow;
  Fill;
end;

procedure TAtlasTwinFrame.Fill;
begin
  if ListsReady then
  begin
    if not FData.ColumnsBuilt then
    begin
      FData.ColumnsBuilt := True;
      BuildColumns(FParts);
    end;
    FillProjects;
    FillMessages;
  end;
  UpdateDisplay;
end;

procedure TAtlasTwinFrame.FillProjects;
var
  mRow: TAtlasMatrixRow;
  mIndex, mSelect, mWanted: Integer;
  mItem: TListItem;
begin
  mWanted := -1;
  if FData.HasRow then
  begin
    mWanted := TAtlasTwinView.IndexOf(FData.State.Rows, FData.Row);
  end;
  if (mWanted < 0) and (FData.State.Phase = TAtlasTwinPhase.Idle) then
  begin
    mWanted := TAtlasTwinView.FirstBad(FData.State.Rows);
  end;
  FData.Shown := TAtlasTwinView.Shown(FData.State.Rows, FParts.OnlyNotable.Checked, FParts.Search.FilterText);
  mSelect := -1;
  FData.Filling := True;
  FParts.Projects.Items.BeginUpdate;
  try
    SetRowCount(FParts.Projects, Length(FData.Shown), cProjectCells);
    for mIndex := 0 to High(FData.Shown) do
    begin
      mRow := FData.State.Rows[FData.Shown[mIndex]];
      mItem := FParts.Projects.ItemOfRow(mIndex);
      PutCells(mItem, [TAtlasTwinFormat.ProjectCell(mRow), TAtlasTwinFormat.TargetCell(mRow),
        TAtlasTwinFormat.ResultCell(mRow), TAtlasTwinFormat.DurationCell(mRow, FData.State, FData.Now)]);
      if FData.Shown[mIndex] = mWanted then
      begin
        mSelect := mIndex;
      end;
    end;
    FParts.Projects.Resort;
    SelectRowIn(FParts.Projects, mSelect);
  finally
    FParts.Projects.Items.EndUpdate;
    FData.Filling := False;
  end;
  FParts.Empty.Caption := TAtlasTwinWindowStrings.Text(TId.NoMatch);
  if Length(FData.State.Rows) = 0 then
  begin
    FParts.Empty.Caption := TAtlasTwinWindowStrings.Text(TId.Empty);
  end;
  FParts.Empty.ShowIf(Length(FData.Shown) = 0);
end;

procedure TAtlasTwinFrame.FillMessages;
var
  mRow: TAtlasMatrixRow;
  mIndex, mSelect: Integer;
  mHasRow: Boolean;
begin
  mHasRow := SelectedRow(mRow);
  mSelect := 0;
  if mHasRow and FData.HasRow and (TAtlasTwinView.IndexOf([mRow], FData.Row) = 0) then
  begin
    // Dieselbe Zeile mit neuem Stand: Die gewählte Meldung bleibt.
    mSelect := Max(0, FParts.Messages.SelectedRow);
  end;
  FData.Row := mRow;
  FData.HasRow := mHasRow;
  FData.Messages := nil;
  FParts.Title.Caption := TAtlasTwinWindowStrings.Text(TId.MessagesTitle);
  FParts.Note.Caption := TAtlasTwinWindowStrings.Text(TId.NoMessages);
  if mHasRow then
  begin
    FData.Messages := TAtlasTwinView.Messages(mRow);
    FParts.Title.Caption := TAtlasTwinFormat.MessagesCaption(mRow);
    FParts.Note.Caption := TAtlasTwinFormat.MessagesNote(mRow);
  end;
  FData.Filling := True;
  FParts.Messages.Items.BeginUpdate;
  try
    SetRowCount(FParts.Messages, Length(FData.Messages), cMessageCells);
    for mIndex := 0 to High(FData.Messages) do
    begin
      PutCells(FParts.Messages.ItemOfRow(mIndex), [TAtlasTwinFormat.KindCell(mRow, FData.Messages[mIndex]),
        TAtlasTwinFormat.FileCell(FData.Messages[mIndex]), TAtlasTwinFormat.LineCell(FData.Messages[mIndex]),
        TAtlasTwinFormat.TextCell(FData.Messages[mIndex])]);
    end;
    SelectRowIn(FParts.Messages, Min(mSelect, High(FData.Messages)));
  finally
    FParts.Messages.Items.EndUpdate;
    FData.Filling := False;
  end;
  FParts.Note.ShowIf(Length(FData.Messages) = 0);
end;

procedure TAtlasTwinFrame.UpdateDisplay;
var
  mRunning: Boolean;
  mIndex: Integer;
begin
  mRunning := FData.State.Phase <> TAtlasTwinPhase.Idle;
  FParts.Head.Caption := TAtlasTwinFormat.Head(FData.State, cProfile);
  FParts.Error.Caption := FData.State.Error;
  // Mit seFont zeichnet der VCL-Stil die Schrift in seiner Textfarbe.
  FParts.Error.StyleElements := FParts.Error.StyleElements - [seFont];
  FParts.Error.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Error);
  ShowBelow(FParts.Error, FParts.Head, FData.State.Error <> '');
  FParts.Step.Caption := TAtlasTwinFormat.Step(FData.State);
  FParts.Progress.Position := TAtlasTwinView.Percent(FData.State);
  if FParts.Error.Visible then
  begin
    ShowBelow(FParts.Run, FParts.Error, mRunning);
  end
  else
  begin
    ShowBelow(FParts.Run, FParts.Head, mRunning);
  end;
  FParts.Status.Caption := TAtlasTwinFormat.Status(FData.State, FData.Now);
  FParts.Build.Enabled := not mRunning;
  FParts.BuildItem.Enabled := not mRunning;
  FParts.Cancel.Enabled := mRunning;
  mIndex := FParts.Messages.SelectedRow;
  FParts.Open.Enabled := (mIndex >= 0) and (mIndex <= High(FData.Messages)) and
    (FData.Messages[mIndex].FileName <> '');
  FParts.OpenItem.Enabled := FParts.Open.Enabled;
  FParts.Copy.Enabled := Length(FData.Messages) > 0;
  FParts.CopyItem.Enabled := FParts.Copy.Enabled;
  ShareHeight;
end;

function TAtlasTwinFrame.SelectedRow(out ARow: TAtlasMatrixRow): Boolean;
var
  mIndex: Integer;
begin
  ARow := Default(TAtlasMatrixRow);
  mIndex := FParts.Projects.SelectedRow;
  Result := (mIndex >= 0) and (mIndex <= High(FData.Shown)) and
    (FData.Shown[mIndex] <= High(FData.State.Rows));
  if Result then
  begin
    ARow := FData.State.Rows[FData.Shown[mIndex]];
  end;
end;

procedure TAtlasTwinFrame.OpenMessage;
var
  mIndex: Integer;
begin
  mIndex := FParts.Messages.SelectedRow;
  if FParts.Open.Enabled and (mIndex >= 0) and Assigned(FEvents.Open) then
  begin
    FEvents.Open(FData.Messages[mIndex]);
  end;
end;

procedure TAtlasTwinFrame.CopyMessages;
begin
  if FParts.Copy.Enabled then
  begin
    Clipboard.AsText := TAtlasTwinFormat.CopyText(FData.Row);
  end;
end;

{ Ereignisse }

procedure TAtlasTwinFrame.FilterChanged(Sender: TObject);
begin
  Fill;
end;

procedure TAtlasTwinFrame.ProjectSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FData.Filling then
  begin
    FillMessages;
    UpdateDisplay;
  end;
end;

procedure TAtlasTwinFrame.MessageSelected(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and not FData.Filling then
  begin
    UpdateDisplay;
  end;
end;

procedure TAtlasTwinFrame.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  TAtlasControls.ReturnKey(Key, OpenMessage);
end;

procedure TAtlasTwinFrame.CommandClick(Sender: TObject);
var
  mCommand: TProc;
begin
  mCommand := nil;
  case (Sender as TComponent).Tag of
    cCommandBuild: mCommand := FEvents.Build;
    cCommandCancel: mCommand := FEvents.Cancel;
    cCommandOptions: mCommand := FEvents.Options;
    cCommandOpen: mCommand := OpenMessage;
    cCommandCopy: mCommand := CopyMessages;
  else
    // Ohne Befehl: nichts zu tun.
  end;
  if Assigned(mCommand) then
  begin
    mCommand();
  end;
end;

procedure TAtlasTwinFrame.ProjectsDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
var
  mIndex: Integer;
  mTone: TAtlasTwinTone;
begin
  DefaultDraw := True;
  mTone := TAtlasTwinTone.Plain;
  mIndex := FParts.Projects.RowOf(Item);
  if (SubItem = cColumnResult) and (mIndex >= 0) and (mIndex <= High(FData.Shown)) then
  begin
    mTone := TAtlasTwinView.Tone(FData.State.Rows[FData.Shown[mIndex]]);
  end;
  PaintCell(Sender.Canvas, FParts.Projects, (Item <> nil) and Item.Selected, mTone);
end;

procedure TAtlasTwinFrame.MessagesDrawKind(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  mIndex: Integer;
  mTone: TAtlasTwinTone;
begin
  DefaultDraw := True;
  mTone := TAtlasTwinTone.Plain;
  mIndex := FParts.Messages.RowOf(Item);
  if (mIndex >= 0) and (mIndex <= High(FData.Messages)) then
  begin
    mTone := TAtlasTwinView.MessageTone(FData.Messages[mIndex]);
  end;
  PaintCell(Sender.Canvas, FParts.Messages, (Item <> nil) and Item.Selected, mTone);
end;

procedure TAtlasTwinFrame.MessagesDrawCell(Sender: TCustomListView; Item: TListItem; SubItem: Integer;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  DefaultDraw := True;
  PaintCell(Sender.Canvas, FParts.Messages, (Item <> nil) and Item.Selected, TAtlasTwinTone.Plain);
end;

end.
