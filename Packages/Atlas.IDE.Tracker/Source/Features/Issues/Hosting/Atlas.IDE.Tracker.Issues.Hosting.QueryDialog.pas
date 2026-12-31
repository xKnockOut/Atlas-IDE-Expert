/// <summary>Dialog „Abfrage bearbeiten“: Name, Verbindung, Tracker-Projekt, Abfrage, Vorlagen und „Testen“.</summary>
/// <remarks>
/// Dialog „Abfrage bearbeiten“ (#1263) aus der Tabelle „Abfragen“ der Seite
/// Issue-Tracker (#1262): Name, Verbindung, Tracker-Projekt, Abfrage, Vorlagen
/// und der Knopf „Testen“.
/// - Vorlagen (Hosting.QueryDialog.Choices) je Anbieter der gewählten
///   Verbindung (ohne Verbindung: aller Verbindungen), bei YouTrack in der
///   erkannten Sprache, sonst Deutsch und Englisch.
/// - „Testen“ schickt die Abfrage samt Projekt einmal an den Tracker der
///   gewählten Verbindung (ohne Verbindung: der ersten); das Netz macht der
///   Aufrufer im Hintergrund (OnTest, höchstens 5 s), das Ergebnis kommt im
///   Hauptthread über ShowResult. Ist der Dialog dann schon zu, verfällt es.
/// - Das Feld „Abfrage“ hilft beim Tippen (#2438), wenn der Aufrufer Assist
///   mitgibt; gefragt wird derselbe Tracker wie bei „Testen“.
/// Reine VCL; gespeichert wird vom Aufrufer.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryDialog;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Forms.Dialog,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Templates,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts;

