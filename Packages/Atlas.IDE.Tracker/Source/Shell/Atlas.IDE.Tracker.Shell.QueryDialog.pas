/// <summary>Dialog „Abfrage bearbeiten“: Name, Verbindung, Tracker-Projekt, Abfrage, Vorlagen und „Testen“.</summary>
/// <remarks>
/// Dialog „Abfrage bearbeiten“ (#1263) aus der Tabelle „Abfragen“ der Seite
/// Issue-Tracker (#1262): Name, Verbindung, Tracker-Projekt, Abfrage, Vorlagen
/// und der Knopf „Testen“.
/// - Vorlagen (IAtlasTrackerSettingsTexts) je Anbieter der gewählten
///   Verbindung (ohne Verbindung: aller Verbindungen), bei YouTrack in der
///   erkannten Sprache, sonst Deutsch und Englisch.
/// - „Testen“ schickt die Abfrage samt Projekt einmal an den Tracker der
///   gewählten Verbindung (ohne Verbindung: der ersten); das Netz macht der
///   Aufrufer im Hintergrund (OnTest, höchstens 5 s), das Ergebnis kommt im
///   Hauptthread über ShowResult. Ist der Dialog dann schon zu, verfällt es.
/// - ResultText: Meldung zur Ursache, Tipp auf die deutsche Vorlage und die
///   tatsächlich gesendete Abfrage; nie das Token.
/// - Das Feld „Abfrage“ hilft beim Tippen (#2438), wenn der Aufrufer AAssist
///   mitgibt; gefragt wird derselbe Tracker wie bei „Testen“.
/// Reine VCL; gespeichert wird vom Aufrufer.</remarks>
unit Atlas.IDE.Tracker.Shell.QueryDialog;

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
  Atlas.IDE.Tracker.Issues.Contract.QueryTest;

type
  /// <summary>„Testen“ im Dialog „Abfrage bearbeiten“ (#1263): ATarget (Abfrage, Projekt, Sprache) über
  /// AConnection im Hintergrund abfragen und ADone im Hauptthread aufrufen.</summary>
  TAtlasQueryTestEvent = reference to procedure(const AConnection: TAtlasTrackerConnection;
    const ATarget: TAtlasTrackerTarget; const ADone: TAtlasQueryTestDone);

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
    FOnTest: TAtlasQueryTestEvent;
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
    /// <summary>AProvider in die Liste; bei verschiedenen Sprachen desselben Anbieters gelten alle Vorlagen.</summary>
    class procedure AddProvider(var AProviders, ALanguages: TArray<string>; const AProvider, ALanguage: string);
      static;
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
    /// <summary>AConnections: Verbindungen in der Reihenfolge der Seite; ATaken: Namen der übrigen Abfragen;
    /// AAssist: Hilfe beim Tippen der Abfrage, nil ohne.</summary>
    constructor CreateDialog(AOwner: TComponent; const AQuery: TAtlasTrackerQuery;
      const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>;
      const AOnTest: TAtlasQueryTestEvent; const AAssist: IAtlasQueryAssist);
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
    /// <summary>Text zum Ergebnis: Ursache, Tipp, gesendete Abfrage.</summary>
    class function ResultText(const AResult: TAtlasTrackerQueryTestResult; const AConnectionName: string): string;
      static;
    /// <summary>„YouTrack · Mir zugewiesen (Deutsch)“; GitHub ohne Sprache.</summary>
    class function TemplateCaption(const ATemplate: TAtlasTrackerTemplate): string; static;
    /// <summary>Vorlagen zur Verbindung AChoice (0 = alle, sonst Index + 1 in AConnections).</summary>
    class function TemplatesFor(const AConnections: TArray<TAtlasTrackerConnection>;
      AChoice: Integer): TArray<TAtlasTrackerTemplate>; static;
    /// <summary>Modal; True mit geänderter AQuery bei OK. Parameter wie CreateDialog.</summary>
    class function Execute(var AQuery: TAtlasTrackerQuery; const AConnections: TArray<TAtlasTrackerConnection>;
      const ATaken: TArray<string>; const AOnTest: TAtlasQueryTestEvent;
      const AAssist: IAtlasQueryAssist): Boolean; static;
    /// <summary>Steuerelemente des Dialogs.</summary>
    property View: TAtlasQueryDialogView read FView;
    /// <summary>Vorlagen zur gewählten Verbindung.</summary>
    property Templates: TArray<TAtlasTrackerTemplate> read FTemplates;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit,
  Atlas.IDE.Tracker.Shell.QueryAssist,
  Atlas.IDE.Tracker.Shell.Texts,
  Atlas.IDE.Tracker.Issues.Hosting.Texts,
  Atlas.IDE.Tracker.Issues.Contract.SettingsTexts,
  Atlas.IDE.Tracker.Issues.Providers.SettingsTexts;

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
  cGitHubCaption = 'GitHub';
  cYouTrackCaption = 'YouTrack';

