unit Atlas.Plugin.Commands.Palette.Tests;

// Tests für die Befehlspalette (#502) und ihre Zusatzgruppe (#1270): Zeilen,
// wählbare Zeilen, Schritte über Überschrift und Status, Tasten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCommandPaletteTests = class
  public
    [Test]
    procedure FuzzyFindsBuildProject;
    [Test]
    procedure LastExecutedFirst;
    [Test]
    procedure PathHelpsWhenCaptionDoesNot;
    [Test]
    procedure CleansCaptions;
    [Test]
    procedure HistoryRoundTrip;
    /// <summary>Unbrauchbare Datei liegt danach als .defekt daneben; eine beim Lesen gesperrte wird nicht
    /// überschrieben.</summary>
    [Test]
    procedure BrokenFileSetAsideLockedFileKept;
    /// <summary>Recent: neueste zuerst mit Zeitpunkt, höchstens AMax; Remove nimmt einen Eintrag heraus (#2288).
    /// </summary>
    [Test]
    procedure RecentNewestFirstAndRemove;
    /// <summary>Zeitpunkt übersteht Speichern und Laden; ältere Dateien ohne Zeitpunkt bleiben lesbar (#2288).
    /// </summary>
    [Test]
    procedure RecentTimeRoundTripAndOldFormat;
    [Test]
    procedure KeepsListOrderForCodeActions;
    [Test]
    procedure RegistryInterfaceIsUsableWithoutVcl;
    /// <summary>Ohne Gruppe nur Befehle; Gruppe ohne Titel zählt nicht (#1270).</summary>
    [Test]
    procedure RowsWithoutGroup;
    /// <summary>Befehle, Überschrift, Status, Einträge in dieser Reihenfolge (#1270).</summary>
    [Test]
    procedure RowsOfGroup;
    /// <summary>Pfeiltasten überspringen Überschrift und Status; am Rand zurück (#1270).</summary>
    [Test]
    procedure StepSkipsHeaderAndStatus;
    /// <summary>Strg+Enter startet, Umschalt+Enter öffnet im Browser, Enter öffnet (#1270).</summary>
    [Test]
    procedure ActionOfModifiers;
    /// <summary>Kommt eine Gruppe neu an, bleibt nur ein mit den Pfeilen gewählter Eintrag gewählt (#2438).</summary>
    [Test]
    procedure MovedSelectionIsKept;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Commands.Contract;

function Command(const AId, ACaption: string; const APath: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Path := APath;
end;

function Captions(const ACommands: TArray<TAtlasCommand>; const AOrder: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex in AOrder do
  begin
    Result := Result + ACommands[mIndex].Caption + '|';
  end;
end;

function Sample: TArray<TAtlasCommand>;
begin
  Result := [Command('ProjectBuild', 'Build Project', 'Project'), Command('ProjectCompile', 'Compile Project', 'Project'),
    Command('FileOpen', 'Open', 'File'), Command('Atlas.Options', 'Atlas: Optionen', '')];
end;

type
  /// <summary>Registry ohne Palette: zählt Anmeldungen und merkt Sichtbarkeit.</summary>
  TFakeRegistry = class(TInterfacedObject, IAtlasCommandRegistry)
  public
    Ids: TArray<string>;
    Conditional: Integer;
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc); overload;
    procedure RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc;
      const AVisible: TFunc<Boolean>); overload;
  end;

{ TFakeRegistry }

procedure TFakeRegistry.RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc);
begin
  Ids := Ids + [AId];
end;

procedure TFakeRegistry.RegisterCommand(const AId, ACaption, ADescription: string; const AProc: TProc;
  const AVisible: TFunc<Boolean>);
begin
  RegisterCommand(AId, ACaption, ADescription, AProc);
  if Assigned(AVisible) and AVisible() then
  begin
    Inc(Conditional);
  end;
end;

