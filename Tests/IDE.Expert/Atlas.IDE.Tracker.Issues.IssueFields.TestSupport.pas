unit Atlas.IDE.Tracker.Issues.IssueFields.TestSupport;

// Prüfstand der Feldleiste (#2434): Steuerung mit nachgestelltem Tracker, Fenster und Hintergrund. Was in den
// Hintergrund geht, sammelt eine Warteschlange, bis der Test es ausführt: Reihenfolge und Zeitpunkt der Antworten
// bestimmt der Test.

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.AiSummary,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.Fields,
  Atlas.IDE.Tracker.Issues.Contract.FieldsView,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.FieldPrompts,
  Atlas.IDE.Tracker.Issues.IssueFields;

const
  /// <summary>Felder im Blatt des Prüfstands: Einzelwert, zwei Mehrfachwerte ohne ID im Projekt (wie GitHub), eine
  /// und mehrere Personen, Zahl, Zustandsmaschine.</summary>
  cPrio = 'prio';
  cLabels = 'labels';
  cVersions = 'versions';
  cOwner = 'owner';
  cWatchers = 'watchers';
  cPoints = 'points';
  cState = 'state';
  /// <summary>Adresse, bei der der Prüfstand nach dem eigenen Anmeldenamen fragt.</summary>
  cLoginUrl = 'https://beispiel.youtrack.cloud/api/users/me';

