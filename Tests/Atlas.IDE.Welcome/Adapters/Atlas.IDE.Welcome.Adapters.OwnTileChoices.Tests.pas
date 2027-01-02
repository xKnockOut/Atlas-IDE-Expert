unit Atlas.IDE.Welcome.Adapters.OwnTileChoices.Tests;

// Auswahlquellen des Dialogs „Kachel bearbeiten“ (#3807): Tracker bei jedem Aufruf neu, Anfragen verwerfen, Befehle
// der Palette.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Tracker, der Anfragen und Abbrüche mitschreibt und nie antwortet.</summary>
  TFakeIssueQueries = class(TInterfacedObject, IAtlasIssueQueries)
  private
    FRuns: Integer;
    FCanSave: Boolean;
    FRequest: TAtlasIssueQueryRequest;
    FCanceled: string;
  public
    constructor Create;
    { IAtlasIssueQueries }
    /// <inheritdoc/>
    function Connections: TArray<TAtlasIssueQueryConnection>;
    /// <inheritdoc/>
    function Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
    /// <inheritdoc/>
    function LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
    /// <inheritdoc/>
    procedure Cancel(ARun: Integer);
    /// <inheritdoc/>
    procedure Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
    /// <inheritdoc/>
    function Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
    /// <inheritdoc/>
    function AccessNumber: Integer;
    /// <summary>Kennt der Tracker gespeicherte Suchen?</summary>
    property CanSave: Boolean read FCanSave write FCanSave;
    /// <summary>Letzte Anfrage an Load.</summary>
    property Request: TAtlasIssueQueryRequest read FRequest;
    /// <summary>Abgebrochene Nummern in ihrer Reihenfolge, je mit „;“.</summary>
    property Canceled: string read FCanceled;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileChoicesTests = class
  private
    FFake: TFakeIssueQueries;
    FTracker: IAtlasIssueQueries;
    FCommands: TArray<TAtlasCommand>;
    FChoices: IAtlasOwnTileChoices;
    /// <summary>Vorschau der Abfrage AQuery mit der Kennung ASavedId anfragen.</summary>
    procedure Preview(const AQuery, ASavedId: string);
    /// <summary>Gespeicherte Suchen anfragen.</summary>
    function LoadSaved: Boolean;
    /// <summary>Befehl für die Palette anmelden.</summary>
    procedure AddCommand(const AId, ACaption: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutTrackerThereIsNothing;
    [Test]
    procedure TrackerMayComeAndGo;
    [Test]
    procedure PreviewAsksForOneRowOfTheProject;
    [Test]
    procedure PreviewOfASavedSearchUsesItsId;
    [Test]
    procedure NewPreviewDropsTheFormer;
    [Test]
    procedure ForgetCancelsEverythingOnce;
    [Test]
    procedure TrackerWithoutSavedSearches;
    [Test]
    procedure CommandsAreSortedWithoutPrefix;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Adapters.OwnTileChoices,
  Atlas.Plugin.OwnTiles.Contract;

{ TFakeIssueQueries }

constructor TFakeIssueQueries.Create;
begin
  inherited Create;
  FCanSave := True;
end;

function TFakeIssueQueries.Connections: TArray<TAtlasIssueQueryConnection>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Name := 'Firma';
  Result[0].Provider := 'YouTrack';
end;

function TFakeIssueQueries.Queries(const AConnection: string): TArray<TAtlasIssueQueryRef>;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0].Name := 'Offen ' + AConnection;
end;

function TFakeIssueQueries.LoadSaved(const AConnection: string; const ADone: TAtlasIssueQueryListDone): Integer;
begin
  Result := 0;
  if FCanSave then
  begin
    Inc(FRuns);
    Result := FRuns;
  end;
end;

function TFakeIssueQueries.Load(const ARequest: TAtlasIssueQueryRequest; const ADone: TAtlasIssueQueryDone): Integer;
begin
  FRequest := ARequest;
  Inc(FRuns);
  Result := FRuns;
end;

procedure TFakeIssueQueries.Cancel(ARun: Integer);
begin
  FCanceled := FCanceled + IntToStr(ARun) + ';';
end;

procedure TFakeIssueQueries.Open(const ARequest: TAtlasIssueQueryRequest; const AKey: string);
begin
end;

function TFakeIssueQueries.Fingerprint(const ARequest: TAtlasIssueQueryRequest): string;
begin
  Result := '';
end;

function TFakeIssueQueries.AccessNumber: Integer;
begin
  Result := 0;
end;

{ TAtlasOwnTileChoicesTests }

procedure TAtlasOwnTileChoicesTests.Setup;
var
  mSources: TAtlasOwnTileChoiceSources;
begin
  FFake := TFakeIssueQueries.Create;
  FTracker := FFake;
  FCommands := nil;
  mSources := Default(TAtlasOwnTileChoiceSources);
  mSources.Tracker :=
    function: IAtlasIssueQueries
    begin
      Result := FTracker;
    end;
  mSources.Commands :=
    function: TArray<TAtlasCommand>
    begin
      Result := FCommands;
    end;
  mSources.Project :=
    function: string
    begin
      Result := 'Kasse.dproj';
    end;
  FChoices := TAtlasOwnTileChoices.Create(mSources);
