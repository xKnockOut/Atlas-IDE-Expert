unit Atlas.IDE.VersionControl.LocalHistory.Internals.Watch.Tests;

// Beobachter der offenen Dateien (#4005): neu geöffnet, gespeichert, neue Unit, geschlossen, letzter Blick. Die Stempel
// kommen aus einer Tabelle; ein Test liest echte Dateien.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Watch;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryWatchTests = class
  private
    FStamps: TDictionary<string, string>;
    FWatch: IAtlasLocalHistoryWatch;
    /// <summary>Ein Takt mit den offenen Dateien AOpen (mit Komma getrennt); Ergebnis als „+geöffnet *gespeichert“.
    /// </summary>
    function Look(const AOpen: string; AFinal: Boolean = False): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Eine Datei gilt einmal als geöffnet.</summary>
    [Test]
    procedure OpenedOnce;
    /// <summary>Gespeichert ist sie erst, wenn der Stempel ruht: Vorher ist sie vielleicht halb geschrieben.</summary>
    [Test]
    procedure SavedWhenTheStampRests;
    /// <summary>Eine neue Unit gibt es erst mit dem ersten Speichern.</summary>
    [Test]
    procedure FirstSaveOfANewUnit;
    /// <summary>Gespeichert und sofort geschlossen: Der Beobachter bleibt dran, bis der Stempel ruht.</summary>
    [Test]
    procedure SavedAndClosed;
    /// <summary>Nach dem Schließen vergessen: Wieder geöffnet zählt sie neu.</summary>
    [Test]
    procedure ClosedFileIsForgotten;
    /// <summary>Der letzte Blick wartet nicht auf Ruhe.</summary>
    [Test]
    procedure FinalLookTakesEverything;
    /// <summary>Eine gelöschte Datei ist nicht gespeichert; wieder da, schon.</summary>
    [Test]
    procedure DeletedIsNotSaved;
    /// <summary>Solange ein Blick aussteht, beginnt kein zweiter, und er nimmt die neuesten Namen.</summary>
    [Test]
    procedure OnlyOneLookIsPending;
    /// <summary>Ein Speichern, das der Verlauf nicht festhalten konnte, kommt wieder, auch wenn die Datei inzwischen
    /// geschlossen ist; nach jedem Fehler später (#4346).</summary>
    [Test]
    procedure FailedRecordingComesAgain;
    /// <summary>Der Stempel ändert sich auch, wenn nur das Formular geschrieben ist.</summary>
    [Test]
    procedure DiskStampCoversTheForm;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Tests.LocalHistoryFolder;

{ TAtlasLocalHistoryWatchTests }

procedure TAtlasLocalHistoryWatchTests.Setup;
begin
  FStamps := TDictionary<string, string>.Create;
  FWatch := TAtlasLocalHistoryWatch.Create(
    function(AFileName: string): string
    begin
      if not FStamps.ContainsKey(AFileName) then
      begin
        Exit('');
      end;
      Result := FStamps[AFileName];
    end);
end;

procedure TAtlasLocalHistoryWatchTests.TearDown;
begin
  FWatch := nil;
  FreeAndNil(FStamps);
end;

function TAtlasLocalHistoryWatchTests.Look(const AOpen: string; AFinal: Boolean): string;
var
  mFound: TAtlasLocalHistoryFound;
begin
  FWatch.TryBegin(AOpen.Split([',']));
  mFound := FWatch.Look(AFinal);
  Result := '';
  if mFound.Opened <> nil then
  begin
    Result := '+' + string.Join('+', mFound.Opened);
  end;
  if mFound.Saved <> nil then
  begin
    Result := Result + '*' + string.Join('*', mFound.Saved);
  end;
end;

procedure TAtlasLocalHistoryWatchTests.OpenedOnce;
begin
  FStamps.Add('A.pas', '1');
  FStamps.Add('B.pas', '1');
  Assert.AreEqual('+A.pas', Look('A.pas'));
  Assert.AreEqual('+B.pas', Look('A.pas,B.pas'));
  Assert.AreEqual('', Look('A.pas,B.pas'));
end;

procedure TAtlasLocalHistoryWatchTests.SavedWhenTheStampRests;
begin
  FStamps.Add('A.pas', '1');
  Look('A.pas');
  FStamps['A.pas'] := '2';
  Assert.AreEqual('', Look('A.pas'), 'gerade erst anders');
  FStamps['A.pas'] := '3';
  Assert.AreEqual('', Look('A.pas'), 'noch in Bewegung');
  Assert.AreEqual('*A.pas', Look('A.pas'));
  Assert.AreEqual('', Look('A.pas'), 'einmal');
end;

