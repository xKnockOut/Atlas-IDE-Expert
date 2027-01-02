unit Atlas.IDE.Tracker.Issues.Internals.IssueQueries.Tests;

// Abfragen des Trackers für eigene Kacheln (#3807) ohne IDE: gesendete Anfrage, Rückrufe, Verwerfen und Abmelden des
// Trackers mit einer Sitzung, die Hintergrund und Netz nachstellt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueries,
  Atlas.IDE.Tracker.Issues.Internals.IssueQueryPlan;

type
  /// <summary>Nachgestellte Sitzung, wie der Test sie bedient.</summary>
  IFakeQuerySource = interface(IAtlasIssueQuerySource)
    ['{6A2F9C70-8E14-4D3B-A5C6-91D7E0B3F428}']
    /// <summary>Einstellungen und Tracker des Projekts.</summary>
    procedure TakeBook(const ABook: TAtlasIssueQueryBook);
    /// <summary>Netz: Antwort AStatus mit AText auf jede Anfrage.</summary>
    procedure Answer(AStatus: Integer; const AText: string);
    /// <summary>Gespeicherte Suchen des Trackers: AText auf die Frage nach ihnen, Benutzer ist "max".</summary>
    procedure AnswerSaved(const AText: string);
    /// <summary>Kein Token für den Tracker.</summary>
    procedure ForgetToken;
    /// <summary>Das Netz scheitert mit einer Ausnahme.</summary>
    procedure Crash;
    /// <summary>Gesendete Adressen.</summary>
    function Sent: TArray<string>;
    /// <summary>Was geschah, in der Reihenfolge: "abort", "stop", "show:Projekt:Kennung".</summary>
    function Log: string;
    /// <summary>Laufende Arbeit ausführen und ihr Ende melden; False, wenn keine läuft.</summary>
    function Finish: Boolean;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerIssueQueriesTests = class
  private
    FSaved: TAtlasLanguage;
    FSource: IFakeQuerySource;
    /// <summary>Prüfling; FKeep hält ihn.</summary>
    FQueries: TAtlasTrackerIssueQueries;
    FKeep: IInterface;
    /// <summary>Antworten in der Reihenfolge ihrer Ankunft: "Ausgang:Kennung der ersten Zeile".</summary>
    FAnswers: string;
    /// <summary>Letzte Antwort.</summary>
    FLast: TAtlasIssueQueryResult;
    /// <summary>Anfrage nach der Abfrage AName beim Tracker des Projekts stellen.</summary>
    function Load(const AName: string): Integer;
    /// <summary>Anfrage nach der gespeicherten Suche AId über AConnection stellen.</summary>
    function LoadSearch(const AConnection, AId: string): Integer;
    /// <summary>Gespeicherte Suchen von AConnection holen; sie landen in FAnswers als "Kennung Name Besitzer;".
    /// </summary>
    function ListSearches(const AConnection: string): Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsConnectionsAndQueries;
    /// <summary>Dieselbe Adresse wie „Testen“ und „Meine Issues“ mit Projekt und Abfrage.</summary>
    [Test]
    procedure LoadSendsTheQueryOfMyIssues;
    [Test]
    procedure AnswerComesAfterTheReturn;
    [Test]
    procedure MissingQueryAnswersAfterTheReturn;
    [Test]
    procedure NoTokenMeansNoRequest;
    [Test]
    procedure UnknownProviderIsNotConfigured;
    [Test]
    procedure GitHubWithoutRepositoryIsNotAsked;
    /// <summary>Kennzeichen des Ziels ohne Netz und ohne Token.</summary>
    [Test]
    procedure FingerprintAsksNobody;
    [Test]
    procedure OneRequestAtATime;
    /// <summary>Projekt gewechselt, während die Anfrage wartet: Sie fragt weiter beim alten.</summary>
    [Test]
    procedure WaitingRequestKeepsItsTracker;
    [Test]
    procedure CancelAbortsAndDropsTheAnswer;
    /// <summary>Der Rückruf gehört einem anderen Modul: Ist es entladen, darf nichts mehr ihn halten, auch nicht die
    /// Arbeit, die noch läuft.</summary>
    [Test]
    procedure CancelReleasesTheCallbackBeforeTheWorkEnds;
    [Test]
    procedure CancelOfAWaitingRequestSendsNothing;
    /// <summary>Tracker abgemeldet, während eine Abfrage läuft und eine wartet.</summary>
    [Test]
    procedure DetachDropsRunningAndWaiting;
    [Test]
    procedure DetachedAnswersEmpty;
    [Test]
    procedure BrokenTransportIsAnError;
    [Test]
    procedure OpenShowsTheIssueAtItsTracker;
    /// <summary>Alte Treffer einer gelöschten Abfrage lassen sich noch öffnen.</summary>
    [Test]
    procedure OpenWorksWithoutTheQuery;
    [Test]
    procedure OpenNeedsATracker;
    [Test]
    procedure ListsSavedSearches;
    /// <summary>GitHub kennt keine, ohne Verbindung und ohne Token gibt es nichts zu fragen.</summary>
    [Test]
    procedure NothingToAskForSavedSearches;
    [Test]
    procedure UnreadableSavedSearchesAreNone;
    [Test]
    procedure CancelDropsSavedSearches;
    /// <summary>Die Abfrage kommt bei jedem Laden vom Tracker.</summary>
    [Test]
    procedure SavedSearchSendsItsQuery;
    [Test]
    procedure MissingSavedSearchIsNotFound;
    [Test]
    procedure SavedSearchNeedsATrackerWithThem;
    [Test]
    procedure RejectedTokenWhileReadingSavedSearches;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Connections;