type
  /// <summary>Tracker mit Feldern und Personensuche: antwortet, was der Test einträgt, und schreibt die Aufrufe mit.
  /// </summary>
  TFakeFieldsTracker = class(TInterfacedObject, IAtlasTrackerIssueFields, IAtlasTrackerPeople)
  public
    /// <summary>Felder beim Tracker; ohne Kennung antwortet er mit der aus der Frage.</summary>
    Sheet: TAtlasIssueFieldSheet;
    /// <summary>Ergebnis von ReadFields.</summary>
    ReadResult: TAtlasTrackerWriteResult;
    /// <summary>Werteliste jedes Felds.</summary>
    Choices: TArray<TAtlasIssueFieldValue>;
    /// <summary>Ergebnis von ReadChoices.</summary>
    ChoicesResult: TAtlasTrackerWriteResult;
    /// <summary>Gefundene Personen.</summary>
    People: TArray<TAtlasTrackerUser>;
    /// <summary>Fehler der Personensuche; None = gefunden.</summary>
    PeopleError: TAtlasCiFetchError;
    /// <summary>Ergebnis von WriteField.</summary>
    WriteResult: TAtlasTrackerWriteResult;
    /// <summary>Kennung nach dem Schreiben; '' = unverändert.</summary>
    NewKey: string;
    /// <summary>Aufrufe, deren Text so beginnt, enden mit einer Ausnahme; '' = keiner.</summary>
    RaisesOn: string;
    /// <summary>Aufrufe in ihrer Reihenfolge, jeder mit „|“ am Ende.</summary>
    Calls: string;
    /// <summary>Tracker, der alles richtig beantwortet.</summary>
    constructor Create;
    /// <inheritdoc/>
    function ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
      out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
      const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function WriteField(const ACall: TAtlasTrackerCall; const AKey: string; const AChange: TAtlasIssueFieldChange;
      out ANewKey: string): TAtlasTrackerWriteResult;
    /// <inheritdoc/>
    function Users(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
      out AUsers: TArray<TAtlasTrackerUser>; out AError: TAtlasCiFetchError): Boolean;
    /// <summary>Werte des Felds AFieldId beim Tracker setzen: je Buchstabe von ALetters einer.</summary>
    procedure Put(const AFieldId, ALetters: string);
    /// <summary>Aufruf AText notieren; passt er zu RaisesOn, danach eine Ausnahme.</summary>
    procedure Note(const AText: string);
  end;

  /// <summary>Feldleiste, die sich merkt, was sie zeigen soll.</summary>
  TFakeFieldsView = class(TInterfacedObject, IAtlasIssueFieldsView)
  private
    /// <summary>Wünsche an die Steuerung.</summary>
    FEvents: TAtlasIssueFieldsEvents;
  public
    /// <summary>Gezeigte Zeilen; leer mit Hinweis.</summary>
    Rows: TArray<TAtlasIssueFieldRow>;
    /// <summary>Hinweis statt der Zeilen.</summary>
    Hint: string;
    /// <summary>Zuletzt gezeigte Auswahl.</summary>
    Prompt: TAtlasIssueFieldPrompt;
    /// <summary>Wie oft ShowPrompt kam.</summary>
    Prompts: Integer;
    /// <summary>Wie oft ClosePrompt kam.</summary>
    Closed: Integer;
    /// <summary>Wie oft irgendetwas gezeigt wurde.</summary>
    Shown: Integer;
    /// <inheritdoc/>
    procedure ShowRows(const ARows: TArray<TAtlasIssueFieldRow>);
    /// <inheritdoc/>
    procedure ShowNote(const AText: string);
    /// <inheritdoc/>
    procedure ShowPrompt(const APrompt: TAtlasIssueFieldPrompt);
    /// <inheritdoc/>
    procedure ClosePrompt;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueFieldsEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueFieldsEvents);
  end;

  /// <summary>Fenster „Atlas-Issue“ mit Feldleiste und Schaltern; der Rest ist leer.</summary>
  TFakeFieldsWindow = class(TInterfacedObject, IAtlasIssueView)
  private
    /// <summary>Feldleiste; nil ohne.</summary>
    FFields: IAtlasIssueFieldsView;
    /// <summary>Gesetzte Schalter.</summary>
    FFlags: TAtlasIssueFlags;
  public
    /// <summary>Fenster mit der Feldleiste AFields.</summary>
    constructor Create(const AFields: IAtlasIssueFieldsView);
    /// <inheritdoc/>
    procedure ShowEmpty;
    /// <inheritdoc/>
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
      ACommentsOff: Boolean);
    /// <inheritdoc/>
    procedure SetAnchor(AAnchor: TDateTime);
    /// <inheritdoc/>
    procedure ShowError(const AText: string; AFix: TAtlasIssueFix);
    /// <inheritdoc/>
    procedure ShowNotice(const AText: string);
    /// <inheritdoc/>
    function SetImage(const AUrl: string; const AData: TBytes): Boolean;
    /// <inheritdoc/>
    procedure SetHistory(ACanBack, ACanForward: Boolean);
    /// <inheritdoc/>
    procedure ShowSummary(const AShown: TAtlasIssueSummaryShown);
    /// <inheritdoc/>
    procedure CommentDone(const AError: string);
    /// <inheritdoc/>
    procedure AddCommentDraft(const ADraft: string);
    /// <inheritdoc/>
    procedure BindComment(const AAssist: IAtlasCommentAssist);
    /// <inheritdoc/>
    procedure ReplaceDescription(const AText: string);
    /// <inheritdoc/>
    function Parts: TAtlasIssueViewParts;
    /// <inheritdoc/>
    procedure SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
    /// <inheritdoc/>
    procedure SetRules(const ARules: IAtlasIssueViewRules);
    /// <inheritdoc/>
    function StatusText: string;
    /// <inheritdoc/>
    function ActiveTab: TAtlasIssueTab;
    /// <inheritdoc/>
    procedure SelectTab(ATab: TAtlasIssueTab);
    /// <inheritdoc/>
    function GetState: TAtlasIssueViewState;
    /// <inheritdoc/>
    function GetFlags: TAtlasIssueFlags;
    /// <inheritdoc/>
    function GetEvents: TAtlasIssueViewEvents;
    /// <inheritdoc/>
    procedure SetEvents(const AEvents: TAtlasIssueViewEvents);
  end;

  TAtlasIssueFieldsBench = class;

  /// <summary>Zugang ohne Netz, der Abbrüche zählt; er kennt nur die Frage nach dem eigenen Anmeldenamen.</summary>
  TFakeFieldsTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiCancel)
  private
    /// <summary>Prüfstand, der zählt.</summary>
    FBench: TAtlasIssueFieldsBench;
  public
    /// <summary>Zugang, der bei ABench zählt.</summary>
    constructor Create(ABench: TAtlasIssueFieldsBench);
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    procedure Cancel;
  end;

  /// <summary>Steuerung der Feldleiste mit allem, was sie von außen braucht.</summary>
  TAtlasIssueFieldsBench = class
  private type
    /// <summary>Wartender Hintergrundlauf.</summary>
    TRun = record
      /// <summary>Arbeit im Hintergrund.</summary>
      Work: TProc;
      /// <summary>Danach im Hauptthread.</summary>
      Done: TProc;
    end;
  private
    /// <summary>Quelle der Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Hält Tracker, Leiste, Fenster und Steuerung am Leben.</summary>
    FKeep: TArray<IInterface>;
    /// <summary>Wartende Läufe.</summary>
    FRuns: TArray<TRun>;
    /// <summary>AObject bis zum Ende des Prüfstands am Leben halten.</summary>
    procedure KeepAlive(const AObject: IInterface);
    /// <summary>Tracker anlegen, der alles richtig beantwortet.</summary>
    procedure NewTracker;
    /// <summary>Verbindungen der Steuerung zu diesem Prüfstand.</summary>
    function Hooks: TAtlasIssueFieldsHooks;
    /// <summary>Anbieter und Zugang, wie WithFields, WithPeople und WithToken sie zulassen.</summary>
    function Source: TAtlasIssueFieldsSource;
    /// <summary>AWork und ADone in die Warteschlange; False, wenn Refuses gesetzt ist.</summary>
    function Enqueue(const AWork, ADone: TProc): Boolean;
    /// <summary>Dialoge in AHooks eintragen.</summary>
    procedure AddDialogs(var AHooks: TAtlasIssueFieldsHooks);
    /// <summary>Dialog mit der Überschrift ACaption: notieren und DuringDialog ausführen.</summary>
    procedure OpenDialog(const ACaption: string);
  public
    /// <summary>Nachgestellter Tracker.</summary>
    Tracker: TFakeFieldsTracker;
    /// <summary>Feldleiste im Fenster.</summary>
    View: TFakeFieldsView;
    /// <summary>Fenster „Atlas-Issue“; nil = gibt es nicht.</summary>
    Window: IAtlasIssueView;
    /// <summary>Prüfling.</summary>
    Fields: TAtlasIdeIssueFields;
    /// <summary>Der Anbieter kann Felder.</summary>
    WithFields: Boolean;
    /// <summary>Der Anbieter kann Personen suchen.</summary>
    WithPeople: Boolean;
    /// <summary>Es gibt ein Token.</summary>
    WithToken: Boolean;
    /// <summary>Es gibt Dialoge; gilt ab Restart.</summary>
    WithDialogs: Boolean;
    /// <summary>Es gibt „Issue neu laden“; gilt ab Restart.</summary>
    WithReload: Boolean;
    /// <summary>Der Hintergrund nimmt nichts an.</summary>
    Refuses: Boolean;
    /// <summary>Eigener Anmeldename; '' = noch unbekannt.</summary>
    Me: string;
    /// <summary>Antwort des Trackers auf die Frage danach; '' = kein Netz.</summary>
    LoginAnswer: string;
    /// <summary>Feld (ID), das von außen gesperrt ist; '' = keins.</summary>
    LockedId: string;
    /// <summary>Antwort auf jede Rückfrage und auf „Kommentar senden“.</summary>
    Agrees: Boolean;
    /// <summary>Eingegebener Kommentar.</summary>
    Comment: string;
    /// <summary>Text, der im letzten Kommentardialog schon stand.</summary>
    Offered: string;
    /// <summary>Was geschieht, während ein Dialog offen ist; nil = nichts.</summary>
    DuringDialog: TProc;
    /// <summary>Gezeigte Dialoge, jeder mit „|“ am Ende.</summary>
    Dialogs: string;
    /// <summary>Kennungen, die neu geladen werden sollen, jede mit „|“ am Ende.</summary>
    Reloads: string;
    /// <summary>Abgebrochene Abfragen.</summary>
    Cancels: Integer;
    /// <summary>Ausnahmen, die der Hintergrund gefangen hat.</summary>
    Failures: Integer;
    /// <summary>Jetzt (UTC).</summary>
    Now: TDateTime;
    /// <summary>Ordner des Zwischenspeichers unter Temp.</summary>
    Folder: string;
    /// <summary>Steuerung am offenen Fenster, deutsche Texte, Vorgaben der Einstellungen.</summary>
    constructor Create;
    /// <summary>Stellt Sprache und Einstellungen wieder her und löscht den Ordner.</summary>
    destructor Destroy; override;
    /// <summary>Einstellungen: Feldleiste an oder aus, ausgeblendete Felder.</summary>
    procedure UseSettings(AFields: Boolean; const AHidden: string);
    /// <summary>Neue Steuerung am Fenster, wie nach einem Neustart der IDE; der Zwischenspeicher bleibt.</summary>
    procedure Restart;
    /// <summary>Neues Fenster mit leerer Leiste.</summary>
    procedure NewWindow;
    /// <summary>Issue AKey wählen; seine Felder liest erst Load.</summary>
    procedure Select(const AKey: string);
    /// <summary>Issue AKey wählen und seine Felder lesen.</summary>
    procedure Show(const AKey: string);
    /// <summary>Alle wartenden Läufe ausführen, auch die dabei entstehenden.</summary>
    procedure RunAll;
    /// <summary>Den wartenden Lauf AIndex ausführen und melden.</summary>
    procedure RunAt(AIndex: Integer);
    /// <summary>Zahl der wartenden Läufe.</summary>
    function Pending: Integer;
    /// <summary>Gezeigte Zeile des Felds AFieldId.</summary>
    function Row(const AFieldId: string): TAtlasIssueFieldRow;
    /// <summary>Feld AFieldId anklicken.</summary>
    procedure Click(const AFieldId: string);
    /// <summary>AText in die Personensuche eingeben.</summary>
    procedure Search(const AText: string);
    /// <summary>Mit den Kennungen AIds (mit Komma) auf die Auswahl zum Feld AFieldId antworten.</summary>
    procedure Choose(const AFieldId, AIds: string);
    /// <summary>Wie Choose, mit „Mit Kommentar …“.</summary>
    procedure ChooseWithComment(const AFieldId, AIds: string);
    /// <summary>AText als Eingabe zum Feld AFieldId abschicken.</summary>
    procedure Submit(const AFieldId, AText: string);
    /// <summary>Person ohne ID mit dem Anmeldenamen ALogin.</summary>
    function Person(const ALogin: string): TAtlasIssueFieldValue;
    /// <summary>Kennungen der gezeigten Einträge mit Komma, gewählte mit Stern; „Leer“ als Strich.</summary>
    function Items: string;
  end;