/// <summary>Wie ein Feature, das seine Befehle anmeldet (nur die Schnittstelle aus dem Core).</summary>
procedure RegisterSample(const ARegistry: IAtlasCommandRegistry);
begin
  ARegistry.RegisterCommand('Atlas.Eins', 'Eins', '',
    procedure
    begin
    end);
  ARegistry.RegisterCommand('Atlas.Zwei', 'Zwei', 'Beschreibung',
    procedure
    begin
    end,
    function: Boolean
    begin
      Result := True;
    end);
end;

{ TAtlasCommandPaletteTests }

procedure TAtlasCommandPaletteTests.FuzzyFindsBuildProject;
var
  mCommands: TArray<TAtlasCommand>;
begin
  mCommands := Sample;
  Assert.AreEqual('Build Project|', Captions(mCommands, TAtlasCommandPalette.Order(mCommands, 'bpj', nil)));
end;

procedure TAtlasCommandPaletteTests.LastExecutedFirst;
var
  mCommands: TArray<TAtlasCommand>;
  mHistory: TAtlasCommandHistory;
begin
  mCommands := Sample;
  mHistory := TAtlasCommandHistory.Create;
  try
    // Ohne Eingabe alphabetisch, der eben ausgeführte Befehl oben.
    Assert.AreEqual('Atlas: Optionen|Build Project|Compile Project|Open|',
      Captions(mCommands, TAtlasCommandPalette.Order(mCommands, '', mHistory)));
    mHistory.Executed('FileOpen');
    Assert.AreEqual('Open|Atlas: Optionen|Build Project|Compile Project|',
      Captions(mCommands, TAtlasCommandPalette.Order(mCommands, '', mHistory)));
    mHistory.Executed('ProjectCompile');
    Assert.AreEqual('Compile Project|Open|', Copy(Captions(mCommands, TAtlasCommandPalette.Order(mCommands, '', mHistory)), 1, 21));
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasCommandPaletteTests.PathHelpsWhenCaptionDoesNot;
var
  mCommands: TArray<TAtlasCommand>;
begin
  mCommands := Sample;
  Assert.AreEqual('Open|', Captions(mCommands, TAtlasCommandPalette.Order(mCommands, 'file open', nil)));
end;

procedure TAtlasCommandPaletteTests.CleansCaptions;
begin
  Assert.AreEqual('Datei öffnen', TAtlasCommandPalette.CleanCaption('&Datei öffnen...'));
  Assert.AreEqual('Suchen & Ersetzen', TAtlasCommandPalette.CleanCaption('Suchen && &Ersetzen'));
end;

procedure TAtlasCommandPaletteTests.HistoryRoundTrip;
var
  mHistory, mLoaded: TAtlasCommandHistory;
  mFileName: string;
begin
  mFileName := TPath.Combine(TPath.GetTempPath, 'atlas-palette-test.json');
  mHistory := nil;
  mLoaded := nil;
  try
    mHistory := TAtlasCommandHistory.Create;
    mLoaded := TAtlasCommandHistory.Create;
    mHistory.Executed('A');
    mHistory.Executed('B');
    mHistory.SaveToFile(mFileName);
    mLoaded.LoadFromFile(mFileName);
    Assert.AreEqual(mHistory.Boost('A'), mLoaded.Boost('A'));
    Assert.AreEqual(mHistory.Boost('B'), mLoaded.Boost('B'));
    Assert.IsTrue(mLoaded.Boost('B') > mLoaded.Boost('A'));
  finally
    mLoaded.Free;
    mHistory.Free;
    TFile.Delete(mFileName);
  end;
end;

procedure TAtlasCommandPaletteTests.RecentNewestFirstAndRemove;
var
  mHistory: TAtlasCommandHistory;
  mRecent: TArray<TAtlasHistoryItem>;
