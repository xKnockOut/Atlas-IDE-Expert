unit Atlas.IDE.Build.ProjectChanges.Providers.Undo.Tests;

// „Rückgängig“ im Fenster „Projektänderungen“ (#561) über mehrere Ebenen; die Projektoptionen sind eine Tabelle.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasProjectUndoTests = class
  private
    FUndo: IAtlasProjectUndo;
    /// <summary>Eigener Wert je Ebene (Key der Ebene).</summary>
    FValues: TDictionary<string, string>;
    /// <summary>Ebene, deren Wert sich nicht setzen lässt; '' ohne.</summary>
    FReadOnly: string;
    /// <summary>Liest den Wert der Ebene.</summary>
    function ReadValue(const AProject: string; const ASite: TAtlasProjectChangeSite; const AOption: string;
      out AValue: string): Boolean;
    /// <summary>Setzt den Wert der Ebene.</summary>
    function WriteValue(const AProject: string; const ASite: TAtlasProjectChangeSite; const AOption,
      AValue: string): Boolean;
    /// <summary>Eintrag „NEW“ kam auf Debug und Release hinzu.</summary>
    function EntryAdded: TAtlasProjectChange;
    /// <summary>Nimmt EntryAdded zurück.</summary>
    function Outcome: TAtlasProjectUndoOutcome;
  public
    /// <summary>Beide Ebenen enthalten den Eintrag.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt alles frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Alle Ebenen zurückgenommen: Done, die übrigen Einträge bleiben.</summary>
    [Test]
    procedure AllSitesDone;
    /// <summary>Eine Ebene fehlt oder lässt sich nicht setzen: Partial, die andere ist zurückgenommen.</summary>
    [Test]
    procedure OneSiteFailedIsPartial;
    /// <summary>Kein Eintrag gefunden oder keine Ebene bekannt: Unavailable, nichts geändert.</summary>
    [Test]
    procedure NothingToUndoIsUnavailable;
  end;

implementation

uses
  Atlas.IDE.Build.ProjectChanges.Providers.Undo,
  Atlas.IDE.Build.ProjectChanges.Providers.View;

const
  cProject = 'C:\P\App.dproj';
  cDebug = 'Debug|';
  cRelease = 'Release|';

{ TAtlasProjectUndoTests }

procedure TAtlasProjectUndoTests.Setup;
var
  mLogic: IAtlasProjectChangesLogic;
begin
  FReadOnly := '';
  FValues := TDictionary<string, string>.Create;
  FValues.Add(cDebug, 'DEBUG;NEW');
  FValues.Add(cRelease, 'NEW;RELEASE');
  mLogic := TAtlasProjectChangesReader.Create;
  FUndo := TAtlasProjectUndo.Create(mLogic, ReadValue, WriteValue);
end;

procedure TAtlasProjectUndoTests.TearDown;
begin
  FUndo := nil;
  FValues.Free;
  FReadOnly := '';
end;

function TAtlasProjectUndoTests.ReadValue(const AProject: string; const ASite: TAtlasProjectChangeSite;
  const AOption: string; out AValue: string): Boolean;
begin
  Assert.AreEqual(cProject, AProject);
  Assert.AreEqual('DCC_Define', AOption);
  Result := FValues.TryGetValue(ASite.Key, AValue);
end;

function TAtlasProjectUndoTests.WriteValue(const AProject: string; const ASite: TAtlasProjectChangeSite;
  const AOption, AValue: string): Boolean;
begin
  Result := ASite.Key <> FReadOnly;
  if Result then
  begin
    FValues.AddOrSetValue(ASite.Key, AValue);
  end;
end;

function TAtlasProjectUndoTests.EntryAdded: TAtlasProjectChange;
begin
  Result := Default(TAtlasProjectChange);
  Result.Kind := TAtlasProjectChangeKind.EntryAdded;
  Result.Option := 'DCC_Define';
  Result.Item := 'NEW';
  Result.CanUndo := True;
  SetLength(Result.Columns, 2);
  Result.Columns[0].Site.Known := True;
  Result.Columns[0].Site.Config := 'Debug';
  Result.Columns[1].Site.Known := True;
  Result.Columns[1].Site.Config := 'Release';
end;

function TAtlasProjectUndoTests.Outcome: TAtlasProjectUndoOutcome;
begin
  Result := FUndo.Undo(cProject, EntryAdded);
end;

procedure TAtlasProjectUndoTests.AllSitesDone;
begin
  Assert.AreEqual(Ord(TAtlasProjectUndoOutcome.Done), Ord(Outcome));
  Assert.AreEqual('DEBUG', FValues[cDebug]);
  Assert.AreEqual('RELEASE', FValues[cRelease]);
end;

procedure TAtlasProjectUndoTests.OneSiteFailedIsPartial;
begin
  FReadOnly := cDebug;
  Assert.AreEqual(Ord(TAtlasProjectUndoOutcome.Partial), Ord(Outcome));
  Assert.AreEqual('DEBUG;NEW', FValues[cDebug]);
  Assert.AreEqual('RELEASE', FValues[cRelease]);
  FReadOnly := '';
  FValues.Remove(cRelease);
  Assert.AreEqual(Ord(TAtlasProjectUndoOutcome.Partial), Ord(Outcome));
  Assert.AreEqual('DEBUG', FValues[cDebug]);
end;

procedure TAtlasProjectUndoTests.NothingToUndoIsUnavailable;
var
  mChange: TAtlasProjectChange;
begin
  FValues[cDebug] := 'DEBUG';
  FValues[cRelease] := 'RELEASE';
  Assert.AreEqual(Ord(TAtlasProjectUndoOutcome.Unavailable), Ord(Outcome));
  Assert.AreEqual('DEBUG', FValues[cDebug]);
  mChange := EntryAdded;
  mChange.Columns := nil;
  Assert.AreEqual(Ord(TAtlasProjectUndoOutcome.Unavailable), Ord(FUndo.Undo(cProject, mChange)));
end;

end.