const
  cProject = 'C:\Proj\Demo.dproj';
  cSearches = '[{"id":"9-2","name":"Team","query":"Type: Task","owner":{"login":"anna"}},' +
    '{"id":"9-1","name":"Bugs 2.6","query":"Type: Bug","owner":{"login":"max"}},' +
    '{"id":"9-3","name":"Alt","query":"#Resolved"}]';

type
  /// <summary>Netz mit fester Antwort, das sich abbrechen lässt.</summary>
  TCancelTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiCancel)
  private
    FStatus: Integer;
    FText: string;
    FSaved: string;
    FCancelled: Boolean;
    FOnSend: TProc<string>;
    FOnCancel: TProc;
  public
    constructor Create(AStatus: Integer; const AText, ASaved: string; const AOnSend: TProc<string>;
      const AOnCancel: TProc);
    { IAtlasCiTransport }
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    { IAtlasCiCancel }
    procedure Cancel;
  end;

  /// <summary>Sitzung ohne IDE: Die Arbeit wartet, bis der Test Finish ruft.</summary>
  TFakeQuerySource = class(TInterfacedObject, IAtlasIssueQuerySource, IFakeQuerySource)
  private
    FBook: TAtlasIssueQueryBook;
    FStatus: Integer;
    FText: string;
    FSearches: string;
    FNoToken: Boolean;
    FSent: TArray<string>;
    FLog: string;
    FWork: TProc;
    FDone: TProc;
    procedure Note(const AText: string);
    function OnSend: TProc<string>;
    function OnCancel: TProc;
  public
    { IAtlasIssueQuerySource }
    function Book(const AProject: string): TAtlasIssueQueryBook;
    function ProviderOf(const AName: string): IAtlasTrackerProvider;
    function TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    function AccessNumber: Integer;
    function Run(const AWork, ADone: TProc): Boolean;
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
    procedure Stop;
    { IFakeQuerySource }
    procedure TakeBook(const ABook: TAtlasIssueQueryBook);
    procedure Answer(AStatus: Integer; const AText: string);
    procedure AnswerSaved(const AText: string);
    procedure ForgetToken;
    procedure Crash;
    function Sent: TArray<string>;
    function Log: string;
    function Finish: Boolean;
  end;