end;

procedure TAtlasOwnTileChoicesTests.TearDown;
begin
  FChoices := nil;
  FTracker := nil;
  FFake := nil;
  FCommands := nil;
end;

procedure TAtlasOwnTileChoicesTests.Preview(const AQuery, ASavedId: string);
var
  mTile: TAtlasOwnTile;
begin
  mTile := Default(TAtlasOwnTile);
  mTile.Kind := TAtlasOwnTileKind.Query;
  mTile.Connection := 'Firma';
  mTile.Query := AQuery;
  mTile.SavedId := ASavedId;
  mTile.Rows := 1;
  FChoices.Preview(mTile,
    procedure(const AResult: TAtlasIssueQueryResult)
    begin
    end);
end;

function TAtlasOwnTileChoicesTests.LoadSaved: Boolean;
begin
  Result := FChoices.LoadSaved('Firma',
    procedure(const AQueries: TArray<TAtlasIssueQueryRef>)
    begin
    end);
end;

procedure TAtlasOwnTileChoicesTests.AddCommand(const AId, ACaption: string);
var
  mCommand: TAtlasCommand;
begin
  mCommand := Default(TAtlasCommand);
  mCommand.Id := AId;
  mCommand.Caption := ACaption;
  FCommands := FCommands + [mCommand];
end;

procedure TAtlasOwnTileChoicesTests.WithoutTrackerThereIsNothing;
begin
  FTracker := nil;
  Assert.IsFalse(FChoices.TrackerAvailable);
  Assert.AreEqual(0, Integer(Length(FChoices.Connections)));
  Assert.AreEqual(0, Integer(Length(FChoices.Queries(''))));
  Assert.IsFalse(LoadSaved);
  Preview('Offen', '');
  FChoices.Forget;
end;

procedure TAtlasOwnTileChoicesTests.TrackerMayComeAndGo;
var
  mTracker: IAtlasIssueQueries;
begin
  mTracker := FTracker;
  FTracker := nil;
  Assert.IsFalse(FChoices.TrackerAvailable);
  FTracker := mTracker;
  Assert.IsTrue(FChoices.TrackerAvailable);
  Assert.AreEqual('Firma', FChoices.Connections[0].Name);
  Assert.AreEqual('Offen Firma', FChoices.Queries('Firma')[0].Name);
end;

procedure TAtlasOwnTileChoicesTests.PreviewAsksForOneRowOfTheProject;
begin
  Preview('Offen', '');
  Assert.IsTrue(FFake.Request.Query.Kind = TAtlasIssueQueryKind.Named);
  Assert.AreEqual('Offen', FFake.Request.Query.Name);
  Assert.AreEqual('Firma', FFake.Request.Query.Connection);
  Assert.AreEqual('Kasse.dproj', FFake.Request.Project);
  Assert.AreEqual(1, FFake.Request.MaxItems);
end;

procedure TAtlasOwnTileChoicesTests.PreviewOfASavedSearchUsesItsId;
begin
  Preview('Meine', '123-4');
  Assert.IsTrue(FFake.Request.Query.Kind = TAtlasIssueQueryKind.Saved);
  Assert.AreEqual('123-4', FFake.Request.Query.Id);
end;

procedure TAtlasOwnTileChoicesTests.NewPreviewDropsTheFormer;
begin
  Assert.IsTrue(LoadSaved);
  Preview('Offen', '');
  Assert.AreEqual('', FFake.Canceled);
  Preview('Meine', '123-4');
  Assert.AreEqual('2;', FFake.Canceled, 'nur die Vorschau, nicht die gespeicherten Suchen');
end;

procedure TAtlasOwnTileChoicesTests.ForgetCancelsEverythingOnce;
begin
  LoadSaved;
  Preview('Offen', '');
  FChoices.Forget;
  Assert.AreEqual('1;2;', FFake.Canceled);
  FChoices.Forget;
  Assert.AreEqual('1;2;', FFake.Canceled);
end;

procedure TAtlasOwnTileChoicesTests.TrackerWithoutSavedSearches;
begin
  FFake.CanSave := False;
  Assert.IsFalse(LoadSaved);
  FChoices.Forget;
  Assert.AreEqual('', FFake.Canceled);
end;

procedure TAtlasOwnTileChoicesTests.CommandsAreSortedWithoutPrefix;
var
  mCommands: TArray<TAtlasOwnTileCommand>;
begin
  AddCommand('Atlas.Tests', 'Atlas: &Tests ausführen');
  AddCommand('', 'Atlas: Ohne Kennung');
  AddCommand('Atlas.Board.B', 'Atlas: Board öffnen …');
  AddCommand('Atlas.Board.A', 'Board öffnen');
  mCommands := FChoices.Commands;
  Assert.AreEqual(3, Integer(Length(mCommands)));
  Assert.AreEqual('Atlas.Board.A', mCommands[0].Id);
  Assert.AreEqual('Atlas.Board.B', mCommands[1].Id);
  Assert.AreEqual('Board öffnen', mCommands[1].Caption);
  Assert.AreEqual('Tests ausführen', mCommands[2].Caption);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileChoicesTests);

end.
