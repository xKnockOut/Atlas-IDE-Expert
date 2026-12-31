unit Atlas.IDE.Welcome.Core.HostLayout.Tests;

// Raster der IDE nach dem Export aus Delphi 12, Atlas-Layout darin, Aufräumen der Atlas-Bereiche auf der
// Willkommensseite der IDE (#1114) und Schritte beim Umschalten von welcomePage.ideWelcomePage (#761).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasIdePageStepsTests = class
  public
    [Test]
    procedure FirstSyncDoesNothing;
    [Test]
    procedure SwitchingOffRetires;
    [Test]
    procedure SwitchingOnClearsPendingAndPlacesBoard;
    [Test]
    procedure LayoutChangeOnlyWhileShown;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasHostLayoutTests = class
  public
    [Test]
    procedure ReadsDelphi12Export;
    [Test]
    procedure NoLayoutKeyMeansNoGrid;
    [Test]
    procedure WithoutAtlasRemovesBoardAndMovesUp;
    [Test]
    procedure WithoutAtlasDropsSingleAndHiddenSections;
    [Test]
    procedure WithoutAtlasClosesGapInTheMiddle;
    [Test]
    procedure WriteKeepsBackgroundValues;
    [Test]
    procedure WriteWithoutSectionsDropsGrid;
    [Test]
    procedure IdeDefaultMatchesDelphi12Export;
    [Test]
    procedure AtlasOnTopShiftsOtherSections;
    [Test]
    procedure AtlasOnTopDropsSingleAtlasSections;
    /// <summary>Alle IDE-Bereiche ausgeblendet (Stand von Marcos rc.1-IDE): Unter Atlas stehen wieder die der
    /// IDE-Vorgabe, die Seite bleibt nicht leer.</summary>
    [Test]
    procedure AtlasOnTopRestoresHiddenIdeSections;
    [Test]
    procedure DetectsMovedBoard;
    [Test]
    procedure WithoutAtlasUndoesAtlasOnTop;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeRetireTests = class
  public
    [Test]
    procedure RestoresBackup;
    [Test]
    procedure RemovesAtlasWithoutBackup;
    [Test]
    procedure BrokenBackupFallsBackToRemoving;
    [Test]
    procedure CleanLayoutStaysUntouched;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Core.RegistryBackup,
  Atlas.Tests.MemoryRegistry,
  Atlas.IDE.Welcome.Core.HostLayout,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Core.HostLayout.TestSupport,
  Atlas.IDE.Welcome.Foundation.Registry;

function Joined(const AIds: TArray<string>): string;
begin
  Result := string.Join(',', AIds);
end;

function Steps(const ASteps: TArray<TAtlasIdePageStep>): string;
var
  mStep: TAtlasIdePageStep;
begin
  Result := '';
  for mStep in ASteps do
  begin
    Result := Result + IntToStr(Ord(mStep)) + ';';
  end;
end;

function Expected(const ASteps: array of TAtlasIdePageStep): string;
var
  mStep: TAtlasIdePageStep;
begin
  Result := '';
  for mStep in ASteps do
  begin
    Result := Result + IntToStr(Ord(mStep)) + ';';
  end;
end;

{ TAtlasIdePageStepsTests }

procedure TAtlasIdePageStepsTests.FirstSyncDoesNothing;
begin
  // Beim Start gilt, was die IDE aus der Registry liest; aufgeräumt hat schon der Konstruktor.
  Assert.AreEqual('', Steps(TAtlasIdePageSteps.After(False, False, True, '', 'atlas')));
  Assert.AreEqual('', Steps(TAtlasIdePageSteps.After(False, False, False, '', 'off')));
end;

procedure TAtlasIdePageStepsTests.SwitchingOffRetires;
begin
  Assert.AreEqual(Expected([TAtlasIdePageStep.Retire]),
    Steps(TAtlasIdePageSteps.After(True, True, False, 'off', 'off')));
  Assert.AreEqual(Expected([TAtlasIdePageStep.Retire]),
    Steps(TAtlasIdePageSteps.After(True, True, False, 'atlas', 'atlas')), 'Sicherung des Atlas-Layouts zurück');
  Assert.AreEqual('', Steps(TAtlasIdePageSteps.After(True, False, False, 'off', 'atlas')), 'war schon aus');
end;