{ TAtlasTrackerQueryDialog }

constructor TAtlasTrackerQueryDialog.CreateDialog(AOwner: TComponent; const AQuery: TAtlasTrackerQuery;
  const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>;
  const AOnTest: TAtlasQueryTestEvent; const AAssist: IAtlasQueryAssist);
begin
  inherited CreateDialog(AOwner, '', cDialogWidth);
  FConnections := AConnections;
  FTaken := ATaken;
  FOnTest := AOnTest;
  FLink := TAtlasQueryDialogLink.Create;
  FLink.Dialog := Self;
  FLinkRef := FLink;
  Caption := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogTitle);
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
  (FView.Query as TAtlasQueryEdit).Assist := AAssist;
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
  AddRow(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryName), FView.Name);
  FView.Connection := TAtlasChoiceBox.Create(Self);
  AddRow(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectConnection), FView.Connection);
  FView.Project := TEdit.Create(Self);
  AddRow(TAtlasIssueStrings.Text(TAtlasIssueTextId.SettingsIssuesProjectProject), FView.Project);
  FView.Template := TAtlasChoiceBox.Create(Self);
  AddRow(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogTemplate), FView.Template);
  FView.Query := TAtlasQueryEdit.Create(Self);
  AddRow(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQuery), FView.Query);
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
  FView.Test := AddButton(mTestRow, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogTest), TestClick);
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
  FView.Cancel := AddButton(mBottom, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogCancel), CancelClick);
  FView.Cancel.Cancel := True;
  FView.Cancel.Left := mBottom.ClientWidth - FView.Cancel.Width - ScaleValue(cGap);
  FView.Ok := AddButton(mBottom, TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogOk), OkClick);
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
  mNames := TArray<string>.Create(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryAny));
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

class procedure TAtlasTrackerQueryDialog.AddProvider(var AProviders, ALanguages: TArray<string>;
  const AProvider, ALanguage: string);
var
  mOther: Integer;
begin
  for mOther := 0 to High(AProviders) do
  begin
    if SameText(AProviders[mOther], AProvider) then
    begin
      // Verschiedene Sprachen beim selben Anbieter: alle Vorlagen.
      if not SameText(ALanguages[mOther], ALanguage) then
      begin
        ALanguages[mOther] := '';
      end;
      Exit;
    end;
  end;
  AProviders := AProviders + [AProvider];
  ALanguages := ALanguages + [ALanguage];
end;

procedure TAtlasTrackerQueryDialog.FillTemplates;
var
  mCaptions: TArray<string>;
  mTemplate: TAtlasTrackerTemplate;
begin
  FTemplates := TemplatesFor(FConnections, FView.Connection.Choice);
  mCaptions := TArray<string>.Create(TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogTemplatePick));
  for mTemplate in FTemplates do
  begin
    mCaptions := mCaptions + [TemplateCaption(mTemplate)];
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
  FView.Test.Enabled := not FTesting and Assigned(FOnTest) and TestConnection(mConnection);
  if mTaken then
  begin
    FView.Result.Text := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.SettingsIssuesQueryNameTaken);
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
  Result := TAtlasTrackerShellQueryAssist.TargetOf(FConnections, Query, ATarget);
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
  if FTesting or not Assigned(FOnTest) or not TestConnection(mConnection) or not TargetOfFields(mTarget) then
  begin
    Exit;
  end;
  FTesting := True;
  FView.Result.Text := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryDialogTesting);
  Changed(Sender);
  mLinkRef := FLinkRef;
  mLink := FLink;
  mName := mConnection.Name;
  FOnTest(mConnection, mTarget,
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
  FView.Result.Text := ResultText(AResult, AConnectionName);
  Changed(nil);
end;

class function TAtlasTrackerQueryDialog.ResultText(const AResult: TAtlasTrackerQueryTestResult;
  const AConnectionName: string): string;
var
  mLines: TArray<string>;
begin
  case AResult.Outcome of
    TAtlasTrackerQueryOutcome.Found:
      if AResult.More then
      begin
        mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestFoundMore, [AResult.Count, AResult.ElapsedMs,
          string.Join(', ', AResult.Keys)])];
      end
      else
      begin
        mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestFound, [AResult.Count, AResult.ElapsedMs,
          string.Join(', ', AResult.Keys)])];
      end;
    TAtlasTrackerQueryOutcome.Empty:
      mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestEmpty, [AResult.ElapsedMs])];
    TAtlasTrackerQueryOutcome.NoToken:
      mLines := [TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryTestNoToken)];
    TAtlasTrackerQueryOutcome.NotConfigured:
      mLines := [TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryTestNotConfigured)];
    TAtlasTrackerQueryOutcome.Rejected:
      mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestRejected, [AResult.HttpStatus])];
    TAtlasTrackerQueryOutcome.ProjectUnknown:
      mLines := [TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryTestProjectUnknown)];
    TAtlasTrackerQueryOutcome.QueryRejected:
      mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestQueryRejected, [AResult.HttpStatus,
        AResult.TrackerMessage])];
    TAtlasTrackerQueryOutcome.Unreadable:
      mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestUnreadable, [AResult.HttpStatus])];
    TAtlasTrackerQueryOutcome.ServerError:
      mLines := [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestServerError, [AResult.HttpStatus])];
  else
    mLines := [TAtlasOptionsStrings.Text(TAtlasOptionsTextId.QueryTestUnreachable)];
  end;
  if AResult.SuggestedQuery <> '' then
  begin
    mLines := mLines + [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestTipGerman, [AResult.SuggestedQuery])];
  end;
  if AResult.SentQuery <> '' then
  begin
    mLines := mLines + [TAtlasOptionsStrings.Fmt(TAtlasOptionsTextId.QueryTestSent,
      [AConnectionName, AResult.SentQuery])];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

