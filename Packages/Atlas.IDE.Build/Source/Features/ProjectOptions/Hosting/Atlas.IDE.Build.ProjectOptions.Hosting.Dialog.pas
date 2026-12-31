/// <summary>Modaler Dialog „Projektoptionen“ (VCL, im Code gebaut): Tabelle der Optionen je Konfiguration und
/// Plattform, Vergleich und Bearbeiten.</summary>
/// <remarks>
/// Modaler Dialog „Projektoptionen“ (#525), reine VCL, im Code gebaut:
/// - Oben das Projekt, optional ein zweites zum Vergleichen (Projekte der Gruppe), „nur Abweichungen“, die Spalte
///   „Basis“ und ein Suchfeld.
/// - Eine Tabelle: eine Zeile je Option (Gruppe, Name), eine Spalte je Konfiguration und Plattform; abweichende Zellen
///   stehen fett in der Warnfarbe. Über einer Zelle erscheinen Wert und Herkunft (Hover und Hinweiszeile).
/// - Bearbeiten (#3875) mit Sitzung: Doppelklick oder F2 öffnet den Eingabedialog der Zelle, das Kontextmenü bietet
///   die Aktionen des Kerns (IAtlasProjectOptionsEditing). Geschrieben wird über den Schreibvertrag in die IDE;
///   ungespeicherte Zellen stehen kursiv, „Speichern“ speichert die Projekte, „Verwerfen“ stellt die Originalwerte
///   wieder her. Ohne Sitzung oder ohne Schreibvertrag bleibt das Fenster nur lesend.
/// Die Tabelle holt der Server (atlas.server.projectOptions); beim Wechsel des Projekts oder der Basisspalte ruft der
/// Dialog OnLoad, die Antwort kommt über ShowView. Die Tabelle selbst (Zellen, Hover, Menü, Bearbeiten) steht in
/// TAtlasProjectOptionsGrid.</remarks>
unit Atlas.IDE.Build.ProjectOptions.Hosting.Dialog;


interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.ProjectOptions.Contract,
  Atlas.IDE.Build.ProjectOptions.Hosting.Grid,
  Atlas.Vcl.Forms.Dialog;

