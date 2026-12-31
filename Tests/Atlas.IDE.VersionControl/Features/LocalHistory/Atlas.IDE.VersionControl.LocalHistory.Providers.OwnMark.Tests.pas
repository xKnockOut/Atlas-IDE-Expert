unit Atlas.IDE.VersionControl.LocalHistory.Providers.OwnMark.Tests;

// Eigene Marke im lokalen Verlauf (#4005): der gemeinsame Weg von Fenster und Befehl „Marke setzen …“.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.Tests.LocalHistoryAccess,
  Atlas.Tests.LocalHistoryFolder;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryOwnMarkTests = class
  private
    FFolder: TLocalHistoryFolder;
    FDouble: TLocalHistoryAccessDouble;
    /// <summary>Hält FDouble am Leben.</summary>
    FAccess: IAtlasLocalHistoryAccess;
    /// <summary>Zahl der Fragen nach dem Namen.</summary>
    FAsked: Integer;
    /// <summary>Gemeldetes Ergebnis als „Name/Fehler“; '' = keins.</summary>
    FReported: string;
    /// <summary>Fragt mit der Antwort AName und wartet auf das Ergebnis. ALeave: Während der Frage lässt der Aufrufer
    /// den Zugang los.</summary>
    function Ask(const AName: string; ALeave: Boolean = False): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Der Name kommt ohne Leerraum am Rand in den Verlauf und zurück zum Aufrufer.</summary>
    [Test]
    procedure NamedMarkIsSet;
    /// <summary>Abgebrochen oder leer: keine Marke und keine Meldung.</summary>
    [Test]
    [TestCase('abgebrochen', '')]
    [TestCase('nur Leerraum', '  ')]
    procedure WithoutNameNothingHappens(const AName: string);
    /// <summary>Der Fehler der Ablage kommt mit dem Namen an.</summary>
    [Test]
    procedure ErrorIsReported;
    /// <summary>Ohne Verlauf wird gar nicht erst gefragt.</summary>
    [Test]
    procedure WithoutHistoryNobodyIsAsked;
    /// <summary>Hält das Modul während der Frage an, geht nichts mehr schief.</summary>
    [Test]
    procedure AccessLeftDuringTheQuestion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Providers.OwnMark;

{ TAtlasLocalHistoryOwnMarkTests }

procedure TAtlasLocalHistoryOwnMarkTests.Setup;
begin
  FFolder := TLocalHistoryFolder.Create;
  FDouble := TLocalHistoryAccessDouble.Create(FFolder.History);
  FAccess := FDouble;
  FAsked := 0;
  FReported := '';
end;

procedure TAtlasLocalHistoryOwnMarkTests.TearDown;
begin
  FAccess := nil;
  FDouble := nil;
  FReported := '';
  FreeAndNil(FFolder);
end;

function TAtlasLocalHistoryOwnMarkTests.Ask(const AName: string; ALeave: Boolean): Boolean;
var
  mName: string;
begin
  mName := AName;
  Result := (TAtlasLocalHistoryOwnMark.Create as IAtlasLocalHistoryOwnMark).Ask(FAccess,
    function: string
    begin
      Inc(FAsked);
      Result := mName;
      if ALeave then
      begin
        FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.NoFolder);
        FAccess := nil;
        FDouble := nil;
      end;
    end,
    procedure(AMark: string; AOutcome: TAtlasLocalHistoryOutcome)
    begin
      FReported := AMark + '/' + AOutcome.Error;
    end);
  if FDouble <> nil then
  begin
    FDouble.Drain;
  end;
end;

procedure TAtlasLocalHistoryOwnMarkTests.NamedMarkIsSet;
begin
  Assert.IsTrue(Ask(' vor dem Aufräumen '));
  Assert.AreEqual('vor dem Aufräumen/', FReported);
  Assert.AreEqual(1, Integer(Length(FFolder.History.Index.Entries)));
  Assert.AreEqual<TAtlasLocalHistoryKind>(TAtlasLocalHistoryKind.Own, FFolder.History.Index.Entries[0].Kind);
  Assert.AreEqual('vor dem Aufräumen', FFolder.History.Index.Entries[0].Text);
end;

procedure TAtlasLocalHistoryOwnMarkTests.WithoutNameNothingHappens(const AName: string);
begin
  Assert.IsFalse(Ask(AName));
  Assert.AreEqual('', FReported);
  Assert.AreEqual(0, Integer(Length(FFolder.History.Index.Entries)));
end;

procedure TAtlasLocalHistoryOwnMarkTests.ErrorIsReported;
begin
  FDouble.MarkError := 'Platte voll';
  Assert.IsTrue(Ask('Pause'));
  Assert.AreEqual('Pause/Platte voll', FReported);
end;

procedure TAtlasLocalHistoryOwnMarkTests.WithoutHistoryNobodyIsAsked;
begin
  FDouble.Switch(FFolder.History, TAtlasLocalHistoryAvailability.Off);
  Assert.IsFalse(Ask('Pause'));
  Assert.AreEqual(0, FAsked);
end;

procedure TAtlasLocalHistoryOwnMarkTests.AccessLeftDuringTheQuestion;
begin
  Assert.IsFalse(Ask('Pause', True));
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual('', FReported);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryOwnMarkTests);

end.