/// <summary>Je Buchstabe von AText ein Wert mit dieser ID.</summary>
function Letters(const AText: string): TArray<TAtlasIssueFieldValue>;

implementation

uses
  System.IOUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.Files,
  Atlas.IDE.Tracker.Issues.Providers.LocalFiles;

function Letters(const AText: string): TArray<TAtlasIssueFieldValue>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AText));
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := TAtlasIssueFieldValue.Create(AText.Substring(mIndex, 1), AText.Substring(mIndex, 1));
  end;
end;

/// <summary>Feld AId der Art AKind; sein Name ist die ID, es darf leer sein.</summary>
function Field(const AId: string; AKind: TAtlasIssueFieldType; AMulti: Boolean;
  const AValues: string): TAtlasIssueField;
begin
  Result := Default(TAtlasIssueField);
  Result.Id := AId;
  Result.Name := AId;
  Result.Kind := AKind;
  Result.Multi := AMulti;
  Result.CanBeEmpty := True;
  Result.Values := Letters(AValues);
end;

/// <summary>Blatt mit allen Feldern des Prüfstands.</summary>
function BenchSheet: TAtlasIssueFieldSheet;
begin
  Result := Default(TAtlasIssueFieldSheet);
  Result.ProjectId := '0-1';
  Result.Project := 'ATL';
  Result.Fields := [Field(cPrio, TAtlasIssueFieldType.Choice, False, 'H'),
    Field(cLabels, TAtlasIssueFieldType.Choice, True, 'AB'),
    Field(cVersions, TAtlasIssueFieldType.Choice, True, ''),
    Field(cOwner, TAtlasIssueFieldType.User, False, ''),
    Field(cWatchers, TAtlasIssueFieldType.User, True, ''),
    Field(cPoints, TAtlasIssueFieldType.Whole, False, ''),
    Field(cState, TAtlasIssueFieldType.StateMachine, False, 'O'),
    Field(TAtlasIssueFieldIds.cProject, TAtlasIssueFieldType.Project, False, 'P')];
  Result.Fields[0].ProjectFieldId := '92-1';
  Result.Fields[5].Raw := '12';
  Result.Fields[6].Events := [TAtlasTrackerTransition.Create('fertig', 'Fertigstellen')];