begin
  mHistory := TAtlasCommandHistory.Create;
  try
    mHistory.Executed('a', EncodeDate(2026, 12, 1));
    mHistory.Executed('b', EncodeDate(2026, 12, 2));
    mHistory.Executed('c', EncodeDate(2026, 12, 3));
    mHistory.Executed('a', EncodeDate(2026, 12, 4));
    mRecent := mHistory.Recent(2);
    Assert.AreEqual(2, Integer(Length(mRecent)));
    Assert.AreEqual('a', mRecent[0].Id);
    Assert.AreEqual(Double(EncodeDate(2026, 12, 4)), Double(mRecent[0].Time));
    Assert.AreEqual('c', mRecent[1].Id);
    Assert.AreEqual(0, Integer(Length(mHistory.Recent(0))));
    mHistory.Remove('a');
    mRecent := mHistory.Recent(10);
    Assert.AreEqual(2, Integer(Length(mRecent)));
    Assert.AreEqual('c', mRecent[0].Id);
    Assert.AreEqual('b', mRecent[1].Id);
    Assert.AreEqual(0, mHistory.Boost('a'));
  finally
    mHistory.Free;
  end;
end;

procedure TAtlasCommandPaletteTests.RecentTimeRoundTripAndOldFormat;
var
  mHistory, mLoaded: TAtlasCommandHistory;
  mFileName: string;
  mRecent: TArray<TAtlasHistoryItem>;
begin
  mFileName := TPath.Combine(TPath.GetTempPath, 'atlas-palette-recent-test.json');
  mHistory := nil;
  mLoaded := nil;
  try
    mHistory := TAtlasCommandHistory.Create;
    mLoaded := TAtlasCommandHistory.Create;
    mHistory.Executed('x', EncodeDate(2026, 11, 30) + EncodeTime(12, 30, 0, 0));
    mHistory.SaveToFile(mFileName);
    mLoaded.LoadFromFile(mFileName);
    mRecent := mLoaded.Recent(1);
    Assert.AreEqual(1, Integer(Length(mRecent)));
    Assert.AreEqual(Double(EncodeDate(2026, 11, 30) + EncodeTime(12, 30, 0, 0)), Double(mRecent[0].Time), 0.00001);
    // Format vor #2288: nur Anzahl und Reihenfolge.
    Assert.IsTrue(mLoaded.Parse('{"alt": [2, 5], "neu": [1, 6]}'));
    mRecent := mLoaded.Recent(5);
    Assert.AreEqual(2, Integer(Length(mRecent)));
    Assert.AreEqual('neu', mRecent[0].Id);
    Assert.AreEqual(Double(0), Double(mRecent[0].Time));
  finally
    mLoaded.Free;
    mHistory.Free;
    TFile.Delete(mFileName);
  end;
end;

procedure TAtlasCommandPaletteTests.BrokenFileSetAsideLockedFileKept;
var
  mHistory: TAtlasCommandHistory;
  mFileName: string;
  mLock: TFileStream;
begin
  mFileName := TPath.Combine(TPath.GetTempPath, 'atlas-palette-' + IntToStr(Random(MaxInt)) + '.json');
  mHistory := TAtlasCommandHistory.Create;
  try
    TFile.WriteAllText(mFileName, '[1, 2]');
    Assert.AreEqual<TAtlasDataLoad>(TAtlasDataLoad.Renewed, mHistory.LoadFromFile(mFileName));
    Assert.IsTrue(TFile.Exists(mFileName + TAtlasDataFile.cDefectExtension), 'beiseitegelegt');
    mHistory.Executed('A');
    Assert.IsTrue(mHistory.SaveToFile(mFileName));
    mLock := TFileStream.Create(mFileName, fmOpenRead or fmShareExclusive);
    try
      Assert.AreEqual<TAtlasDataLoad>(TAtlasDataLoad.Kept, mHistory.LoadFromFile(mFileName));
    finally
      mLock.Free;
    end;
    Assert.AreEqual(0, mHistory.Boost('A'));
    mHistory.Executed('B');
    Assert.IsFalse(mHistory.SaveToFile(mFileName), 'beim Lesen gesperrt: nicht überschreiben');
    Assert.Contains(TFile.ReadAllText(mFileName, TEncoding.UTF8), '"A"');
    Assert.DoesNotContain(TFile.ReadAllText(mFileName, TEncoding.UTF8), '"B"');
  finally
    mHistory.Free;
    System.SysUtils.DeleteFile(mFileName);
    System.SysUtils.DeleteFile(mFileName + TAtlasDataFile.cDefectExtension);
  end;
  // Gemeldete Datendateien vergessen: Das Register bliebe sonst als Leck stehen.
  TAtlasDataFile.ForgetReports;
