/// <summary>Kopf des Dialogs „Compilermeldungen“: Projekt, Gruppierung, Suche und die Filter, die die Ableitung beim
/// Neufüllen liest.</summary>
/// <remarks>
/// Kopf des Dialogs „Compilermeldungen“ (#518, #560): Projekt, Gruppierung, Suche und die Filter nach Fehlern,
/// Warnungen und Hinweisen, „Nur Änderungen“ und „Folgefehler abschwächen“. Der Dialog (Ableitung) füllt die
/// Listen in Refill; hier steht nur, was die Filter lesen und setzen.</remarks>
unit Atlas.IDE.Build.Messages.Hosting.FilterDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.IDE.Build.Framework.BuildReport.Contract,
  Atlas.IDE.Build.Messages.Contract,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasMessagesFilterDialog = class(TAtlasDialog)
  private
    FServices: TAtlasBuildMessagesServices;
    FProjects: TArray<string>;
    /// <summary>Der Dialog ist aufgebaut; vorher löst das Setzen eines Kontrollkästchens keine Neuberechnung aus.
    /// </summary>
    FReady: Boolean;
    FProjectBox: TComboBox;
    FGroupBox: TComboBox;
    FSearch: TEdit;
    FErrors: TCheckBox;
    FWarnings: TCheckBox;
    FHints: TCheckBox;
    FOnlyChanges: TCheckBox;
    FDim: TCheckBox;
    /// <summary>Neue Auswahlliste in AParent an der Stelle ALeft mit der Breite AWidth; eine Änderung füllt
    /// neu.</summary>
    function NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
    /// <summary>Neues Kästchen mit ACaption in AParent an der Stelle ALeft; ein Klick füllt neu.</summary>
    function NewCheck(AParent: TWinControl; const ACaption: string; ALeft: Integer): TCheckBox;
    /// <summary>Ist „Folgefehler abschwächen“ eingeschaltet?</summary>
    function GetFollowUps: Boolean;
    /// <summary>Ein Filter hat sich geändert: füllt neu, sobald der Dialog bereit ist.</summary>
    procedure FilterChanged(Sender: TObject);
  protected
    /// <summary>Baut den Dialog mit Titel ATitle und Breite AWidth für die Projekte AProjects.</summary>
    constructor CreateFiltered(AOwner: TComponent; const ATitle: string; AWidth: Integer;
      const AProjects: TArray<string>; const AServices: TAtlasBuildMessagesServices);
    /// <summary>Liste und Verlauf neu füllen; die Ableitung rechnet mit CurrentFilter, CurrentGrouping und
    /// CurrentProject.</summary>
    procedure Refill; virtual; abstract;
    /// <summary>Neue Beschriftung ACaption in AParent an der Stelle ALeft.</summary>
    function NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
    /// <summary>Baut die obere Zeile: Projekt, Gruppierung und Suche.</summary>
    procedure BuildTop(ARow: TWinControl);
    /// <summary>Baut die Filterzeile: Fehler, Warnungen, Hinweise, „Nur Änderungen“ und „Folgefehler
    /// abschwächen“.</summary>
    procedure BuildFilter(ARow: TWinControl);
    /// <summary>Füllt die Auswahllisten und wählt das Projekt AProject vor.</summary>
    procedure FillBoxes(const AProject: string);
    /// <summary>Ab jetzt rechnet jede Änderung eines Filters neu; rechnet einmal.</summary>
    procedure StartFiltering;
    /// <summary>Gruppierung wählen, ohne neu zu rechnen.</summary>
    procedure ShowGrouping(AGrouping: TAtlasMessageGrouping);
    /// <summary>Datei des gewählten Projekts; '' ohne Auswahl.</summary>
    function CurrentProject: string;
    /// <summary>Filter aus den Kästchen und der Suche.</summary>
    function CurrentFilter: TAtlasReportFilter;
    /// <summary>Gewählte Gruppierung (nach Unit, Nummer oder Schweregrad).</summary>
    function CurrentGrouping: TAtlasMessageGrouping;
    /// <summary>Die Dienste der IDE.</summary>
    property Services: TAtlasBuildMessagesServices read FServices;
  public
    /// <summary>Filter setzen wie durch Eingabe im Dialog.</summary>
    procedure SetFilter(const AQuery: string; AErrors, AWarnings, AHints, AOnlyChanges: Boolean);
    /// <summary>Folgefehler abschwächen (#560) wie durch das Kontrollkästchen.</summary>
    procedure SetFollowUps(AMark: Boolean);
    /// <summary>Wählt die Gruppierung AGrouping und füllt neu.</summary>
    procedure SetGrouping(AGrouping: TAtlasMessageGrouping);
    /// <summary>Projekt AIndex (Reihenfolge der Projekte des Dialogs) wählen wie im Feld „Projekt“.</summary>
    procedure SelectProject(AIndex: Integer);
    /// <summary>Gewählte Gruppierung.</summary>
    property Grouping: TAtlasMessageGrouping read CurrentGrouping;
    /// <summary>Werden wahrscheinliche Folgefehler abgeschwächt gezeigt?</summary>
    property FollowUps: Boolean read GetFollowUps;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.Messages.Hosting.Texts;