end;

/// <summary>Werte einer Änderung als Text: Kennungen, Übergang oder Eingabe, dahinter der Kommentar.</summary>
function ChangeText(const AChange: TAtlasIssueFieldChange): string;
var
  mValue: TAtlasIssueFieldValue;
begin
  Result := AChange.Field.Id + '=' + AChange.Raw + AChange.Event.Id;
  for mValue in AChange.Values do
  begin
    if mValue.Id <> '' then
    begin
      Result := Result + mValue.Id;
    end
    else
    begin
      Result := Result + '@' + mValue.Login;
    end;
  end;
  if AChange.Comment <> '' then
  begin
    Result := Result + ' „' + AChange.Comment + '“';
  end;
end;

{ TFakeFieldsTracker }

constructor TFakeFieldsTracker.Create;
begin
  inherited Create;
  Sheet := BenchSheet;
  ReadResult := TAtlasTrackerWriteResult.Ok;
  ChoicesResult := TAtlasTrackerWriteResult.Ok;
  WriteResult := TAtlasTrackerWriteResult.Ok;
end;

procedure TFakeFieldsTracker.Note(const AText: string);
begin
  Calls := Calls + AText + '|';
  if (RaisesOn <> '') and AText.StartsWith(RaisesOn) then
  begin
    raise EInvalidOpException.Create('Abbruch');
  end;