procedure TAtlasIdePageStepsTests.SwitchingOnClearsPendingAndPlacesBoard;
begin
  Assert.AreEqual(Expected([TAtlasIdePageStep.ClearPending]),
    Steps(TAtlasIdePageSteps.After(True, False, True, 'off', 'off')));
  Assert.AreEqual(Expected([TAtlasIdePageStep.ClearPending, TAtlasIdePageStep.PlaceBoard]),
    Steps(TAtlasIdePageSteps.After(True, False, True, 'atlas', 'ATLAS')));
end;

procedure TAtlasIdePageStepsTests.LayoutChangeOnlyWhileShown;
begin
  Assert.AreEqual(Expected([TAtlasIdePageStep.PlaceBoard]),
    Steps(TAtlasIdePageSteps.After(True, True, True, 'off', 'atlas')));
  Assert.AreEqual(Expected([TAtlasIdePageStep.Unplace]),
    Steps(TAtlasIdePageSteps.After(True, True, True, 'atlas', 'off')));
  Assert.AreEqual('', Steps(TAtlasIdePageSteps.After(True, True, True, 'atlas', 'atlas')), 'unverändert');
end;

{ TAtlasHostLayoutTests }

procedure TAtlasHostLayoutTests.ReadsDelphi12Export;
var
  mKey: TAtlasRegKey;
  mLayout: TAtlasHostLayout;
begin
  mKey := Delphi12Export;
  try
    Assert.IsTrue(TAtlasHostLayout.Read(mKey, mLayout));
    Assert.AreEqual(2, mLayout.Rows);
    Assert.AreEqual(3, mLayout.Columns);
    Assert.AreEqual(3, Integer(Length(mLayout.Items)));
    Assert.AreEqual(1, mLayout.IndexOf('embarcadero.welcomepageplugin.openrecent'));
    Assert.AreEqual(2, mLayout.Items[2].Column);
    Assert.AreEqual(2, mLayout.Items[2].RowSpan);
    Assert.AreEqual('Embarcadero.WelcomePagePlugin.GetItPromoted,Embarcadero.WelcomePagePlugin.CreateNew',
      Joined(mLayout.Available));
  finally
    mKey.Free;
  end;
end;

procedure TAtlasHostLayoutTests.NoLayoutKeyMeansNoGrid;
var
  mKey: TAtlasRegKey;
  mLayout: TAtlasHostLayout;
begin
  mKey := TAtlasRegKey.Create('WelcomePage');
  try
    Assert.IsFalse(TAtlasHostLayout.Read(mKey, mLayout));
    Assert.IsFalse(TAtlasHostLayout.Read(nil, mLayout));
  finally
    mKey.Free;
  end;
end;

procedure TAtlasHostLayoutTests.WithoutAtlasRemovesBoardAndMovesUp;
var
  mLayout, mCleaned, mExport: TAtlasHostLayout;
  mIndex: Integer;
begin
  mLayout := ReadLayout(OldAtlasLayout);
  Assert.IsTrue(mLayout.ContainsAtlas(TAtlasWelcomeIds.cPluginPrefix));
  mCleaned := mLayout.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
  Assert.IsFalse(mCleaned.ContainsAtlas(TAtlasWelcomeIds.cPluginPrefix));
  // Wieder wie vor dem Atlas-Layout: drei Bereiche nebeneinander, zwei Zeilen hoch, oben.
  mExport := ReadLayout(Delphi12Export);
  Assert.AreEqual(mExport.Rows, mCleaned.Rows);
  Assert.AreEqual(mExport.Columns, mCleaned.Columns);
  Assert.AreEqual(Integer(Length(mExport.Items)), Integer(Length(mCleaned.Items)));
  for mIndex := 0 to High(mExport.Items) do
  begin
    Assert.AreEqual(mExport.Items[mIndex].PluginId, mCleaned.Items[mIndex].PluginId);
    Assert.AreEqual(mExport.Items[mIndex].Row, mCleaned.Items[mIndex].Row);
    Assert.AreEqual(mExport.Items[mIndex].Column, mCleaned.Items[mIndex].Column);
    Assert.AreEqual(mExport.Items[mIndex].RowSpan, mCleaned.Items[mIndex].RowSpan);
  end;
  Assert.AreEqual(Joined(mExport.Available), Joined(mCleaned.Available), 'ausgeblendete ohne Atlas');
end;