type
  /// <summary>„Testen“ im Dialog „Abfrage bearbeiten“ (#1263): ATarget (Abfrage, Projekt, Sprache) über
  /// AConnection im Hintergrund abfragen und ADone im Hauptthread aufrufen.</summary>
  TAtlasQueryTestEvent = reference to procedure(const AConnection: TAtlasTrackerConnection;
    const ATarget: TAtlasTrackerTarget; const ADone: TAtlasQueryTestDone);

  /// <summary>Was der Dialog von außen braucht.</summary>
  TAtlasQueryDialogServices = record
    /// <summary>„Testen“; nil = Knopf gesperrt.</summary>
    OnTest: TAtlasQueryTestEvent;
    /// <summary>Hilfe beim Tippen der Abfrage; nil ohne.</summary>
    Assist: IAtlasQueryAssist;
    /// <summary>Vorlagen je Anbieter und Sprache.</summary>
    Texts: IAtlasTrackerSettingsTexts;
    /// <summary>Bestimmt den Tracker, bei dem gefragt wird.</summary>
    Plan: IAtlasTrackerSettingsPlan;
  end;

  TAtlasTrackerQueryDialog = class;

  /// <summary>Verbindung vom laufenden Test zum Dialog; nil, sobald der Dialog weg ist.</summary>
  TAtlasQueryDialogLink = class(TInterfacedObject)
  private
    FDialog: TAtlasTrackerQueryDialog;
  public
    /// <summary>Dialog, an den das Ergebnis des Tests geht; nil, sobald er weg ist.</summary>
    property Dialog: TAtlasTrackerQueryDialog read FDialog write FDialog;
  end;

  /// <summary>Steuerelemente des Dialogs.</summary>
  TAtlasQueryDialogView = record
    Name: TEdit;
    Connection: TAtlasChoiceBox;
    Project: TEdit;
    Query: TEdit;
    Template: TAtlasChoiceBox;
    Test: TButton;
    Result: TMemo;
    Ok: TButton;
    Cancel: TButton;
  end;

  TAtlasTrackerQueryDialog = class(TAtlasDialog)
  private
    FView: TAtlasQueryDialogView;
    FConnections: TArray<TAtlasTrackerConnection>;
    FTemplates: TArray<TAtlasTrackerTemplate>;
    FTaken: TArray<string>;
    /// <summary>Verbindung der Abfrage, die es nicht mehr gibt; '' ohne.</summary>
    FMissingConnection: string;
    FServices: TAtlasQueryDialogServices;
    FLink: TAtlasQueryDialogLink;
    FLinkRef: IInterface;
    FTesting: Boolean;
    /// <summary>Zeilen für Name, Verbindung, Projekt, Abfrage und Vorlage anlegen.</summary>
    procedure BuildFields;
    /// <summary>Knopf „Testen“ und Ergebnisfeld anlegen.</summary>
    procedure BuildTest;
    /// <summary>Knöpfe OK und Abbrechen unten anlegen und die Höhe des Dialogs setzen.</summary>
    procedure BuildButtons;
    /// <summary>Auswahl der Verbindungen füllen („(alle)“ zuerst) und AConnection wählen.</summary>
    procedure FillConnections(const AConnection: string);
    /// <summary>Zeile mit Beschriftung ACaption und Steuerelement AControl anfügen.</summary>
    function AddRow(const ACaption: string; AControl: TWinControl): TPanel;
    /// <summary>Knopf mit ACaption und Klick AClick auf AParent anlegen.</summary>
    function AddButton(AParent: TWinControl; const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Vorlagen zur gewählten Verbindung in die Auswahl füllen.</summary>
    procedure FillTemplates;
    /// <summary>Knöpfe nach den Feldern freigeben; OK nur mit Name, Abfrage und freiem Namen.</summary>
    procedure Changed(Sender: TObject);
    /// <summary>Anderer Tracker oder anderes Projekt: Was zur Abfrage gemeldet war, gilt nicht mehr.</summary>
    procedure TrackerChange(Sender: TObject);
    /// <summary>Andere Verbindung: Vorlagen neu füllen.</summary>
    procedure ConnectionChange(Sender: TObject);
    /// <summary>Gewählte Vorlage in das Feld Abfrage setzen.</summary>
    procedure TemplateChange(Sender: TObject);
    /// <summary>Tracker für „Testen“ und die Hilfe beim Tippen: der der gewählten Verbindung, bei „(alle)“ der
    /// ersten; False ohne Verbindung.</summary>
    function TargetOfFields(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>„Testen“: Abfrage über die Verbindung im Hintergrund an den Tracker schicken.</summary>
    procedure TestClick(Sender: TObject);
    /// <summary>Listen und fehlende Verbindung leeren.</summary>
    procedure ClearFields;
    /// <summary>OK schließt den Dialog nur, wenn der Knopf frei ist.</summary>
    procedure OkClick(Sender: TObject);
    /// <summary>Abbrechen schließt den Dialog.</summary>
    procedure CancelClick(Sender: TObject);
  public
    /// <summary>AConnections: Verbindungen in der Reihenfolge der Seite; ATaken: Namen der übrigen Abfragen.</summary>
    constructor CreateDialog(AOwner: TComponent; const AQuery: TAtlasTrackerQuery;
      const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>;
      const AServices: TAtlasQueryDialogServices);
    destructor Destroy; override;
    /// <summary>Abfrage aus den Feldern.</summary>
    function Query: TAtlasTrackerQuery;
    /// <summary>Verbindung, über die „Testen“ fragt; False ohne Verbindung.</summary>
    function TestConnection(out AConnection: TAtlasTrackerConnection): Boolean;
    /// <summary>Verbindung wählen (0 = alle, sonst Index + 1); die Vorlagen folgen.</summary>
    procedure SelectConnection(AChoice: Integer);
    /// <summary>Vorlage AIndex (in Templates) in das Feld Abfrage setzen.</summary>
    procedure ApplyTemplate(AIndex: Integer);
    /// <summary>Ergebnis von „Testen“ zeigen.</summary>
    procedure ShowResult(const AResult: TAtlasTrackerQueryTestResult; const AConnectionName: string);
    /// <summary>Modal; True mit geänderter AQuery bei OK. Parameter wie CreateDialog.</summary>
    class function Execute(var AQuery: TAtlasTrackerQuery; const AConnections: TArray<TAtlasTrackerConnection>;
      const ATaken: TArray<string>; const AServices: TAtlasQueryDialogServices): Boolean; static;
    /// <summary>Steuerelemente des Dialogs.</summary>
    property View: TAtlasQueryDialogView read FView;
    /// <summary>Vorlagen zur gewählten Verbindung.</summary>
    property Templates: TArray<TAtlasTrackerTemplate> read FTemplates;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Choices,
  Atlas.IDE.Tracker.Issues.Hosting.QueryDialog.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cGap = 8;
  cLabelWidth = 110;
  cDialogWidth = 560;
  cRowHeight = 30;
  cControlTop = 4;
  cTestRowHeight = 36;
  cResultHeight = 84;
  cBottomHeight = 44;
  cButtonPadding = 32;
  cMinButtonWidth = 90;
  cButtonHeight = 28;

{ TAtlasTrackerQueryDialog }

constructor TAtlasTrackerQueryDialog.CreateDialog(AOwner: TComponent; const AQuery: TAtlasTrackerQuery;
  const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>;
  const AServices: TAtlasQueryDialogServices);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FConnections := AConnections;
  FTaken := ATaken;
  FServices := AServices;
  FLink := TAtlasQueryDialogLink.Create;
  FLink.Dialog := Self;
  FLinkRef := FLink;
  Caption := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Title);
  BorderIcons := [biSystemMenu];
  BuildFields;
  BuildTest;
  BuildButtons;
  // Größer ziehen: Felder werden breiter, das Ergebnis des Tests nimmt die Höhe auf.
  AllowResize(FView.Result);
  FillConnections(AQuery.Connection);
  FView.Name.Text := AQuery.Name;
  FView.Project.Text := AQuery.Project;
  FView.Query.Text := AQuery.Query;
  FillTemplates;
  FView.Name.OnChange := Changed;
  FView.Query.OnChange := Changed;
  FView.Project.OnChange := TrackerChange;
  FView.Connection.OnChange := ConnectionChange;
  FView.Template.OnChange := TemplateChange;
  (FView.Query as TAtlasQueryEdit).OnTarget := TargetOfFields;
  (FView.Query as TAtlasQueryEdit).Assist := AServices.Assist;
  ActiveControl := FView.Query;
  Changed(nil);
end;

destructor TAtlasTrackerQueryDialog.Destroy;
begin
  // Ein Test, der danach fertig wird, findet keinen Dialog mehr.
  if FLink <> nil then
  begin
    FLink.Dialog := nil;
  end;
  FLinkRef := nil;
  ClearFields;
  inherited Destroy;
end;

procedure TAtlasTrackerQueryDialog.BuildFields;
begin
  FView.Name := TEdit.Create(Self);
  AddRow(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Name), FView.Name);
  FView.Connection := TAtlasChoiceBox.Create(Self);
  AddRow(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectConnection), FView.Connection);
  FView.Project := TEdit.Create(Self);
  AddRow(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectProject), FView.Project);
  FView.Template := TAtlasChoiceBox.Create(Self);
  AddRow(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Template), FView.Template);
  FView.Query := TAtlasQueryEdit.Create(Self);
  AddRow(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Query), FView.Query);