end;

procedure TAtlasCommandPaletteTests.KeepsListOrderForCodeActions;
var
  mCommands: TArray<TAtlasCommand>;
begin
  // Code-Aktionen (#399): bevorzugte zuerst, so wie der Server sie liefert.
  mCommands := [Command('0', 'try/finally ergänzen', ''), Command('1', 'Befund kopieren', ''), Command('2', 'Als Konstante', '')];
  Assert.AreEqual('try/finally ergänzen|Befund kopieren|Als Konstante|',
    Captions(mCommands, TAtlasCommandPalette.Order(mCommands, '', nil, True)));
  Assert.AreEqual('Als Konstante|Befund kopieren|try/finally ergänzen|',
    Captions(mCommands, TAtlasCommandPalette.Order(mCommands, '', nil)), 'ohne KeepOrder alphabetisch');
  Assert.AreEqual('Befund kopieren|', Captions(mCommands, TAtlasCommandPalette.Order(mCommands, 'befund', nil, True)));
end;

procedure TAtlasCommandPaletteTests.RegistryInterfaceIsUsableWithoutVcl;
var
  mFake: TFakeRegistry;
  mRegistry: IAtlasCommandRegistry;
begin
  mFake := TFakeRegistry.Create;
  mRegistry := mFake;
  RegisterSample(mRegistry);
  Assert.AreEqual(2, Integer(Length(mFake.Ids)));
  Assert.AreEqual('Atlas.Zwei', mFake.Ids[1]);
  Assert.AreEqual(1, mFake.Conditional);
end;

function Group(const AStatus: string; ACount: Integer): TAtlasPaletteGroup;
var
  mItems: TArray<TAtlasCommand>;
  mIndex: Integer;
begin
  mItems := nil;
  SetLength(mItems, ACount);
  for mIndex := 0 to ACount - 1 do
  begin
    mItems[mIndex] := Command('ATL-' + IntToStr(mIndex + 1), 'Eintrag ' + IntToStr(mIndex + 1), '');
  end;
  Result := TAtlasPaletteGroup.Create('Issues', AStatus, '', mItems);
end;

procedure TAtlasCommandPaletteTests.RowsWithoutGroup;
var
  mRows: TAtlasPaletteRows;
  mIndex: Integer;
begin
  mRows := TAtlasPaletteRows.Create(3, TAtlasPaletteGroup.None);
  Assert.AreEqual(3, Integer(mRows.Count));
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Command, mRows.Kind(2, mIndex));
  Assert.AreEqual(2, mIndex);
  Assert.AreEqual(0, mRows.First);
  // Einträge ohne Titel: keine Gruppe.
  mRows := TAtlasPaletteRows.Create(0, TAtlasPaletteGroup.Create('', 'Status', '', [Command('a', 'A', '')]));
  Assert.AreEqual(0, Integer(mRows.Count));
  Assert.AreEqual(-1, mRows.First);
  Assert.IsFalse(mRows.Selectable(0));
  Assert.AreEqual(-1, TAtlasPaletteRows.Create(-1, TAtlasPaletteGroup.None).First, 'negative Anzahl wie 0');
end;

procedure TAtlasCommandPaletteTests.RowsOfGroup;
var
  mRows: TAtlasPaletteRows;
  mIndex: Integer;