procedure TAtlasHostLayoutTests.WithoutAtlasDropsSingleAndHiddenSections;
var
  mLayout, mCleaned: TAtlasHostLayout;
begin
  mLayout := ReadLayout(Delphi12Export);
  Assert.IsFalse(mLayout.ContainsAtlas(TAtlasWelcomeIds.cPluginPrefix));
  // Einzelne Atlas-Bereiche, wie sie die IDE ohne Atlas-Layout selbst unten anordnete.
  mLayout.Rows := 3;
  mLayout.Items := mLayout.Items + [TAtlasHostItem.Create('Atlas.Welcome.state', 2, 0, 1, 1),
    TAtlasHostItem.Create('ATLAS.WELCOME.continue', 2, 1, 1, 2)];
  mLayout.Available := mLayout.Available + ['Atlas.Welcome.header'];
  Assert.IsTrue(mLayout.ContainsAtlas(TAtlasWelcomeIds.cPluginPrefix));
  mCleaned := mLayout.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(2, mCleaned.Rows, 'die leere Zeile entfällt');
  Assert.AreEqual(3, Integer(Length(mCleaned.Items)));
  Assert.IsFalse(mCleaned.Contains('Atlas.Welcome.state'));
  Assert.IsFalse(mCleaned.Contains('Atlas.Welcome.continue'), 'Groß-/Kleinschreibung egal');
  Assert.AreEqual('Embarcadero.WelcomePagePlugin.GetItPromoted,Embarcadero.WelcomePagePlugin.CreateNew',
    Joined(mCleaned.Available));
end;

procedure TAtlasHostLayoutTests.WithoutAtlasClosesGapInTheMiddle;
var
  mLayout, mCleaned: TAtlasHostLayout;
begin
  mLayout.Rows := 4;
  mLayout.Columns := 2;
  mLayout.Items := [TAtlasHostItem.Create('A', 0, 0, 1, 2), TAtlasHostItem.Create('Atlas.Welcome.board', 1, 0, 2, 2),
    TAtlasHostItem.Create('B', 3, 1, 1, 1), TAtlasHostItem.Create('C', 3, 0, 1, 1)];
  mLayout.Available := nil;
  mCleaned := mLayout.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(2, mCleaned.Rows);
  Assert.AreEqual(0, mCleaned.Items[mCleaned.IndexOf('A')].Row);
  Assert.AreEqual(1, mCleaned.Items[mCleaned.IndexOf('B')].Row, 'rückt über die Lücke nach oben');
  Assert.AreEqual(1, mCleaned.Items[mCleaned.IndexOf('C')].Row);
  Assert.AreEqual(1, mCleaned.Items[mCleaned.IndexOf('B')].Column, 'Spalte bleibt');
  // Ohne Atlas ändert sich nichts.
  mLayout := mCleaned.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(2, mLayout.Rows);
  Assert.AreEqual(3, Integer(Length(mLayout.Items)));
end;

procedure TAtlasHostLayoutTests.WriteKeepsBackgroundValues;
var
  mKey: TAtlasRegKey;
  mLayout, mCleaned, mRead: TAtlasHostLayout;
  mValue: TAtlasRegValue;
begin
  mKey := OldAtlasLayout;
  try
    TAtlasHostLayout.Read(mKey, mLayout);
    mCleaned := mLayout.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
    mCleaned.WriteTo(mKey);
    Assert.IsTrue(mKey.FindValue('Background_Dark', mValue), 'Hintergrund bleibt');
    Assert.IsNotNull(mKey.FindKey('Layout').FindKey('Item 2'));
    Assert.IsNull(mKey.FindKey('Layout').FindKey('Item 3'), 'alte Einträge entfallen');
    Assert.IsTrue(TAtlasHostLayout.Read(mKey, mRead));
    Assert.AreEqual(mCleaned.Rows, mRead.Rows);
    Assert.AreEqual(Integer(Length(mCleaned.Items)), Integer(Length(mRead.Items)));
    Assert.AreEqual(Joined(mCleaned.Available), Joined(mRead.Available));
  finally
    mKey.Free;
  end;
end;

procedure TAtlasHostLayoutTests.WriteWithoutSectionsDropsGrid;
var
  mKey: TAtlasRegKey;
  mLayout, mCleaned: TAtlasHostLayout;
  mValue: TAtlasRegValue;