end;

procedure TAtlasTrackerQueryDialog.BuildTest;
var
  mTestRow: TPanel;
begin
  mTestRow := TPanel.Create(Self);
  mTestRow.Parent := Self;
  mTestRow.Align := alTop;
  mTestRow.Top := ClientHeight;
  mTestRow.Height := ScaleValue(cTestRowHeight);
  mTestRow.BevelOuter := bvNone;
  FView.Test := AddButton(mTestRow, TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Test), TestClick);
  FView.Test.Left := ScaleValue(cGap + cLabelWidth);
  FView.Test.Anchors := [akTop, akLeft];
  FView.Result := TMemo.Create(Self);
  FView.Result.Parent := Self;
  FView.Result.Align := alTop;
  FView.Result.Top := ClientHeight;
  FView.Result.AlignWithMargins := True;
  FView.Result.Margins.SetBounds(ScaleValue(cGap + cLabelWidth), 0, ScaleValue(cGap), ScaleValue(cGap));
  FView.Result.Height := ScaleValue(cResultHeight);
  FView.Result.ReadOnly := True;
  FView.Result.ScrollBars := ssVertical;
  FView.Result.TabStop := False;
end;

procedure TAtlasTrackerQueryDialog.BuildButtons;
var
  mBottom: TPanel;
begin
  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.Height := ScaleValue(cBottomHeight);
  mBottom.BevelOuter := bvNone;
  FView.Cancel := AddButton(mBottom, TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Cancel), CancelClick);
  FView.Cancel.Cancel := True;
  FView.Cancel.Left := mBottom.ClientWidth - FView.Cancel.Width - ScaleValue(cGap);
  FView.Ok := AddButton(mBottom, TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Ok), OkClick);
  FView.Ok.Default := True;
  FView.Ok.Left := FView.Cancel.Left - FView.Ok.Width - ScaleValue(cGap);
  ClientHeight := FView.Result.Top + FView.Result.Height + ScaleValue(cGap) + mBottom.Height;
end;

procedure TAtlasTrackerQueryDialog.FillConnections(const AConnection: string);
var
  mNames: TArray<string>;
  mChoice: Integer;
  mIndex: Integer;