type
  /// <summary>Tabelle für diese Projekte neu holen; die Antwort kommt über ShowView.</summary>
  TAtlasProjectOptionsLoad = reference to procedure(const AProjects: TArray<string>; AWithBase: Boolean);

  TAtlasProjectOptionsDialog = class(TAtlasDialog)
  private
    FProjects: TArray<string>;
    /// <summary>Bearbeitungssitzung des Service; nil = nur lesen.</summary>
    FSession: IAtlasProjectOptionsSession;
    FGrid: TAtlasProjectOptionsGrid;
    FOnLoad: TAtlasProjectOptionsLoad;
    FProjectBox: TComboBox;
    FCompareBox: TComboBox;
    FOnlyDifferences: TCheckBox;
    FWithBase: TCheckBox;
    FSearch: TEdit;
    FNote: TAtlasNoteLabel;
    FSaveButton: TButton;
    FDiscardButton: TButton;
    /// <summary>Baut die obere Zeile: Projekt und Vergleichsprojekt.</summary>
    procedure BuildTop(ARow: TWinControl);
    /// <summary>Baut die Filterzeile: „nur Abweichungen“, Spalte „Basis“ und Suche.</summary>
    procedure BuildFilter(ARow: TWinControl);
    /// <summary>Baut die Schaltflächen Speichern, Verwerfen und Schließen.</summary>
    procedure BuildButtons;
    /// <summary>Füllt die Auswahllisten mit den Projekten.</summary>
    procedure FillBoxes;
    /// <summary>Lädt die Tabelle neu für die gewählten Projekte und zeigt bis dahin „wird gelesen“.</summary>
    procedure Reload;
    /// <summary>Projekt, Vergleich oder Spalte „Basis“ geändert: lädt neu.</summary>
    procedure SelectionChanged(Sender: TObject);
    /// <summary>Filter geändert: wendet „nur Abweichungen“ und den Suchtext an.</summary>
    procedure FilterChanged(Sender: TObject);
    /// <summary>Schaltet Speichern und Verwerfen frei, solange es offene Änderungen gibt.</summary>
    procedure UpdateButtons;
    /// <summary>Speichert die offenen Änderungen.</summary>
    procedure SaveClick(Sender: TObject);
    /// <summary>Verwirft die offenen Änderungen.</summary>
    procedure DiscardClick(Sender: TObject);
  public
    /// <summary>AEditing bearbeitet die Zellen über ASession; ASession nil: nur lesen.</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
      const AView: TAtlasProjectOptionsView; const AEditing: IAtlasProjectOptionsEditing;
      const ASession: IAtlasProjectOptionsSession); overload;
    /// <summary>Nur lesen (ohne Sitzung).</summary>
    constructor CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
      const AView: TAtlasProjectOptionsView); overload;
    destructor Destroy; override;
    /// <summary>Antwort des Servers zur letzten Auswahl zeigen.</summary>
    procedure ShowView(const AView: TAtlasProjectOptionsView);
    /// <summary>Fehler beim Holen; die alte Tabelle bleibt stehen.</summary>
    procedure ShowError(const AText: string);
    /// <summary>Projekt AProjectIndex (Reihenfolge der Projekte des Dialogs) zum Vergleichen wählen wie im Feld
    /// „Vergleichen mit“; holt die Tabelle neu.</summary>
    procedure SelectCompare(AProjectIndex: Integer);
    /// <summary>Filter setzen wie durch Eingabe im Dialog: nur Abweichungen und Suchtext.</summary>
    procedure SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
    /// <summary>Gewählte Projekte: das erste, dazu das zum Vergleichen, wenn es ein anderes ist.</summary>
    function SelectedProjects: TArray<string>;
    /// <summary>Speichern bzw. Verwerfen wie mit den Knöpfen.</summary>
    procedure SavePending;
    /// <summary>Verwirft die offenen Änderungen der Sitzung; scheitert es, zeigt der Dialog den Fehler.</summary>
    procedure DiscardPending;
    /// <summary>Sitzung zurücknehmen (Modul meldet sich ab); danach nur lesen.</summary>
    procedure DetachSession;
    /// <summary>Schaltfläche „Speichern“.</summary>
    property SaveButton: TButton read FSaveButton;
    /// <summary>Schaltfläche „Verwerfen“.</summary>
    property DiscardButton: TButton read FDiscardButton;
    /// <summary>Die Tabelle: Ansicht, gezeigte Zeilen, Zellhinweis, Aktionen und Bearbeiten.</summary>
    property Grid: TAtlasProjectOptionsGrid read FGrid;
    /// <summary>Lädt die Tabelle für die Projekte, auf Wunsch mit Spalte „Basis“.</summary>
    property OnLoad: TAtlasProjectOptionsLoad read FOnLoad write FOnLoad;
  end;

implementation

uses
  System.UITypes,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Controls.ListView,
  Atlas.IDE.Build.ProjectOptions.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cDialogWidth = 960;
  cTopHeight = 26;
  cListHeight = 420;
  cNoteHeight = 20;
  cGap = 8;
  cBoxWidth = 260;
  cSearchWidth = 200;
  /// <summary>Rand rechts neben dem Text eines Kontrollkästchens (Kästchen und Abstand), logische Pixel.</summary>
  cCheckBoxPadding = 32;

function NewLabel(AOwner: TComponent; AParent: TWinControl; const ACaption: string; ALeft, ATop: Integer): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AParent;
  Result.ShowAccelChar := False;
  Result.Caption := ACaption;
  Result.Left := ALeft;
  Result.Top := ATop;
end;

function NewBox(AOwner: TComponent; AParent: TWinControl; ALeft, AWidth: Integer;
  AOnChange: TNotifyEvent): TComboBox;
begin
  Result := TComboBox.Create(AOwner);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Left := ALeft;
  Result.Top := 0;
  Result.Width := AWidth;
  Result.OnChange := AOnChange;
end;

{ TAtlasProjectOptionsDialog }

constructor TAtlasProjectOptionsDialog.CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView; const AEditing: IAtlasProjectOptionsEditing;
  const ASession: IAtlasProjectOptionsSession);
var
  mList: TPanel;
  mListView: TAtlasListView;