begin
  mRows := TAtlasPaletteRows.Create(2, Group('Suche im Tracker …', 2));
  Assert.AreEqual(6, Integer(mRows.Count), '2 Befehle, Überschrift, Status, 2 Einträge');
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Command, mRows.Kind(1, mIndex));
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Header, mRows.Kind(2, mIndex));
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Status, mRows.Kind(3, mIndex));
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Item, mRows.Kind(4, mIndex));
  Assert.AreEqual(0, mIndex);
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Item, mRows.Kind(5, mIndex));
  Assert.AreEqual(1, mIndex);
  Assert.IsFalse(mRows.Selectable(2));
  Assert.IsFalse(mRows.Selectable(3));
  Assert.IsTrue(mRows.Selectable(4));
  Assert.IsFalse(mRows.Selectable(6));
  // Ohne Status folgen die Einträge direkt der Überschrift.
  mRows := TAtlasPaletteRows.Create(0, Group('', 1));
  Assert.AreEqual(2, Integer(mRows.Count));
  Assert.AreEqual<TAtlasPaletteRowKind>(TAtlasPaletteRowKind.Item, mRows.Kind(1, mIndex));
  Assert.AreEqual(1, mRows.First, 'ohne Befehle der erste Eintrag');
  // Nur Status ("Suche im Tracker …"): nichts wählbar.
  Assert.AreEqual(-1, TAtlasPaletteRows.Create(0, Group('Suche im Tracker …', 0)).First);
end;

procedure TAtlasCommandPaletteTests.StepSkipsHeaderAndStatus;
var
  mRows: TAtlasPaletteRows;
begin
  mRows := TAtlasPaletteRows.Create(2, Group('Status', 2));
  Assert.AreEqual(4, mRows.Step(1, 1), 'über Überschrift und Status');
  Assert.AreEqual(1, mRows.Step(4, -1), 'zurück zum letzten Befehl');
  Assert.AreEqual(5, mRows.Step(5, 1), 'am Ende bleiben');
  Assert.AreEqual(0, mRows.Step(0, -1), 'am Anfang bleiben');
  Assert.AreEqual(5, mRows.Step(0, 10), 'Bild ab bis zum Ende');
  // Nur Gruppe ohne Befehle: Bild auf endet beim ersten Eintrag, nicht auf der Überschrift.
  mRows := TAtlasPaletteRows.Create(0, Group('Status', 3));
  Assert.AreEqual(2, mRows.Step(4, -10));
  // Nichts wählbar: Auswahl bleibt.
  mRows := TAtlasPaletteRows.Create(0, Group('Status', 0));
  Assert.AreEqual(-1, mRows.Step(-1, 1));
end;

procedure TAtlasCommandPaletteTests.ActionOfModifiers;
begin
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Open, TAtlasPaletteRows.ActionOf(False, False));
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Start, TAtlasPaletteRows.ActionOf(True, False));
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Browse, TAtlasPaletteRows.ActionOf(False, True));
  Assert.AreEqual<TAtlasPaletteAction>(TAtlasPaletteAction.Start,
    TAtlasPaletteRows.ActionOf(True, True), 'Strg vor Umschalt');
end;

procedure TAtlasCommandPaletteTests.MovedSelectionIsKept;
var
  mOld, mNew: TAtlasPaletteGroup;
begin
  mOld := Group('Suche im Tracker …', 2);
  mNew := Group('', 3);
  Assert.AreEqual(3, TAtlasPaletteRows.Kept(mOld, mNew, 1, 4), 'ATL-2 ohne Statuszeile eine Zeile höher');
  Assert.AreEqual(2, TAtlasPaletteRows.Kept(mOld, mNew, 1, 3), 'erster Eintrag hinter einem Befehl');
  Assert.AreEqual(-1, TAtlasPaletteRows.Kept(mOld, mNew, 0, 2), 'erste wählbare Zeile: nicht bewegt');
  Assert.AreEqual(-1, TAtlasPaletteRows.Kept(mOld, mNew, 1, 0), 'auf einem Befehl');
  Assert.AreEqual(-1, TAtlasPaletteRows.Kept(mNew, mOld, 1, 4), 'ATL-3 gibt es nicht mehr');
  Assert.AreEqual(-1, TAtlasPaletteRows.Kept(TAtlasPaletteGroup.None, mNew, 0, 0), 'vorher leer');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommandPaletteTests);

end.