class function TAtlasTrackerQueryDialog.TemplateCaption(const ATemplate: TAtlasTrackerTemplate): string;
var
  mProvider, mKind: string;
begin
  if ATemplate.Provider = TAtlasTrackerTarget.cGitHub then
  begin
    mProvider := cGitHubCaption;
  end
  else
  begin
    mProvider := cYouTrackCaption;
  end;
  case ATemplate.Kind of
    TAtlasTrackerTemplateKind.CurrentSprint:
      mKind := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTemplateCurrentSprint);
    TAtlasTrackerTemplateKind.CreatedByMe:
      mKind := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTemplateCreatedByMe);
    TAtlasTrackerTemplateKind.RecentlyChanged:
      mKind := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTemplateRecentlyChanged);
    TAtlasTrackerTemplateKind.Watched:
      mKind := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTemplateWatched);
    TAtlasTrackerTemplateKind.Mentioned:
      mKind := TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerTemplateMentioned);
  else
    mKind := TAtlasMyIssuesStrings.Text(TAtlasMyIssuesTextId.WelcomeIssuesQueryDefault);
  end;
  Result := mProvider + ' · ' + mKind;
  // GitHub kennt nur englische Suchbegriffe; die Sprache zu nennen hilft nur bei YouTrack.
  if ATemplate.Provider = TAtlasTrackerTarget.cGitHub then
  begin
    Exit;
  end;
  if ATemplate.Language = TAtlasTrackerTemplate.cGerman then
  begin
    Result := Result + ' (' + TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerLanguageGerman) + ')';
  end
  else
  begin
    Result := Result + ' (' + TAtlasOptionsStrings.Text(TAtlasOptionsTextId.TrackerLanguageEnglish) + ')';
  end;
end;

class function TAtlasTrackerQueryDialog.TemplatesFor(const AConnections: TArray<TAtlasTrackerConnection>;
  AChoice: Integer): TArray<TAtlasTrackerTemplate>;
var
  mTexts: IAtlasTrackerSettingsTexts;
  mProviders: TArray<string>;
  mLanguages: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mProviders := nil;
  mLanguages := nil;
  if (AChoice >= 1) and (AChoice <= Length(AConnections)) then
  begin
    AddProvider(mProviders, mLanguages, AConnections[AChoice - 1].Provider, AConnections[AChoice - 1].Language);
  end
  else
  begin
    for mIndex := 0 to High(AConnections) do
    begin
      AddProvider(mProviders, mLanguages, AConnections[mIndex].Provider, AConnections[mIndex].Language);
    end;
  end;
  // Ohne Verbindung: alle Vorlagen beider Anbieter.
  if Length(mProviders) = 0 then
  begin
    mProviders := TArray<string>.Create(TAtlasTrackerTarget.cYouTrack, TAtlasTrackerTarget.cGitHub);
    mLanguages := TArray<string>.Create('', '');
  end;
  mTexts := TAtlasTrackerSettingsTexts.Create;
  for mIndex := 0 to High(mProviders) do
  begin
    Result := Result + mTexts.Templates(mProviders[mIndex], mLanguages[mIndex]);
  end;
end;

class function TAtlasTrackerQueryDialog.Execute(var AQuery: TAtlasTrackerQuery;
  const AConnections: TArray<TAtlasTrackerConnection>; const ATaken: TArray<string>;
  const AOnTest: TAtlasQueryTestEvent; const AAssist: IAtlasQueryAssist): Boolean;
var
  mDialog: TAtlasTrackerQueryDialog;
begin
  mDialog := TAtlasTrackerQueryDialog.CreateDialog(nil, AQuery, AConnections, ATaken, AOnTest, AAssist);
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