begin
  FProjects := Copy(AProjects);
  FSession := ASession;
  FGrid := TAtlasProjectOptionsGrid.Create(AView, AEditing, ASession, UpdateButtons);
  inherited CreateDialog(AOwner, TAtlasProjectOptionsStrings.Fmt(TAtlasProjectOptionsTextId.Title,
    [TAtlasProjectOptionsView.ProjectName(FProjects[0])]), cDialogWidth);
  BuildTop(AddRow(cTopHeight));
  BuildFilter(AddRow(cTopHeight));
  mList := AddRow(cListHeight);
  mListView := TAtlasListView.Create(Self);
  mListView.Sortable := True;
  mListView.ViewStyle := vsReport;
  mListView.ReadOnly := True;
  mListView.RowSelect := True;
  mListView.HideSelection := False;
  mListView.Align := alClient;
  mListView.Parent := mList;
  FNote := AddNote(cNoteHeight);
  FNote.ShowAccelChar := False;
  FGrid.Attach(Self, mListView, FNote);
  BuildButtons;
  UpdateButtons;
  FitHeight;
  // Größer ziehen: Die Tabelle nimmt die Höhe auf.
  AllowResize(mList);
  FillBoxes;
  FGrid.FillColumns;
  FGrid.FillRows;
  ActiveControl := mListView;
end;

constructor TAtlasProjectOptionsDialog.CreateDialog(AOwner: TComponent; const AProjects: TArray<string>;
  const AView: TAtlasProjectOptionsView);
begin
  CreateDialog(AOwner, AProjects, AView, nil, nil);
end;

destructor TAtlasProjectOptionsDialog.Destroy;
begin
  // Die Tabelle hängt ihre Ereignisse von der Liste ab, bevor die Steuerelemente gehen.
  FGrid.Free;
  inherited Destroy;
end;

procedure TAtlasProjectOptionsDialog.BuildButtons;
var
  mButtons: TAtlasButtonRow;
begin
  mButtons := AddButtonRow;
  FSaveButton := mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Save));
  FSaveButton.OnClick := SaveClick;
  FDiscardButton := mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Discard));
  FDiscardButton.OnClick := DiscardClick;
  // Schließen fragt nicht: Ungespeicherte Änderungen bleiben in der IDE (Projekt geändert).
  mButtons.AddButton(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Close), TAtlasButtonKind.Cancel);
end;

procedure TAtlasProjectOptionsDialog.BuildTop(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  mLabel := NewLabel(Self, ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.ProjectLabel), 0,
    ScaleValue(cRowLabelTop));
  FProjectBox := NewBox(Self, ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), ScaleValue(cBoxWidth),
    SelectionChanged);
  mLabel := NewLabel(Self, ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.CompareWith),
    FProjectBox.Left + FProjectBox.Width + ScaleValue(cGap * 2), ScaleValue(cRowLabelTop));
  FCompareBox := NewBox(Self, ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), ScaleValue(cBoxWidth),
    SelectionChanged);
end;

procedure TAtlasProjectOptionsDialog.BuildFilter(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  FOnlyDifferences := TCheckBox.Create(Self);
  FOnlyDifferences.Parent := ARow;
  FOnlyDifferences.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.OnlyDifferences);
  FOnlyDifferences.Left := 0;
  FOnlyDifferences.Width := TextWidth(Font, FOnlyDifferences.Caption) + ScaleValue(cCheckBoxPadding);
  FOnlyDifferences.OnClick := FilterChanged;
  FWithBase := TCheckBox.Create(Self);
  FWithBase.Parent := ARow;
  FWithBase.Caption := TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.WithBase);
  FWithBase.Left := FOnlyDifferences.Left + FOnlyDifferences.Width + ScaleValue(cGap);
  FWithBase.Width := TextWidth(Font, FWithBase.Caption) + ScaleValue(cCheckBoxPadding);
  FWithBase.OnClick := SelectionChanged;
  mLabel := NewLabel(Self, ARow, TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.SearchLabel),
    FWithBase.Left + FWithBase.Width + ScaleValue(cGap * 2), ScaleValue(cRowLabelTop));
  FSearch := TEdit.Create(Self);
  FSearch.Parent := ARow;
  FSearch.Left := mLabel.Left + mLabel.Width + ScaleValue(cGap);
  FSearch.Width := ScaleValue(cSearchWidth);
  FSearch.OnChange := FilterChanged;
end;

procedure TAtlasProjectOptionsDialog.FillBoxes;
var
  mNames: TArray<string>;
  mProject: string;