const
  // Logische Pixel bei 96 dpi.
  cGap = 8;
  cProjectWidth = 220;
  cGroupWidth = 130;
  cSearchWidth = 200;
  /// <summary>Rand rechts neben dem Text eines Kontrollkästchens (Kästchen und Abstand), logische Pixel.</summary>
  cCheckBoxPadding = 32;

{ TAtlasMessagesFilterDialog }

constructor TAtlasMessagesFilterDialog.CreateFiltered(AOwner: TComponent; const ATitle: string; AWidth: Integer;
  const AProjects: TArray<string>; const AServices: TAtlasBuildMessagesServices);
begin
  FServices := AServices;
  FProjects := AProjects;
  inherited CreateDialog(AOwner, ATitle, AWidth);
end;

procedure TAtlasMessagesFilterDialog.StartFiltering;
begin
  FReady := True;
  Refill;
end;

procedure TAtlasMessagesFilterDialog.ShowGrouping(AGrouping: TAtlasMessageGrouping);
begin
  FGroupBox.ItemIndex := Ord(AGrouping);
end;

function TAtlasMessagesFilterDialog.NewLabel(AParent: TWinControl; const ACaption: string; ALeft: Integer): TLabel;
begin
  Result := AddLabel(AParent, ACaption);
  Result.ShowAccelChar := False;
  Result.Left := ALeft;
end;

function TAtlasMessagesFilterDialog.NewBox(AParent: TWinControl; ALeft, AWidth: Integer): TComboBox;
begin
  Result := TComboBox.Create(Self);
  Result.Parent := AParent;
  Result.Style := csDropDownList;
  Result.Left := ALeft;
  Result.Top := 0;
  Result.Width := ScaleValue(AWidth);
  Result.OnChange := FilterChanged;
end;

function TAtlasMessagesFilterDialog.NewCheck(AParent: TWinControl; const ACaption: string; ALeft: Integer): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.Left := ALeft;
  Result.Width := TextWidth(Font, ACaption) + ScaleValue(cCheckBoxPadding);
  Result.OnClick := FilterChanged;
end;

procedure TAtlasMessagesFilterDialog.BuildTop(ARow: TWinControl);
var
  mLabel: TLabel;
begin
  mLabel := NewLabel(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ProjectLabel), 0);
  FProjectBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cProjectWidth);
  mLabel := NewLabel(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupLabel),
    FProjectBox.Left + FProjectBox.Width + ScaleValue(cGap * 2));
  FGroupBox := NewBox(ARow, mLabel.Left + mLabel.Width + ScaleValue(cGap), cGroupWidth);
  mLabel := NewLabel(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.SearchLabel),
    FGroupBox.Left + FGroupBox.Width + ScaleValue(cGap * 2));
  FSearch := TEdit.Create(Self);
  FSearch.Parent := ARow;
  FSearch.Left := mLabel.Left + mLabel.Width + ScaleValue(cGap);
  FSearch.Width := ScaleValue(cSearchWidth);
  FSearch.OnChange := FilterChanged;
end;

procedure TAtlasMessagesFilterDialog.BuildFilter(ARow: TWinControl);
begin
  FErrors := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ShowErrors), 0);
  FWarnings := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ShowWarnings),
    FErrors.Left + FErrors.Width + ScaleValue(cGap));
  FHints := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.ShowHints),
    FWarnings.Left + FWarnings.Width + ScaleValue(cGap));
  FOnlyChanges := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.OnlyChanges),
    FHints.Left + FHints.Width + ScaleValue(cGap * 2));
  FDim := NewCheck(ARow, TAtlasMessagesStrings.Text(TAtlasMessagesTextId.DimFollowUps),
    FOnlyChanges.Left + FOnlyChanges.Width + ScaleValue(cGap * 2));
  // Anfangs alles gezeigt; „Nur Änderungen“ ist aus.
  FErrors.Checked := True;
  FWarnings.Checked := True;
  FHints.Checked := True;
  // Folgefehler abschwächen: Vorgabe aus der Einstellung build.dimFollowUpErrors (an, wenn der Dienst fehlt).
  FDim.Checked := not Assigned(Services.DimFollowUps) or Services.DimFollowUps();