end;

procedure TFakeFieldsTracker.Put(const AFieldId, ALetters: string);
var
  mIndex: Integer;
begin
  // Eigene Kopie: Die Steuerung hält das zuletzt gelesene Blatt.
  Sheet.Fields := Copy(Sheet.Fields);
  for mIndex := 0 to High(Sheet.Fields) do
  begin
    if Sheet.Fields[mIndex].Id = AFieldId then
    begin
      Sheet.Fields[mIndex].Values := Letters(ALetters);
    end;
  end;
end;

function TFakeFieldsTracker.ReadFields(const ACall: TAtlasTrackerCall; const AKey: string;
  out ASheet: TAtlasIssueFieldSheet): TAtlasTrackerWriteResult;
begin
  ASheet := Default(TAtlasIssueFieldSheet);
  Note('lesen ' + AKey);
  Result := ReadResult;
  if Result.Succeeded then
  begin
    ASheet := Sheet;
    if ASheet.Key = '' then
    begin
      ASheet.Key := AKey;
    end;
  end;
end;

function TFakeFieldsTracker.ReadChoices(const ACall: TAtlasTrackerCall; const ASheet: TAtlasIssueFieldSheet;
  const AField: TAtlasIssueField; out AValues: TArray<TAtlasIssueFieldValue>): TAtlasTrackerWriteResult;
begin
  AValues := nil;
  Note('Werte ' + AField.Id);
  Result := ChoicesResult;
  if Result.Succeeded then
  begin
    AValues := Choices;
  end;
end;

function TFakeFieldsTracker.WriteField(const ACall: TAtlasTrackerCall; const AKey: string;
  const AChange: TAtlasIssueFieldChange; out ANewKey: string): TAtlasTrackerWriteResult;
var
  mKey: string;
begin
  // Wie ein Anbieter: erst den out-Parameter setzen, dann die Kennung benutzen.
  ANewKey := NewKey;
  mKey := AKey;
  Note('schreiben ' + mKey + ' ' + ChangeText(AChange));
  if ANewKey = '' then
  begin
    ANewKey := mKey;
  end;
  Result := WriteResult;
end;

function TFakeFieldsTracker.Users(const ACall: TAtlasTrackerCall; const AText: string; AMax: Integer;
  out AUsers: TArray<TAtlasTrackerUser>; out AError: TAtlasCiFetchError): Boolean;
begin
  AUsers := nil;
  AError := PeopleError;
  Note('suchen ' + AText);
  Result := PeopleError = TAtlasCiFetchError.None;
  if Result then
  begin
    AUsers := People;
  end;
end;

{ TFakeFieldsView }

procedure TFakeFieldsView.ShowRows(const ARows: TArray<TAtlasIssueFieldRow>);
begin
  Inc(Shown);
  Rows := ARows;
  Hint := '';
end;

procedure TFakeFieldsView.ShowNote(const AText: string);
begin
  Inc(Shown);
  Rows := nil;
  Hint := AText;
end;

procedure TFakeFieldsView.ShowPrompt(const APrompt: TAtlasIssueFieldPrompt);
begin
  Inc(Shown);
  Inc(Prompts);
  Prompt := APrompt;
end;

procedure TFakeFieldsView.ClosePrompt;
begin
  Inc(Closed);