begin
  mKey := TAtlasRegKey.Create('WelcomePage');
  try
    mKey.SetValue(TAtlasRegValue.Create('Background_Light', TAtlasRegKind.Text, 'Tag.jpg'));
    mLayout.Rows := 2;
    mLayout.Columns := 1;
    mLayout.Items := [TAtlasHostItem.Create('Atlas.Welcome.board', 0, 0, 2, 1)];
    mLayout.Available := nil;
    mLayout.WriteTo(mKey);
    mCleaned := mLayout.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
    Assert.AreEqual(0, Integer(Length(mCleaned.Items)));
    mCleaned.WriteTo(mKey);
    Assert.IsNull(mKey.FindKey('Layout'), 'ohne Raster zeigt die IDE ihre Vorgabe');
    Assert.IsFalse(TAtlasHostLayout.Read(mKey, mLayout));
    Assert.IsTrue(mKey.FindValue('Background_Light', mValue));
  finally
    mKey.Free;
  end;
end;

procedure TAtlasHostLayoutTests.IdeDefaultMatchesDelphi12Export;
var
  mLayout, mIdeLayout: TAtlasHostLayout;
begin
  // Die Vorgabe der IDE gleicht dem frischen Export.
  mLayout := ReadLayout(Delphi12Export);
  mIdeLayout := TAtlasHostLayout.IdeDefault;
  Assert.AreEqual(mLayout.Rows, mIdeLayout.Rows);
  Assert.AreEqual(mLayout.Columns, mIdeLayout.Columns);
  Assert.AreEqual(Integer(Length(mLayout.Items)), Integer(Length(mIdeLayout.Items)));
  Assert.AreEqual(Joined(mLayout.Available), Joined(mIdeLayout.Available));
end;

procedure TAtlasHostLayoutTests.AtlasOnTopShiftsOtherSections;
var
  mLayout, mPlaced: TAtlasHostLayout;
begin
  mLayout := ReadLayout(Delphi12Export);
  mPlaced := mLayout.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(2 + TAtlasHostLayout.cBoardRows, mPlaced.Rows);
  Assert.AreEqual(3, mPlaced.Columns);
  Assert.AreEqual(4, Integer(Length(mPlaced.Items)));
  Assert.AreEqual('Atlas.Welcome.board', mPlaced.Items[0].PluginId);
  Assert.AreEqual(0, mPlaced.Items[0].Row);
  Assert.AreEqual(0, mPlaced.Items[0].Column);
  Assert.AreEqual(TAtlasHostLayout.cBoardRows, mPlaced.Items[0].RowSpan);
  Assert.AreEqual(3, mPlaced.Items[0].ColumnSpan, 'über alle Spalten');
  Assert.AreEqual(TAtlasHostLayout.cBoardRows, mPlaced.Items[mPlaced.IndexOf('Embarcadero.WelcomePagePlugin.Learn')].Row);
  Assert.AreEqual(2, mPlaced.Items[mPlaced.IndexOf('Embarcadero.WelcomePagePlugin.Learn')].Column);
  Assert.IsTrue(mPlaced.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix));
  Assert.IsFalse(mLayout.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix));
  // Zweimal anwenden ändert nichts mehr an der Lage.
  mPlaced := mPlaced.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(4, Integer(Length(mPlaced.Items)));
end;

procedure TAtlasHostLayoutTests.AtlasOnTopDropsSingleAtlasSections;
var
  mLayout, mPlaced: TAtlasHostLayout;
begin
  mLayout := TAtlasHostLayout.IdeDefault;
  mLayout.Items := mLayout.Items + [TAtlasHostItem.Create('Atlas.Welcome.state', 2, 0, 1, 1)];
  mLayout.Available := mLayout.Available + ['Atlas.Welcome.news', 'Atlas.Welcome.board'];
  mPlaced := mLayout.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  Assert.IsFalse(mPlaced.Contains('Atlas.Welcome.state'));
  Assert.AreEqual('Embarcadero.WelcomePagePlugin.GetItPromoted,Embarcadero.WelcomePagePlugin.CreateNew',
    Joined(mPlaced.Available), 'Atlas weder ausgeblendet noch einzeln');
end;

procedure TAtlasHostLayoutTests.AtlasOnTopRestoresHiddenIdeSections;
var
  mLayout, mPlaced: TAtlasHostLayout;