procedure TAtlasLocalHistoryWatchTests.FirstSaveOfANewUnit;
begin
  Assert.AreEqual('', Look('Unit1.pas'));
  FStamps.Add('Unit1.pas', '1');
  Look('Unit1.pas');
  Assert.AreEqual('*Unit1.pas', Look('Unit1.pas'));
end;

procedure TAtlasLocalHistoryWatchTests.SavedAndClosed;
begin
  FStamps.Add('A.pas', '1');
  Look('A.pas');
  FStamps['A.pas'] := '2';
  Assert.AreEqual('', Look(''));
  Assert.AreEqual('*A.pas', Look(''));
end;

procedure TAtlasLocalHistoryWatchTests.ClosedFileIsForgotten;
begin
  FStamps.Add('A.pas', '1');
  Look('A.pas');
  Assert.AreEqual('', Look(''));
  FStamps['A.pas'] := '2';
  Assert.AreEqual('', Look(''), 'von außen geändert, nicht mehr beobachtet');
  Assert.AreEqual('+A.pas', Look('A.pas'));
end;

procedure TAtlasLocalHistoryWatchTests.FinalLookTakesEverything;
begin
  FStamps.Add('A.pas', '1');
  FStamps.Add('B.pas', '1');
  Look('A.pas,B.pas');
  FStamps['A.pas'] := '2';
  Look('A.pas,B.pas');
  FStamps['B.pas'] := '2';
  Assert.AreEqual('*A.pas*B.pas', Look('A.pas,B.pas', True));
end;

procedure TAtlasLocalHistoryWatchTests.DeletedIsNotSaved;
begin
  FStamps.Add('A.pas', '1');
  Look('A.pas');
  FStamps.Remove('A.pas');
  Assert.AreEqual('', Look('A.pas') + Look('A.pas'));
  FStamps.Add('A.pas', '1');
  Assert.AreEqual('*A.pas', Look('A.pas') + Look('A.pas'));
end;

procedure TAtlasLocalHistoryWatchTests.OnlyOneLookIsPending;
var
  mFound: TAtlasLocalHistoryFound;
begin
  FStamps.Add('A.pas', '1');
  FStamps.Add('B.pas', '1');
  Assert.IsTrue(FWatch.TryBegin(TArray<string>.Create('A.pas')));
  Assert.IsFalse(FWatch.TryBegin(TArray<string>.Create('B.pas')));
  mFound := FWatch.Look(False);
  Assert.AreEqual('B.pas', string.Join(',', mFound.Opened));
  Assert.IsTrue(FWatch.TryBegin(nil));
end;

procedure TAtlasLocalHistoryWatchTests.FailedRecordingComesAgain;
begin
  FStamps.Add('A.pas', '1');
  Look('A.pas');
  FStamps['A.pas'] := '2';
  Assert.AreEqual('*A.pas', Look('') + Look(''));
  FWatch.Recorded(['A.pas'], False);
  Assert.AreEqual('*A.pas', Look(''), 'gleich wieder');
  FWatch.Recorded(['A.pas'], False);
  Assert.AreEqual('', Look(''), 'erst beim übernächsten');
  Assert.AreEqual('*A.pas', Look(''));
  FWatch.Recorded(['A.pas'], False);
  Assert.AreEqual('*A.pas', Look('', True), 'der letzte Blick wartet nicht');
  FWatch.Recorded(['A.pas'], True);
  Assert.AreEqual('', Look('') + Look('') + Look('') + Look(''), 'festgehalten');
end;

procedure TAtlasLocalHistoryWatchTests.DiskStampCoversTheForm;
var
  mFolder: TLocalHistoryFolder;
  mUnit, mForm: string;
begin
  mFolder := TLocalHistoryFolder.Create;
  try
    Assert.AreEqual('', TAtlasLocalHistoryWatch.DiskStamp(mFolder.PathOf('A.pas')));
    mFolder.Write('A.pas', 'a', 1);
    mUnit := TAtlasLocalHistoryWatch.DiskStamp(mFolder.PathOf('A.pas'));
    mFolder.Write('A.dfm', 'f', 1);
    mForm := TAtlasLocalHistoryWatch.DiskStamp(mFolder.PathOf('A.pas'));
    Assert.AreNotEqual(mUnit, mForm);
    mFolder.Write('A.dfm', 'g', 2);
    Assert.AreNotEqual(mForm, TAtlasLocalHistoryWatch.DiskStamp(mFolder.PathOf('A.pas')));
    Assert.AreEqual(TAtlasLocalHistoryWatch.DiskStamp(mFolder.PathOf('A.pas')),
      TAtlasLocalHistoryWatch.DiskStamp(mFolder.PathOf('A.pas')));
  finally
    mFolder.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryWatchTests);

end.