end;

procedure TAtlasMessagesFilterDialog.FillBoxes(const AProject: string);
var
  mProject: string;
  mIndex: Integer;
begin
  mIndex := 0;
  FProjectBox.Items.BeginUpdate;
  try
    for mProject in FProjects do
    begin
      FProjectBox.Items.Add(Services.Logic.ProjectName(mProject));
      if (AProject <> '') and AnsiSameText(mProject, AProject) then
      begin
        mIndex := FProjectBox.Items.Count - 1;
      end;
    end;
  finally
    FProjectBox.Items.EndUpdate;
  end;
  FProjectBox.ItemIndex := mIndex;
  // Ein einziges Projekt hat nichts zu wählen.
  FProjectBox.Enabled := Length(FProjects) > 1;
  FGroupBox.Items.Add(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupByUnit));
  FGroupBox.Items.Add(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupByCode));
  FGroupBox.Items.Add(TAtlasMessagesStrings.Text(TAtlasMessagesTextId.GroupBySeverity));
end;

function TAtlasMessagesFilterDialog.CurrentProject: string;
begin
  Result := '';
  if (FProjectBox.ItemIndex >= 0) and (FProjectBox.ItemIndex <= High(FProjects)) then
  begin
    Result := FProjects[FProjectBox.ItemIndex];
  end;
end;

function TAtlasMessagesFilterDialog.CurrentGrouping: TAtlasMessageGrouping;
begin
  Result := TAtlasMessageGrouping.ByUnit;
  if FGroupBox.ItemIndex = Ord(TAtlasMessageGrouping.ByCode) then
  begin
    Result := TAtlasMessageGrouping.ByCode;
  end
  else if FGroupBox.ItemIndex = Ord(TAtlasMessageGrouping.BySeverity) then
  begin
    Result := TAtlasMessageGrouping.BySeverity;
  end;
end;

function TAtlasMessagesFilterDialog.CurrentFilter: TAtlasReportFilter;
begin
  Result := TAtlasReportFilter.All;
  Result.Severities := [TAtlasCompilerSeverity.Info];
  if FErrors.Checked then
  begin
    Result.Severities := Result.Severities + [TAtlasCompilerSeverity.Error, TAtlasCompilerSeverity.Fatal];
  end;
  if FWarnings.Checked then
  begin
    Result.Severities := Result.Severities + [TAtlasCompilerSeverity.Warning];
  end;
  if FHints.Checked then
  begin
    Result.Severities := Result.Severities + [TAtlasCompilerSeverity.Hint];
  end;
  Result.Text := FSearch.Text;
  Result.OnlyChanges := FOnlyChanges.Checked;
end;

procedure TAtlasMessagesFilterDialog.FilterChanged(Sender: TObject);
begin
  if FReady then
  begin
    Refill;
  end;
end;

procedure TAtlasMessagesFilterDialog.SetFilter(const AQuery: string; AErrors, AWarnings, AHints, AOnlyChanges: Boolean);
begin
  FSearch.Text := AQuery;
  FErrors.Checked := AErrors;
  FWarnings.Checked := AWarnings;
  FHints.Checked := AHints;
  FOnlyChanges.Checked := AOnlyChanges;
  Refill;
end;

procedure TAtlasMessagesFilterDialog.SetFollowUps(AMark: Boolean);
begin
  FDim.Checked := AMark;
  Refill;
end;

function TAtlasMessagesFilterDialog.GetFollowUps: Boolean;
begin
  Result := FDim.Checked;
end;

procedure TAtlasMessagesFilterDialog.SetGrouping(AGrouping: TAtlasMessageGrouping);
begin
  ShowGrouping(AGrouping);
  Refill;
end;

procedure TAtlasMessagesFilterDialog.SelectProject(AIndex: Integer);
begin
  FProjectBox.ItemIndex := AIndex;
  Refill;
end;

end.