begin
  // Auswahl: „(alle)“, dann die Verbindungen (wie die Tabelle).
  mNames := TArray<string>.Create(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.AnyConnection));
  mChoice := 0;
  for mIndex := 0 to High(FConnections) do
  begin
    mNames := mNames + [FConnections[mIndex].Name];
    if (AConnection <> '') and SameText(FConnections[mIndex].Name, AConnection) then
    begin
      mChoice := mIndex + 1;
    end;
  end;
  // Eine Verbindung, die es nicht mehr gibt, bleibt sichtbar, bis der Benutzer eine andere wählt.
  FMissingConnection := '';
  if (AConnection <> '') and (mChoice = 0) then
  begin
    FMissingConnection := AConnection;
    mNames := mNames + [AConnection];
    mChoice := High(mNames);
  end;
  FView.Connection.SetChoices(mNames);
  FView.Connection.Choice := mChoice;
end;

function TAtlasTrackerQueryDialog.AddRow(const ACaption: string; AControl: TWinControl): TPanel;
var
  mLabel: TLabel;
begin
  Result := TPanel.Create(Self);
  Result.Parent := Self;
  Result.Align := alTop;
  Result.Top := ClientHeight;
  Result.Height := ScaleValue(cRowHeight);
  Result.BevelOuter := bvNone;
  mLabel := TLabel.Create(Self);
  mLabel.Parent := Result;
  mLabel.Left := ScaleValue(cGap);
  mLabel.Top := ScaleValue(cGap);
  mLabel.Caption := ACaption;
  mLabel.ShowAccelChar := False;
  AControl.Parent := Result;
  AControl.Left := ScaleValue(cGap + cLabelWidth);
  AControl.Top := ScaleValue(cControlTop);
  AControl.Width := Result.ClientWidth - AControl.Left - ScaleValue(cGap);
  AControl.Anchors := [akLeft, akTop, akRight];
  mLabel.FocusControl := AControl;
end;

function TAtlasTrackerQueryDialog.AddButton(AParent: TWinControl; const ACaption: string;
  AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := AParent;
  Result.Caption := ACaption;
  Result.OnClick := AClick;
  Canvas.Font := Font;
  Result.Width := Canvas.TextWidth(ACaption) + ScaleValue(cButtonPadding);
  if Result.Width < ScaleValue(cMinButtonWidth) then
  begin
    Result.Width := ScaleValue(cMinButtonWidth);
  end;
  Result.Top := ScaleValue(cGap div 2);
  Result.Height := ScaleValue(cButtonHeight);
  Result.Anchors := [akTop, akRight];
end;

procedure TAtlasTrackerQueryDialog.FillTemplates;
var
  mCaptions: TArray<string>;
  mTemplate: TAtlasTrackerTemplate;
begin
  FTemplates := TAtlasQueryDialogChoices.TemplatesFor(FServices.Texts, FConnections,
    FView.Connection.Choice);
  mCaptions := TArray<string>.Create(TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.TemplatePick));
  for mTemplate in FTemplates do
  begin
    mCaptions := mCaptions + [TAtlasQueryDialogChoices.TemplateCaption(mTemplate)];
  end;
  FView.Template.SetChoices(mCaptions);
  FView.Template.Choice := 0;
end;

procedure TAtlasTrackerQueryDialog.Changed(Sender: TObject);
var
  mQuery: TAtlasTrackerQuery;
  mTaken: Boolean;
  mName: string;
  mConnection: TAtlasTrackerConnection;
begin
  mQuery := Query;
  mTaken := False;
  for mName in FTaken do
  begin
    if SameText(mName, mQuery.Name) then
    begin
      mTaken := True;
    end;
  end;
  FView.Ok.Enabled := (mQuery.Name <> '') and not mTaken and (mQuery.Query <> '');
  FView.Test.Enabled := not FTesting and Assigned(FServices.OnTest) and TestConnection(mConnection);
  if mTaken then
  begin
    FView.Result.Text := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.NameTaken);
  end;
end;

procedure TAtlasTrackerQueryDialog.TrackerChange(Sender: TObject);
begin
  (FView.Query as TAtlasQueryEdit).Forget;
  Changed(Sender);
end;

procedure TAtlasTrackerQueryDialog.ConnectionChange(Sender: TObject);
begin
  FillTemplates;
  TrackerChange(Sender);
end;

procedure TAtlasTrackerQueryDialog.TemplateChange(Sender: TObject);
begin
  ApplyTemplate(FView.Template.Choice - 1);
end;