end;

function TFakeFieldsView.GetEvents: TAtlasIssueFieldsEvents;
begin
  Result := FEvents;
end;

procedure TFakeFieldsView.SetEvents(const AEvents: TAtlasIssueFieldsEvents);
begin
  FEvents := AEvents;
end;

{ TFakeFieldsWindow }

constructor TFakeFieldsWindow.Create(const AFields: IAtlasIssueFieldsView);
begin
  inherited Create;
  FFields := AFields;
end;

procedure TFakeFieldsWindow.ShowEmpty;
begin
end;

procedure TFakeFieldsWindow.ShowDetails(const ADetails: TAtlasTrackerDetails; ANow: TDateTime; const AStale: string;
  ACommentsOff: Boolean);
begin
end;

procedure TFakeFieldsWindow.SetAnchor(AAnchor: TDateTime);
begin
end;

procedure TFakeFieldsWindow.ShowError(const AText: string; AFix: TAtlasIssueFix);
begin
end;

procedure TFakeFieldsWindow.ShowNotice(const AText: string);
begin
end;

function TFakeFieldsWindow.SetImage(const AUrl: string; const AData: TBytes): Boolean;
begin
  Result := False;
end;

procedure TFakeFieldsWindow.SetHistory(ACanBack, ACanForward: Boolean);
begin
end;

procedure TFakeFieldsWindow.ShowSummary(const AShown: TAtlasIssueSummaryShown);
begin
end;

procedure TFakeFieldsWindow.CommentDone(const AError: string);
begin
end;

procedure TFakeFieldsWindow.AddCommentDraft(const ADraft: string);
begin
end;

procedure TFakeFieldsWindow.BindComment(const AAssist: IAtlasCommentAssist);
begin
end;

procedure TFakeFieldsWindow.ReplaceDescription(const AText: string);
begin
end;

function TFakeFieldsWindow.Parts: TAtlasIssueViewParts;
begin
  Result := Default(TAtlasIssueViewParts);
  Result.Fields := FFields;
end;

procedure TFakeFieldsWindow.SetFlag(AFlag: TAtlasIssueFlag; AValue: Boolean);
begin
  Exclude(FFlags, AFlag);
  if AValue then
  begin
    Include(FFlags, AFlag);
  end;
end;

procedure TFakeFieldsWindow.SetRules(const ARules: IAtlasIssueViewRules);
begin
end;

function TFakeFieldsWindow.StatusText: string;
begin
  Result := '';
end;

function TFakeFieldsWindow.ActiveTab: TAtlasIssueTab;
begin
  Result := TAtlasIssueTab.Details;
end;

procedure TFakeFieldsWindow.SelectTab(ATab: TAtlasIssueTab);
begin
end;

function TFakeFieldsWindow.GetState: TAtlasIssueViewState;
begin
  Result := Default(TAtlasIssueViewState);
end;

function TFakeFieldsWindow.GetFlags: TAtlasIssueFlags;
begin
  Result := FFlags;
end;

function TFakeFieldsWindow.GetEvents: TAtlasIssueViewEvents;
begin
  Result := Default(TAtlasIssueViewEvents);
end;

procedure TFakeFieldsWindow.SetEvents(const AEvents: TAtlasIssueViewEvents);
begin
end;

{ TFakeFieldsTransport }

constructor TFakeFieldsTransport.Create(ABench: TAtlasIssueFieldsBench);
begin
  inherited Create;
  FBench := ABench;
end;

function TFakeFieldsTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.Network;
  Result := (FBench.LoginAnswer <> '') and (AUrl = cLoginUrl);
  if Result then
  begin
    AStatus := TAtlasHttpStatus.cOk;
    AText := FBench.LoginAnswer;
    AError := TAtlasCiFetchError.None;
  end;
end;

procedure TFakeFieldsTransport.Cancel;
begin
  Inc(FBench.Cancels);
end;

{ TAtlasIssueFieldsBench }

constructor TAtlasIssueFieldsBench.Create;
begin
  inherited Create;
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  UseSettings(True, '');
  Folder := TPath.Combine(TPath.GetTempPath, 'AtlasIssueFields-' + TGUID.NewGuid.ToString);
  WithFields := True;
  WithPeople := True;
  WithToken := True;
  WithDialogs := True;
  WithReload := True;
  Agrees := True;
  Now := 46323.5;
  NewTracker;
  NewWindow;
  Restart;