begin
  mNames := nil;
  for mProject in FProjects do
  begin
    mNames := mNames + [TAtlasProjectOptionsView.ProjectName(mProject)];
  end;
  FProjectBox.Items.AddStrings(mNames);
  FProjectBox.ItemIndex := 0;
  FCompareBox.Items.Add(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.CompareNone));
  FCompareBox.Items.AddStrings(mNames);
  FCompareBox.ItemIndex := 0;
  // Ein einziges Projekt hat nichts zum Vergleichen.
  FCompareBox.Enabled := Length(FProjects) > 1;
  FProjectBox.Enabled := Length(FProjects) > 1;
end;

function TAtlasProjectOptionsDialog.SelectedProjects: TArray<string>;
begin
  Result := nil;
  if FProjectBox.ItemIndex >= 0 then
  begin
    Result := [FProjects[FProjectBox.ItemIndex]];
  end;
  // Eintrag 0 des zweiten Felds ist „keines“; der Rest folgt den Projekten.
  if (FCompareBox.ItemIndex > 0) and (FCompareBox.ItemIndex - 1 <> FProjectBox.ItemIndex) then
  begin
    Result := Result + [FProjects[FCompareBox.ItemIndex - 1]];
  end;
end;

procedure TAtlasProjectOptionsDialog.ShowView(const AView: TAtlasProjectOptionsView);
begin
  FGrid.ShowServerView(AView);
end;

procedure TAtlasProjectOptionsDialog.UpdateButtons;
var
  mPending: Boolean;
begin
  // Die Tabelle meldet sich schon vor den Knöpfen (Konstruktor).
  if FSaveButton = nil then
  begin
    Exit;
  end;
  mPending := (FSession <> nil) and FSession.HasPending;
  FSaveButton.Enabled := mPending;
  FDiscardButton.Enabled := mPending;
end;

procedure TAtlasProjectOptionsDialog.DetachSession;
begin
  FSession := nil;
  FGrid.DetachSession;
end;

procedure TAtlasProjectOptionsDialog.SavePending;
var
  mSaved: Boolean;
begin
  if (FSession = nil) or not FSession.HasPending then
  begin
    Exit;
  end;
  mSaved := FSession.Save;
  FGrid.Refresh;
  // Gespeichert liegt der neue Stand auf der Platte: Die Tabelle vom Server neu holen.
  Reload;
  if not mSaved then
  begin
    FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.SaveFailed), TAtlasSignalKind.Error);
  end;
end;

procedure TAtlasProjectOptionsDialog.DiscardPending;
begin
  if (FSession = nil) or not FSession.HasPending then
  begin
    Exit;
  end;
  if not FSession.Discard then
  begin
    FGrid.Refresh;
    FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.DiscardFailed),
      TAtlasSignalKind.Error);
    Exit;
  end;
  FGrid.Refresh;
end;

procedure TAtlasProjectOptionsDialog.SaveClick(Sender: TObject);
begin
  SavePending;
end;

procedure TAtlasProjectOptionsDialog.DiscardClick(Sender: TObject);
begin
  DiscardPending;
end;

procedure TAtlasProjectOptionsDialog.SelectCompare(AProjectIndex: Integer);
begin
  // Eintrag 0 des Felds ist „keines“; die Projekte folgen.
  FCompareBox.ItemIndex := AProjectIndex + 1;
  Reload;
end;

procedure TAtlasProjectOptionsDialog.SetFilter(AOnlyDifferences: Boolean; const AQuery: string);
begin
  FOnlyDifferences.Checked := AOnlyDifferences;
  FSearch.Text := AQuery;
  FGrid.SetFilter(AOnlyDifferences, AQuery);
end;

procedure TAtlasProjectOptionsDialog.ShowError(const AText: string);
begin
  FNote.ShowNote(AText, TAtlasSignalKind.Error);
end;

procedure TAtlasProjectOptionsDialog.Reload;
begin
  FNote.ShowNote(TAtlasProjectOptionsStrings.Text(TAtlasProjectOptionsTextId.Reading), TAtlasSignalKind.Info);
  if Assigned(FOnLoad) then
  begin
    FOnLoad(SelectedProjects, FWithBase.Checked);
  end;
end;

procedure TAtlasProjectOptionsDialog.SelectionChanged(Sender: TObject);
begin
  Reload;
end;

procedure TAtlasProjectOptionsDialog.FilterChanged(Sender: TObject);
begin
  FGrid.SetFilter(FOnlyDifferences.Checked, FSearch.Text);
end;

end.