{ TCancelTransport }

constructor TCancelTransport.Create(AStatus: Integer; const AText, ASaved: string; const AOnSend: TProc<string>;
  const AOnCancel: TProc);
begin
  inherited Create;
  FStatus := AStatus;
  FText := AText;
  FSaved := ASaved;
  FOnSend := AOnSend;
  FOnCancel := AOnCancel;
end;

function TCancelTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  FOnSend(AUrl);
  if FStatus < 0 then
  begin
    raise EInvalidOpException.Create('Netz gescheitert');
  end;
  AStatus := FStatus;
  AText := FText;
  if (FSaved <> '') and AUrl.Contains('/api/savedQueries') then
  begin
    AText := FSaved;
  end
  else if (FSaved <> '') and AUrl.Contains('/api/users/me') then
  begin
    AText := '{"login":"max"}';
  end;
  AError := TAtlasCiFetchError.None;
  Result := not FCancelled;
  if FCancelled then
  begin
    AError := TAtlasCiFetchError.Cancelled;
  end;
end;

procedure TCancelTransport.Cancel;
begin
  FCancelled := True;
  FOnCancel();
end;

{ TFakeQuerySource }

procedure TFakeQuerySource.Note(const AText: string);
begin
  FLog := Trim(FLog + ' ' + AText);
end;

function TFakeQuerySource.OnSend: TProc<string>;
begin
  Result :=
    procedure(AUrl: string)
    begin
      FSent := FSent + [AUrl];
    end;
end;

function TFakeQuerySource.OnCancel: TProc;
begin
  Result :=
    procedure
    begin
      Note('abort');
    end;
end;

function TFakeQuerySource.Book(const AProject: string): TAtlasIssueQueryBook;
begin
  Result := FBook;
  if AProject <> cProject then
  begin
    Result.ProjectTarget := Default(TAtlasTrackerTarget);
    Result.ProjectConnection := '';
  end;
end;

function TFakeQuerySource.ProviderOf(const AName: string): IAtlasTrackerProvider;
begin
  Result := ProviderNamed(AName);
end;