end;

destructor TAtlasIssueFieldsBench.Destroy;
begin
  FRuns := nil;
  DuringDialog := nil;
  Window := nil;
  FKeep := nil;
  if TDirectory.Exists(Folder) then
  begin
    TDirectory.Delete(Folder, True);
  end;
  TAtlasSettings.Use(FSettings);
  TAtlasStrings.Language := FLanguage;
  inherited;
end;

procedure TAtlasIssueFieldsBench.UseSettings(AFields: Boolean; const AHidden: string);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesPreviewFields := AFields;
  mSettings.IssuesPreviewHiddenFields := AHidden;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIssueFieldsBench.KeepAlive(const AObject: IInterface);
begin
  FKeep := FKeep + [AObject];
end;

procedure TAtlasIssueFieldsBench.NewTracker;
var
  mTracker: TFakeFieldsTracker;
begin
  mTracker := TFakeFieldsTracker.Create;
  KeepAlive(mTracker);
  Tracker := mTracker;
end;

procedure TAtlasIssueFieldsBench.NewWindow;
begin
  View := TFakeFieldsView.Create;
  KeepAlive(View);
  Window := TFakeFieldsWindow.Create(View);
end;

procedure TAtlasIssueFieldsBench.Restart;
var
  mFiles: IAtlasTrackerFiles;
begin
  mFiles := TAtlasTrackerLocalFiles.Create;
  Fields := TAtlasIdeIssueFields.Create(Hooks, Folder, mFiles);
  KeepAlive(Fields);
  Fields.Wire(Window);
end;

procedure TAtlasIssueFieldsBench.OpenDialog(const ACaption: string);
begin
  Dialogs := Dialogs + ACaption + '|';
  if Assigned(DuringDialog) then
  begin
    DuringDialog();
  end;
end;

function TAtlasIssueFieldsBench.Source: TAtlasIssueFieldsSource;
begin
  Result := Default(TAtlasIssueFieldsSource);
  if WithFields then
  begin
    Result.Fields := Tracker;
  end;
  if WithPeople then
  begin
    Result.People := Tracker;
  end;
  if WithToken then
  begin
    Result.Transport := TFakeFieldsTransport.Create(Self);
  end;
  Result.LoginUrl := cLoginUrl;
end;

function TAtlasIssueFieldsBench.Enqueue(const AWork, ADone: TProc): Boolean;
var
  mRun: TRun;
begin
  Result := not Refuses;
  if Result then
  begin
    mRun.Work := AWork;
    mRun.Done := ADone;
    FRuns := FRuns + [mRun];
  end;
end;

procedure TAtlasIssueFieldsBench.AddDialogs(var AHooks: TAtlasIssueFieldsHooks);
begin
  AHooks.AskComment :=
    function(const ACaption: string; var AText: string): Boolean
    begin
      Offered := AText;
      OpenDialog(ACaption);
      AText := Comment;
      Result := Agrees;
    end;
  AHooks.Confirm :=
    function(AText: string): Boolean
    begin
      OpenDialog(AText);
      Result := Agrees;
    end;
end;

function TAtlasIssueFieldsBench.Hooks: TAtlasIssueFieldsHooks;
begin
  Result := Default(TAtlasIssueFieldsHooks);
  Result.View :=
    function: IAtlasIssueView
    begin
      Result := Window;
    end;
  Result.Connect :=
    function(const ATarget: TAtlasTrackerTarget): TAtlasIssueFieldsSource
    begin
      Result := Source;
    end;
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := Enqueue(AWork, ADone);
    end;
  Result.Now :=
    function: TDateTime
    begin
      Result := Now;
    end;
  Result.LockReason :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string; const AField: TAtlasIssueField): string
    begin
      Result := '';
      if AField.Id = LockedId then
      begin
        Result := 'Kein Recht an ' + AKey;
      end;
    end;
  Result.Me :=
    function(const ATarget: TAtlasTrackerTarget): string
    begin
      Result := Me;
    end;
  Result.KeepMe :=
    procedure(const ATarget: TAtlasTrackerTarget; const ALogin: string)
    begin
      Me := ALogin;
    end;
  if WithDialogs then
  begin
    AddDialogs(Result);
  end;
  if WithReload then
  begin
    Result.Reload :=
      procedure(AEntry: TAtlasIssueHistoryEntry)
      begin
        Reloads := Reloads + AEntry.Key + '|';
      end;
  end;