function TAtlasTrackerQueryDialog.TargetOfFields(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := FServices.Plan.QueryTarget(FConnections, Query, ATarget);
end;

procedure TAtlasTrackerQueryDialog.TestClick(Sender: TObject);
var
  mConnection: TAtlasTrackerConnection;
  mTarget: TAtlasTrackerTarget;
  mLinkRef: IInterface;
  mLink: TAtlasQueryDialogLink;
  mName: string;
begin
  // Wie in „Meine Issues“: Projekt aus dem Feld, Abfrage leer = Vorgabe in der Sprache der Verbindung.
  if FTesting or not Assigned(FServices.OnTest) or not TestConnection(mConnection) or not TargetOfFields(mTarget) then
  begin
    Exit;
  end;
  FTesting := True;
  FView.Result.Text := TAtlasQueryDialogStrings.Text(TAtlasQueryDialogTextId.Testing);
  Changed(Sender);
  mLinkRef := FLinkRef;
  mLink := FLink;
  mName := mConnection.Name;
  FServices.OnTest(mConnection, mTarget,
    procedure(const AResult: TAtlasTrackerQueryTestResult)
    begin
      if (mLinkRef <> nil) and (mLink.Dialog <> nil) then
      begin
        mLink.Dialog.ShowResult(AResult, mName);
      end;
    end);
end;

procedure TAtlasTrackerQueryDialog.ClearFields;
begin
  FConnections := nil;
  FTemplates := nil;
  FTaken := nil;
  FMissingConnection := '';
end;

procedure TAtlasTrackerQueryDialog.OkClick(Sender: TObject);
begin
  if not FView.Ok.Enabled then
  begin
    Exit;
  end;
  ModalResult := mrOk;
end;

procedure TAtlasTrackerQueryDialog.CancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

function TAtlasTrackerQueryDialog.Query: TAtlasTrackerQuery;
var
  mChoice: Integer;
  mConnection: string;
begin
  mChoice := FView.Connection.Choice;
  mConnection := '';
  if (mChoice >= 1) and (mChoice <= Length(FConnections)) then
  begin
    mConnection := FConnections[mChoice - 1].Name;
  end
  else if mChoice > Length(FConnections) then
  begin
    // Verbindung, die es nicht mehr gibt: unverändert lassen.
    mConnection := FMissingConnection;
  end;
  Result := TAtlasTrackerQuery.Create(FView.Name.Text, FView.Query.Text, mConnection, FView.Project.Text);
end;

function TAtlasTrackerQueryDialog.TestConnection(out AConnection: TAtlasTrackerConnection): Boolean;
var
  mChoice: Integer;
begin
  mChoice := FView.Connection.Choice;
  Result := Length(FConnections) > 0;
  if not Result then
  begin
    Exit;
  end;
  if (mChoice >= 1) and (mChoice <= Length(FConnections)) then
  begin
    AConnection := FConnections[mChoice - 1];
  end
  else if mChoice = 0 then
  begin
    // „(alle)“: getestet wird über die erste Verbindung.
    AConnection := FConnections[0];
  end
  else
  begin
    Result := False;
  end;
end;

procedure TAtlasTrackerQueryDialog.SelectConnection(AChoice: Integer);
begin
  FView.Connection.Choice := AChoice;
  ConnectionChange(FView.Connection);
end;

procedure TAtlasTrackerQueryDialog.ApplyTemplate(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FTemplates)) then
  begin
    Exit;
  end;
  FView.Query.Text := FTemplates[AIndex].Query;
  // Zurück auf „(Vorlage einsetzen …)“, damit dieselbe Vorlage noch einmal wählbar bleibt.
  FView.Template.Choice := 0;
  Changed(FView.Template);
end;

procedure TAtlasTrackerQueryDialog.ShowResult(const AResult: TAtlasTrackerQueryTestResult;
  const AConnectionName: string);
begin
  FTesting := False;
  FView.Result.Text := TAtlasQueryDialogChoices.ResultText(AResult, AConnectionName);
  Changed(nil);
end;

class function TAtlasTrackerQueryDialog.Execute(var AQuery: TAtlasTrackerQuery;
  const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>;
  const AServices: TAtlasQueryDialogServices): Boolean;
var
  mDialog: TAtlasTrackerQueryDialog;
begin
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, AQuery, AConnections, ATaken, AServices);
  try
    Result := mDialog.ShowModal = mrOk;
    if Result then
    begin
      AQuery := mDialog.Query;
    end;
  finally
    mDialog.Free;
  end;
end;

end.