begin
  // Sicherung vom 05.12.2026: nur Atlas.Welcome.header im Raster, alle IDE-Bereiche ausgeblendet.
  mLayout.Rows := 1;
  mLayout.Columns := 2;
  mLayout.Items := [TAtlasHostItem.Create('Atlas.Welcome.header', 0, 0, 1, 1)];
  mLayout.Available := TArray<string>.Create('Atlas.Welcome.state', 'Embarcadero.WelcomePagePlugin.OpenRecent',
    'Embarcadero.WelcomePagePlugin.Learn', 'Embarcadero.WelcomePagePlugin.GetItPromoted',
    'Embarcadero.WelcomePagePlugin.CreateNew', 'Embarcadero.WelcomePagePlugin.GetItNewIn');
  Assert.IsFalse(mLayout.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix));
  mPlaced := mLayout.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(4, Integer(Length(mPlaced.Items)), 'Atlas und drei IDE-Bereiche');
  Assert.AreEqual(TAtlasHostLayout.cBoardRows, mPlaced.Items[mPlaced.IndexOf('Embarcadero.WelcomePagePlugin.OpenRecent')]
    .Row);
  Assert.AreEqual('Embarcadero.WelcomePagePlugin.GetItPromoted,Embarcadero.WelcomePagePlugin.CreateNew',
    Joined(mPlaced.Available));
  Assert.IsTrue(mPlaced.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix));
  // Nur Atlas im Raster (Stand nach dem Fehler) gilt nicht als angeordnet: Atlas-Layout anwenden repariert.
  mPlaced.Items := [mPlaced.Items[0]];
  Assert.IsFalse(mPlaced.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix));
end;

procedure TAtlasHostLayoutTests.DetectsMovedBoard;
var
  mPlaced: TAtlasHostLayout;
  mItem: TAtlasHostItem;
begin
  mPlaced := TAtlasHostLayout.IdeDefault.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  mItem := mPlaced.Items[0];
  mItem.Row := 2;
  mPlaced.Items[0] := mItem;
  Assert.IsFalse(mPlaced.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix), 'verschoben');
  mPlaced := TAtlasHostLayout.IdeDefault.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  mPlaced.Available := mPlaced.Available + ['Atlas.Welcome.board'];
  Assert.IsFalse(mPlaced.HasAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix), 'ausgeblendet');
end;

procedure TAtlasHostLayoutTests.WithoutAtlasUndoesAtlasOnTop;
var
  mLayout, mPlaced, mBack: TAtlasHostLayout;
  mIndex: Integer;
begin
  // Abschalten (welcomePage.ideWelcomePage, #761) ohne Sicherung: wieder das Raster von vorher.
  mLayout := TAtlasHostLayout.IdeDefault;
  mPlaced := mLayout.WithAtlasOnTop('Atlas.Welcome.board', TAtlasWelcomeIds.cPluginPrefix);
  mBack := mPlaced.WithoutAtlas(TAtlasWelcomeIds.cPluginPrefix);
  Assert.AreEqual(mLayout.Rows, mBack.Rows);
  Assert.AreEqual(mLayout.Columns, mBack.Columns);
  Assert.AreEqual(Integer(Length(mLayout.Items)), Integer(Length(mBack.Items)));
  for mIndex := 0 to High(mLayout.Items) do
  begin
    Assert.AreEqual(mLayout.Items[mIndex].PluginId, mBack.Items[mIndex].PluginId);
    Assert.AreEqual(mLayout.Items[mIndex].Row, mBack.Items[mIndex].Row);
    Assert.AreEqual(mLayout.Items[mIndex].Column, mBack.Items[mIndex].Column);
  end;
  Assert.AreEqual(Joined(mLayout.Available), Joined(mBack.Available));
end;

{ TAtlasWelcomeRetireTests }

procedure TAtlasWelcomeRetireTests.RestoresBackup;
var
  mRegistry: IAtlasRegistryAccess;
  mKey, mRead: TAtlasRegKey;
  mBackup, mSnapshot: string;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  mKey := Delphi12Export;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
  finally
    mKey.Free;
  end;
  mBackup := TAtlasWelcomeBackup.Snapshot(mRegistry, cWelcomePath);
  mKey := OldAtlasLayout;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
  finally
    mKey.Free;
  end;
  Assert.AreEqual(Ord(TAtlasRetireResult.Restored),
    Ord(TAtlasWelcomeRetire.Run(mRegistry, cWelcomePath, mBackup, TAtlasWelcomeIds.cPluginPrefix, mSnapshot)));
  Assert.AreEqual(mBackup, mSnapshot, 'die Sicherung ist der gewünschte Stand');
  mRead := TAtlasRegistryKeys.Read(mRegistry, cWelcomePath);
  mKey := Delphi12Export;
  try
    Assert.IsTrue(mKey.SameAs(mRead), 'exakt wie vor dem Atlas-Layout');
  finally
    mKey.Free;
    mRead.Free;
  end;