end;

procedure TAtlasIssueFieldsBench.Select(const AKey: string);
begin
  Fields.Select(TAtlasTrackerTarget.Create('youtrack', 'https://beispiel.youtrack.cloud', 'ATL', ''), AKey);
end;

procedure TAtlasIssueFieldsBench.Show(const AKey: string);
begin
  Select(AKey);
  Fields.Load;
  RunAll;
end;

procedure TAtlasIssueFieldsBench.RunAt(AIndex: Integer);
var
  mRun: TRun;
begin
  mRun := FRuns[AIndex];
  Delete(FRuns, AIndex, 1);
  try
    mRun.Work();
  except
    // Wie der Hintergrund des Trackers: Ausnahme fangen, das Ende läuft trotzdem.
    on EInvalidOpException do
    begin
      Inc(Failures);
    end;
  end;
  mRun.Done();
end;

procedure TAtlasIssueFieldsBench.RunAll;
begin
  while Pending > 0 do
  begin
    RunAt(0);
  end;
end;

function TAtlasIssueFieldsBench.Pending: Integer;
begin
  Result := Length(FRuns);
end;

function TAtlasIssueFieldsBench.Row(const AFieldId: string): TAtlasIssueFieldRow;
var
  mRow: TAtlasIssueFieldRow;
begin
  Result := Default(TAtlasIssueFieldRow);
  for mRow in View.Rows do
  begin
    if mRow.Id = AFieldId then
    begin
      Result := mRow;
    end;
  end;
end;

procedure TAtlasIssueFieldsBench.Click(const AFieldId: string);
var
  mEvents: TAtlasIssueFieldsEvents;
begin
  mEvents := View.GetEvents;
  mEvents.Open(AFieldId);
end;

procedure TAtlasIssueFieldsBench.Search(const AText: string);
var
  mEvents: TAtlasIssueFieldsEvents;
begin
  mEvents := View.GetEvents;
  mEvents.Search(AText);
end;

/// <summary>Antwort AAnswer an die Steuerung hinter AView.</summary>
procedure SendAnswer(AView: TFakeFieldsView; const AAnswer: TAtlasIssueFieldAnswer);
var
  mEvents: TAtlasIssueFieldsEvents;
begin
  mEvents := AView.GetEvents;
  mEvents.Answer(AAnswer);
end;

/// <summary>Antwort mit den Kennungen AIds (mit Komma) auf das Feld AFieldId; '' = der leere Eintrag.</summary>
function ChoiceOf(const AFieldId, AIds: string): TAtlasIssueFieldAnswer;
begin
  Result := Default(TAtlasIssueFieldAnswer);
  Result.FieldId := AFieldId;
  Result.Ids := TArray<string>.Create('');
  if AIds <> '' then
  begin
    Result.Ids := AIds.Split([',']);
  end;
end;

procedure TAtlasIssueFieldsBench.Choose(const AFieldId, AIds: string);
begin
  SendAnswer(View, ChoiceOf(AFieldId, AIds));
end;

procedure TAtlasIssueFieldsBench.ChooseWithComment(const AFieldId, AIds: string);
var
  mAnswer: TAtlasIssueFieldAnswer;
begin
  mAnswer := ChoiceOf(AFieldId, AIds);
  mAnswer.WithComment := True;
  SendAnswer(View, mAnswer);
end;

procedure TAtlasIssueFieldsBench.Submit(const AFieldId, AText: string);
var
  mAnswer: TAtlasIssueFieldAnswer;
begin
  mAnswer := Default(TAtlasIssueFieldAnswer);
  mAnswer.FieldId := AFieldId;
  mAnswer.Text := AText;
  SendAnswer(View, mAnswer);
end;

function TAtlasIssueFieldsBench.Person(const ALogin: string): TAtlasIssueFieldValue;
begin
  Result := TAtlasIssueFieldValue.Person('', ALogin, ALogin);
end;

function TAtlasIssueFieldsBench.Items: string;
var
  mItem: TAtlasIssueFieldItem;
begin
  Result := '';
  for mItem in View.Prompt.Items do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    if mItem.Id = '' then
    begin
      Result := Result + '-';
    end;
    Result := Result + mItem.Id;
    if mItem.Checked then
    begin
      Result := Result + '*';
    end;
  end;
end;

end.