function TFakeQuerySource.TransportOf(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
  IAtlasCiTransport;
begin
  Result := nil;
  if not FNoToken then
  begin
    Result := TCancelTransport.Create(FStatus, FText, FSearches, OnSend(), OnCancel());
  end;
end;

function TFakeQuerySource.AccessNumber: Integer;
begin
  Result := 7;
end;

function TFakeQuerySource.Run(const AWork, ADone: TProc): Boolean;
begin
  Assert.IsFalse(Assigned(FWork), 'Zwei Anfragen zugleich');
  FWork := AWork;
  FDone := ADone;
  Result := True;
end;

procedure TFakeQuerySource.Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  Note('show:' + ATarget.Project + ':' + AKey);
end;

procedure TFakeQuerySource.Stop;
begin
  Note('stop');
end;

procedure TFakeQuerySource.TakeBook(const ABook: TAtlasIssueQueryBook);
begin
  FBook := ABook;
end;

procedure TFakeQuerySource.Answer(AStatus: Integer; const AText: string);
begin
  FStatus := AStatus;
  FText := AText;
end;

procedure TFakeQuerySource.AnswerSaved(const AText: string);
begin
  FSearches := AText;
end;

procedure TFakeQuerySource.ForgetToken;
begin
  FNoToken := True;
end;

procedure TFakeQuerySource.Crash;
begin
  FStatus := -1;
end;

function TFakeQuerySource.Sent: TArray<string>;
begin
  Result := FSent;
end;

function TFakeQuerySource.Log: string;
begin
  Result := FLog;
end;

function TFakeQuerySource.Finish: Boolean;
var
  mWork, mDone: TProc;
begin
  Result := Assigned(FWork);
  if Result then
  begin
    mWork := FWork;
    mDone := FDone;
    FWork := nil;
    FDone := nil;
    mWork();
    mDone();
  end;
end;

/// <summary>Anfrage nach AName über AConnection aus dem Projekt AProject, zwei Treffer.</summary>
function Request(const AConnection, AName, AProject: string): TAtlasIssueQueryRequest;
begin
  Result := Default(TAtlasIssueQueryRequest);
  Result.Query.Name := AName;
  Result.Query.Connection := AConnection;
  Result.Project := AProject;
  Result.MaxItems := 2;
end;

/// <summary>Projekt ATL der Firma (YouTrack), dazu eine GitHub-Verbindung.</summary>
function Settings: TAtlasIssueQueryBook;
begin
  Result := Default(TAtlasIssueQueryBook);
  Result.Connections := TArray<TAtlasTrackerConnection>.Create(
    TAtlasTrackerConnection.Create('Firma', 'youtrack', 'https://yt.local'),
    TAtlasTrackerConnection.Create('Privat', 'github', ''),
    TAtlasTrackerConnection.Create('Alt', 'bugzilla', 'https://bugs.local'));
  Result.Queries := TArray<TAtlasTrackerQuery>.Create(
    TAtlasTrackerQuery.Create('Offen', '#Unresolved', '', ''),
    TAtlasTrackerQuery.Create('Bugs', 'Type: Bug', 'Firma', ''),
    TAtlasTrackerQuery.Create('Pakete', 'label:bug', 'Privat', 'beispiel/atlas'));
  Result.ProjectTarget := TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', '');
  Result.ProjectConnection := 'Firma';
end;

{ TAtlasTrackerIssueQueriesTests }

procedure TAtlasTrackerIssueQueriesTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FAnswers := '';
  FLast := Default(TAtlasIssueQueryResult);
  FSource := TFakeQuerySource.Create;
  FSource.AnswerSaved(cSearches);
  FSource.TakeBook(Settings);
  FSource.Answer(200, Fixture('YouTrack', 'issues.json'));
  FQueries := TAtlasTrackerIssueQueries.Create(FSource);
  FKeep := FQueries as IInterface;
end;

procedure TAtlasTrackerIssueQueriesTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
  FQueries := nil;
  FKeep := nil;
  FSource := nil;
  FAnswers := '';
  FLast := Default(TAtlasIssueQueryResult);
end;

function TAtlasTrackerIssueQueriesTests.Load(const AName: string): Integer;
begin
  Result := FQueries.Load(Request('', AName, cProject),
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
      FLast := AResult;
      FAnswers := FAnswers + GetEnumName(TypeInfo(TAtlasIssueQueryOutcome), Ord(AResult.Outcome)) + ':';
      if Length(AResult.Items) > 0 then
      begin
        FAnswers := FAnswers + AResult.Items[0].Key;
      end;
      FAnswers := FAnswers + ';';
    end);
end;

function TAtlasTrackerIssueQueriesTests.LoadSearch(const AConnection, AId: string): Integer;
var
  mRequest: TAtlasIssueQueryRequest;
begin
  mRequest := Request(AConnection, 'Bugs', cProject);
  mRequest.Query.Kind := TAtlasIssueQueryKind.Saved;
  mRequest.Query.Id := AId;
  Result := FQueries.Load(mRequest,
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
      FLast := AResult;
    end);
end;

function TAtlasTrackerIssueQueriesTests.ListSearches(const AConnection: string): Integer;
begin
  Result := FQueries.LoadSaved(AConnection,
    procedure(const AQueries: TArray<TAtlasIssueQueryRef>)
    var
      mQuery: TAtlasIssueQueryRef;
    begin
      FAnswers := FAnswers + IntToStr(Length(AQueries)) + ':';
      for mQuery in AQueries do
      begin
        Assert.AreEqual(Ord(TAtlasIssueQueryKind.Saved), Ord(mQuery.Kind));
        FAnswers := FAnswers + mQuery.Id + ' ' + mQuery.Name + ' ' + mQuery.Connection + ' ' + mQuery.Owner + ';';
      end;
    end);
end;

procedure TAtlasTrackerIssueQueriesTests.ListsConnectionsAndQueries;
var
  mConnections: TArray<TAtlasIssueQueryConnection>;
begin
  mConnections := FQueries.Connections;
  Assert.AreEqual(3, Integer(Length(mConnections)));
  Assert.AreEqual('YouTrack', mConnections[0].Provider);
  Assert.AreEqual('GitHub', mConnections[1].Provider);
  Assert.AreEqual('bugzilla', mConnections[2].Provider);
  Assert.AreEqual(3, Integer(Length(FQueries.Queries(''))));
  Assert.AreEqual(2, Integer(Length(FQueries.Queries('Firma'))));
end;

procedure TAtlasTrackerIssueQueriesTests.LoadSendsTheQueryOfMyIssues;
var
  mProvider: IAtlasTrackerProvider;
begin
  Load('Bugs');
  FSource.Finish;
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.AreEqual(1, Integer(Length(FSource.Sent)));
  Assert.AreEqual(mProvider.ListUrl(TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', 'ATL', 'Type: Bug'), 51),
    FSource.Sent[0]);
end;

procedure TAtlasTrackerIssueQueriesTests.AnswerComesAfterTheReturn;
begin
  Assert.IsTrue(Load('Bugs') > 0);
  Assert.AreEqual('', FAnswers);
  Assert.IsTrue(FSource.Finish);
  Assert.AreEqual('Loaded:ATL-123;', FAnswers);
  Assert.AreEqual(2, FLast.Total);
  Assert.IsFalse(FSource.Finish);
  Assert.AreEqual('Loaded:ATL-123;', FAnswers);
end;

procedure TAtlasTrackerIssueQueriesTests.MissingQueryAnswersAfterTheReturn;
begin
  Assert.IsTrue(Load('Weg') > 0);
  Assert.AreEqual('', FAnswers);
  FSource.Finish;
  Assert.AreEqual('NotFound:;', FAnswers);
  Assert.AreEqual('the query “Weg” does not exist any more.', FLast.ErrorText);
  Assert.AreEqual(0, Integer(Length(FSource.Sent)));
end;

procedure TAtlasTrackerIssueQueriesTests.NoTokenMeansNoRequest;
begin
  FSource.ForgetToken;
  Load('Bugs');
  Assert.AreEqual('', FAnswers);
  FSource.Finish;
  Assert.AreEqual('Unauthorized:;', FAnswers);
  Assert.AreEqual('no token is stored for the tracker.', FLast.ErrorText);
  Assert.AreEqual(0, Integer(Length(FSource.Sent)));
end;

procedure TAtlasTrackerIssueQueriesTests.UnknownProviderIsNotConfigured;
begin
  FQueries.Load(Request('Alt', 'Offen', cProject),
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
      FLast := AResult;
    end);
  FSource.Finish;
  Assert.AreEqual(Ord(TAtlasIssueQueryOutcome.NotConfigured), Ord(FLast.Outcome));
  Assert.AreEqual('the connection “Alt” is not set up.', FLast.ErrorText);
end;

procedure TAtlasTrackerIssueQueriesTests.GitHubWithoutRepositoryIsNotAsked;
begin
  FQueries.Load(Request('Privat', 'Offen', cProject),
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
      FLast := AResult;
    end);
  FSource.Finish;
  Assert.AreEqual(Ord(TAtlasIssueQueryOutcome.NotConfigured), Ord(FLast.Outcome));
  Assert.IsTrue(FLast.ErrorText.StartsWith('the query “Offen” needs a tracker project'), FLast.ErrorText);
  Assert.AreEqual(0, Integer(Length(FSource.Sent)));
end;

procedure TAtlasTrackerIssueQueriesTests.FingerprintAsksNobody;
var
  mMark: string;
  mBook: TAtlasIssueQueryBook;
begin
  FSource.ForgetToken;
  mMark := FQueries.Fingerprint(Request('', 'Bugs', cProject));
  Assert.AreNotEqual('', mMark);
  Assert.AreNotEqual(mMark, FQueries.Fingerprint(Request('', 'Pakete', cProject)), 'andere Abfrage');
  Assert.AreNotEqual(FQueries.Fingerprint(Request('', 'Offen', cProject)),
    FQueries.Fingerprint(Request('', 'Offen', 'C:\Proj\Andere.dproj')), 'Delphi-Projekt ohne Tracker');
  mBook := Settings;
  mBook.Queries[1].Query := 'Type: Task';
  FSource.TakeBook(mBook);
  Assert.AreNotEqual(mMark, FQueries.Fingerprint(Request('', 'Bugs', cProject)), 'anderer Text');
  Assert.IsFalse(FSource.Finish, 'keine Anfrage');
  Assert.AreEqual(7, FQueries.AccessNumber, 'Nummer der Zugänge');
  FQueries.Detach;
  Assert.AreEqual(0, FQueries.AccessNumber);
  Assert.AreEqual('', FQueries.Fingerprint(Request('', 'Bugs', cProject)), 'abgemeldet');
end;

procedure TAtlasTrackerIssueQueriesTests.OneRequestAtATime;
begin
  Load('Bugs');
  Load('Weg');
  Load('Offen');
  FSource.Finish;
  Assert.AreEqual('Loaded:ATL-123;', FAnswers);
  Assert.AreEqual(1, Integer(Length(FSource.Sent)));
  FSource.Finish;
  FSource.Finish;
  Assert.AreEqual('Loaded:ATL-123;NotFound:;Loaded:ATL-123;', FAnswers);
  Assert.AreEqual(2, Integer(Length(FSource.Sent)));
end;

procedure TAtlasTrackerIssueQueriesTests.WaitingRequestKeepsItsTracker;
var
  mBook: TAtlasIssueQueryBook;
begin
  Load('Weg');
  Load('Bugs');
  mBook := Settings;
  mBook.ProjectTarget.Project := 'NEU';
  mBook.Queries := nil;
  FSource.TakeBook(mBook);
  FSource.Finish;
  FSource.Finish;
  Assert.AreEqual('NotFound:;Loaded:ATL-123;', FAnswers);
  Assert.IsTrue(FSource.Sent[0].Contains('ATL'), FSource.Sent[0]);
end;

procedure TAtlasTrackerIssueQueriesTests.CancelAbortsAndDropsTheAnswer;
var
  mRun: Integer;
begin
  mRun := Load('Bugs');
  Load('Offen');
  FQueries.Cancel(mRun);
  Assert.AreEqual('abort', FSource.Log);
  FSource.Finish;
  Assert.AreEqual('', FAnswers);
  FSource.Finish;
  Assert.AreEqual('Loaded:ATL-123;', FAnswers);
end;

/// <summary>Anfrage bei AQueries, deren Rückruf AHeld hält; eigene Routine, damit der Aufrufer nichts davon hält.
/// </summary>
function LoadHolding(AQueries: TAtlasTrackerIssueQueries; const AHeld: IInterface): Integer;
var
  mHeld: IInterface;
begin
  mHeld := AHeld;
  Result := AQueries.Load(Request('', 'Bugs', cProject),
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
      mHeld := nil;
    end);
end;

procedure TAtlasTrackerIssueQueriesTests.CancelReleasesTheCallbackBeforeTheWorkEnds;
var
  mObject: TInterfacedObject;
  mHeld: IInterface;
  mRun: Integer;
begin
  mObject := TInterfacedObject.Create;
  mHeld := mObject;
  mRun := LoadHolding(FQueries, mHeld);
  Assert.AreEqual(2, Integer(mObject.RefCount), 'der Rückruf hält es');
  FQueries.Cancel(mRun);
  Assert.AreEqual(1, Integer(mObject.RefCount), 'die Arbeit läuft noch, der Rückruf ist frei');
  Assert.IsTrue(FSource.Finish);
end;

procedure TAtlasTrackerIssueQueriesTests.CancelOfAWaitingRequestSendsNothing;
begin
  Load('Bugs');
  FQueries.Cancel(Load('Offen'));
  FSource.Finish;
  Assert.IsFalse(FSource.Finish);
  Assert.AreEqual(1, Integer(Length(FSource.Sent)));
  Assert.AreEqual('Loaded:ATL-123;', FAnswers);
  Assert.AreEqual('', FSource.Log);
end;

procedure TAtlasTrackerIssueQueriesTests.DetachDropsRunningAndWaiting;
begin
  Load('Bugs');
  Load('Offen');
  FQueries.Detach;
  Assert.AreEqual('abort stop', FSource.Log, 'erst abbrechen, dann warten');
  // Ein schon eingereihtes Ende kommt noch an, erreicht aber niemanden mehr.
  FSource.Finish;
  Assert.IsFalse(FSource.Finish);
  Assert.AreEqual('', FAnswers);
  FQueries.Detach;
  Assert.AreEqual('abort stop', FSource.Log);
end;

procedure TAtlasTrackerIssueQueriesTests.DetachedAnswersEmpty;
begin
  FQueries.Detach;
  Assert.AreEqual(0, Integer(Length(FQueries.Connections)));
  Assert.AreEqual(0, Integer(Length(FQueries.Queries(''))));
  Assert.IsTrue(Load('Bugs') > 0);
  FQueries.Cancel(1);
  FQueries.Open(Request('', 'Bugs', cProject), 'ATL-1');
  Assert.IsFalse(FSource.Finish);
  Assert.AreEqual('', FAnswers);
  Assert.AreEqual('stop', FSource.Log);
end;

procedure TAtlasTrackerIssueQueriesTests.BrokenTransportIsAnError;
begin
  FSource.Crash;
  Load('Bugs');
  Load('Weg');
  FSource.Finish;
  Assert.AreEqual('Failed:;', FAnswers);
  Assert.IsTrue(FLast.ErrorText.StartsWith('the tracker cannot be reached'), FLast.ErrorText);
  FSource.Finish;
  Assert.AreEqual('Failed:;NotFound:;', FAnswers);
end;

procedure TAtlasTrackerIssueQueriesTests.OpenShowsTheIssueAtItsTracker;
begin
  FQueries.Open(Request('', 'Bugs', cProject), 'ATL-7');
  FQueries.Open(Request('Firma', 'Bugs', ''), 'ATL-8');
  Assert.AreEqual('show:ATL:ATL-7 show::ATL-8', FSource.Log);
end;

procedure TAtlasTrackerIssueQueriesTests.OpenWorksWithoutTheQuery;
begin
  FQueries.Open(Request('', 'Weg', cProject), 'ATL-7');
  Assert.AreEqual('show:ATL:ATL-7', FSource.Log);
end;

procedure TAtlasTrackerIssueQueriesTests.OpenNeedsATracker;
begin
  FQueries.Open(Request('', 'Offen', 'C:\Proj\Andere.dproj'), 'ATL-7');
  FQueries.Open(Request('Gelöscht', 'Offen', cProject), 'ATL-7');
  FQueries.Open(Request('', 'Offen', cProject), '');
  Assert.AreEqual('', FSource.Log);
end;

procedure TAtlasTrackerIssueQueriesTests.ListsSavedSearches;
begin
  Assert.IsTrue(ListSearches('Firma') > 0);
  Assert.AreEqual('', FAnswers, 'erst nach der Rückkehr');
  FSource.Finish;
  // Die eigenen zuerst, je nach Name geordnet; so liefert sie der Anbieter.
  Assert.AreEqual('3:9-1 Bugs 2.6 Firma mine;9-3 Alt Firma ;9-2 Team Firma anna;', FAnswers);
end;

procedure TAtlasTrackerIssueQueriesTests.NothingToAskForSavedSearches;
begin
  Assert.AreEqual(0, ListSearches('Privat'), 'GitHub');
  Assert.AreEqual(0, ListSearches('Alt'), 'unbekannter Anbieter');
  Assert.AreEqual(0, ListSearches('Weg'), 'unbekannte Verbindung');
  Assert.AreEqual(0, ListSearches(''), 'ohne Verbindung');
  FSource.ForgetToken;
  Assert.AreEqual(0, ListSearches('Firma'), 'ohne Token');
  FQueries.Detach;
  Assert.AreEqual(0, ListSearches('Firma'), 'nach dem Abmelden');
  Assert.IsFalse(FSource.Finish);
  Assert.AreEqual('', FAnswers);
end;

procedure TAtlasTrackerIssueQueriesTests.UnreadableSavedSearchesAreNone;
begin
  FSource.Answer(500, '');
  ListSearches('Firma');
  FSource.Finish;
  FSource.Crash;
  ListSearches('Firma');
  FSource.Finish;
  Assert.AreEqual('0:0:', FAnswers);
end;

procedure TAtlasTrackerIssueQueriesTests.CancelDropsSavedSearches;
begin
  FQueries.Cancel(ListSearches('Firma'));
  Assert.AreEqual('abort', FSource.Log);
  FSource.Finish;
  Assert.AreEqual('', FAnswers);
end;

procedure TAtlasTrackerIssueQueriesTests.SavedSearchSendsItsQuery;
var
  mProvider: IAtlasTrackerProvider;
begin
  LoadSearch('Firma', '9-2');
  FSource.Finish;
  Assert.AreEqual(Ord(TAtlasIssueQueryOutcome.Loaded), Ord(FLast.Outcome), FLast.ErrorText);
  Assert.AreEqual(2, FLast.Total);
  mProvider := TAtlasYouTrackTracker.Create;
  Assert.AreEqual(mProvider.ListUrl(TAtlasTrackerTarget.Create('youtrack', 'https://yt.local', '', 'Type: Task'), 51),
    FSource.Sent[High(FSource.Sent)]);
end;

procedure TAtlasTrackerIssueQueriesTests.MissingSavedSearchIsNotFound;
var
  mUrl: string;
begin
  LoadSearch('Firma', '9-9');
  FSource.Finish;
  Assert.AreEqual(Ord(TAtlasIssueQueryOutcome.NotFound), Ord(FLast.Outcome));
  Assert.AreEqual('the saved search “Bugs” does not exist any more.', FLast.ErrorText);
  for mUrl in FSource.Sent do
  begin
    Assert.IsFalse(mUrl.Contains('/api/issues'), mUrl);
  end;
end;

procedure TAtlasTrackerIssueQueriesTests.SavedSearchNeedsATrackerWithThem;
var
  mBook: TAtlasIssueQueryBook;
begin
  mBook := Settings;
  mBook.ProjectTarget := TAtlasTrackerTarget.Create('github', '', 'beispiel/atlas', '');
  mBook.ProjectConnection := '';
  FSource.TakeBook(mBook);
  LoadSearch('', '9-1');
  FSource.Finish;
  Assert.AreEqual(Ord(TAtlasIssueQueryOutcome.NotFound), Ord(FLast.Outcome), FLast.ErrorText);
  Assert.AreEqual(0, Integer(Length(FSource.Sent)));
end;

procedure TAtlasTrackerIssueQueriesTests.RejectedTokenWhileReadingSavedSearches;
begin
  FSource.Answer(401, '');
  LoadSearch('Firma', '9-1');
  FSource.Finish;
  Assert.AreEqual(Ord(TAtlasIssueQueryOutcome.Unauthorized), Ord(FLast.Outcome));
  Assert.AreEqual('the tracker rejects the token.', FLast.ErrorText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerIssueQueriesTests);

end.