end;

procedure TAtlasWelcomeRetireTests.RemovesAtlasWithoutBackup;
var
  mRegistry: IAtlasRegistryAccess;
  mKey: TAtlasRegKey;
  mSnapshot: string;
  mLayout: TAtlasHostLayout;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  mKey := OldAtlasLayout;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
  finally
    mKey.Free;
  end;
  Assert.AreEqual(Ord(TAtlasRetireResult.Removed),
    Ord(TAtlasWelcomeRetire.Run(mRegistry, cWelcomePath, '', TAtlasWelcomeIds.cPluginPrefix, mSnapshot)));
  Assert.IsTrue(TAtlasWelcomeBackup.Matches(mRegistry, mSnapshot), 'Marke = geschriebener Stand');
  mLayout := ReadLayout(TAtlasRegistryKeys.Read(mRegistry, cWelcomePath));
  Assert.IsFalse(mLayout.ContainsAtlas(TAtlasWelcomeIds.cPluginPrefix));
  Assert.AreEqual(2, mLayout.Rows);
  // Ein zweiter Start findet nichts mehr.
  Assert.AreEqual(Ord(TAtlasRetireResult.Nothing),
    Ord(TAtlasWelcomeRetire.Run(mRegistry, cWelcomePath, '', TAtlasWelcomeIds.cPluginPrefix, mSnapshot)));
  Assert.AreEqual('', mSnapshot);
end;

procedure TAtlasWelcomeRetireTests.BrokenBackupFallsBackToRemoving;
var
  mRegistry: IAtlasRegistryAccess;
  mKey: TAtlasRegKey;
  mSnapshot: string;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  mKey := OldAtlasLayout;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
  finally
    mKey.Free;
  end;
  Assert.AreEqual(Ord(TAtlasRetireResult.Removed),
    Ord(TAtlasWelcomeRetire.Run(mRegistry, cWelcomePath, 'kaputt', TAtlasWelcomeIds.cPluginPrefix, mSnapshot)));
  Assert.IsFalse(ReadLayout(TAtlasRegistryKeys.Read(mRegistry, cWelcomePath)).ContainsAtlas(TAtlasWelcomeIds.cPluginPrefix));
end;

procedure TAtlasWelcomeRetireTests.CleanLayoutStaysUntouched;
var
  mRegistry: IAtlasRegistryAccess;
  mKey, mRead: TAtlasRegKey;
  mSnapshot: string;
begin
  mRegistry := TAtlasMemoryRegistry.Create;
  Assert.AreEqual(Ord(TAtlasRetireResult.Nothing),
    Ord(TAtlasWelcomeRetire.Run(mRegistry, cWelcomePath, '', TAtlasWelcomeIds.cPluginPrefix, mSnapshot)), 'kein Schlüssel');
  mRead := TAtlasRegistryKeys.Read(mRegistry, cWelcomePath);
  Assert.IsNull(mRead, 'legt nichts an');
  mRead.Free;
  mKey := Delphi12Export;
  try
    TAtlasRegistryKeys.Replace(mRegistry, cWelcomePath, mKey);
    Assert.AreEqual(Ord(TAtlasRetireResult.Nothing),
      Ord(TAtlasWelcomeRetire.Run(mRegistry, cWelcomePath, '', TAtlasWelcomeIds.cPluginPrefix, mSnapshot)));
    Assert.AreEqual('', mSnapshot);
    mRead := TAtlasRegistryKeys.Read(mRegistry, cWelcomePath);
    try
      Assert.IsTrue(mKey.SameAs(mRead));
    finally
      mRead.Free;
    end;
  finally
    mKey.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdePageStepsTests);
  TDUnitX.RegisterTestFixture(TAtlasHostLayoutTests);
  TDUnitX.RegisterTestFixture(TAtlasWelcomeRetireTests);

end.
