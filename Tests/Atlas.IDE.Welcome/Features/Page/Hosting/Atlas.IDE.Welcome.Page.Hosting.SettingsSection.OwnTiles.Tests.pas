unit Atlas.IDE.Welcome.Page.Hosting.SettingsSection.OwnTiles.Tests;

// Optionsseite „Eigene Kacheln“ (#3807): Liste mit Häkchen, Knöpfe, Laden und Speichern. Der Dialog ist durch
// OnEdit ersetzt.

interface

uses
  DUnitX.TestFramework,
  Vcl.Forms,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection.OwnTiles,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Tests.SettingsValues,
  Atlas.Tests.SettingsSectionHost;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasWelcomeSettingsOwnTilesTests = class
  private
    FSaved: TAtlasLanguage;
    FForm: TForm;
    FFake: TFakeSettingsSectionHost;
    FHost: IAtlasSettingsSectionHost;
    FValues: IAtlasSettingsValues;
    FPart: TAtlasWelcomeSettingsOwnTiles;
    /// <summary>Titel, den der ersetzte Dialog einträgt; '' = Abbruch.</summary>
    FAnswer: string;
    /// <summary>Kachel, die der Dialog zuletzt bekam.</summary>
    FAsked: TAtlasOwnTile;
    /// <summary>Ersatz für den Dialog.</summary>
    function Edit(var ATile: TAtlasOwnTile): Boolean;
    /// <summary>Abschnitt mit den persönlichen Kacheln APersonal und ATeam aus der .atlas laden.</summary>
    procedure Load(const APersonal, ATeam: string);
    /// <summary>Zeile AIndex der Liste, Spalten mit „|“ getrennt, davor „x“ bei gesetztem Häkchen.</summary>
    function Row(AIndex: Integer): string;
    /// <summary>Titel aller Zeilen, mit Komma getrennt.</summary>
    function Titles: string;
    /// <summary>Kacheln, wie der Abschnitt sie speichert.</summary>
    function Stored: TArray<TAtlasOwnTile>;
    /// <summary>Häkchen der Zeile AIndex wie mit der Maus setzen.</summary>
    procedure Tick(AIndex: Integer; AChecked: Boolean);
    /// <summary>Ist der Knopf AButton frei?</summary>
    function IsFree(AButton: TAtlasOwnTileButton): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RowsShowWhatATileIs;
    [Test]
    procedure UntouchedSettingsKeepTheirText;
    [Test]
    procedure NewTileStandsInTheListAfterOk;
    [Test]
    procedure ChangeCopyMoveAndRemove;
    [Test]
    procedure TeamTileIsOnlyHiddenAndCopied;
    [Test]
    procedure CheckMarksShowAndHide;
    [Test]
    procedure KeysOfTheList;
    /// <summary>Klick neben die Zeilen: Keine ist mehr markiert, also gilt auch kein Befehl.</summary>
    [Test]
    procedure WithoutSelectionOnlyNewIsFree;
    [Test]
    procedure FullTableAllowsNoNewTile;
    /// <summary>Gespeichertes ist kein JSON: Hinweis statt neuer Kacheln, und „OK“ lässt den Text stehen.</summary>
    [Test]
    procedure UnreadableTilesAllowNoNewTile;
    [Test]
    procedure ListFillsWithTheWindow;
    [Test]
    procedure ButtonsWrapInANarrowRow;
    [Test]
    procedure AfterCloseNothingReachesTheSection;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.IDE.Welcome.Shell.PageAccess;

const
  cPersonal = '[{"id":"bugs","title":"Fehler 2.6","type":"query","connection":"Firma","query":"Offen","saved":"7-1",' +
    '"rows":5,"refresh":5},{"id":"todo","title":"Release","type":"note","text":"eins\nzwei","enabled":false}]';
  cTeam = '[{"id":"links","title":"Team links","type":"links","links":[' +
    '{"caption":"Wiki","url":"https://wiki.example.com"}]}]';

{ TAtlasWelcomeSettingsOwnTilesTests }

procedure TAtlasWelcomeSettingsOwnTilesTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FForm := TForm.CreateNew(nil);
  FForm.ClientWidth := 700;
  FFake := TFakeSettingsSectionHost.Create(FForm);
  FHost := FFake;
  FValues := TFakeSettingsValues.Create;
  FPart := TAtlasWelcomeSettingsOwnTiles.Create(TAtlasPageRules.NewOwnTileTable);
  FPart.OnEdit := Edit;
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.TearDown;
begin
  FreeAndNil(FPart);
  FValues := nil;
  FHost := nil;
  FFake := nil;
  FreeAndNil(FForm);
  FAnswer := '';
  FAsked := Default(TAtlasOwnTile);
  TAtlasStrings.Language := FSaved;
end;

function TAtlasWelcomeSettingsOwnTilesTests.Edit(var ATile: TAtlasOwnTile): Boolean;
begin
  FAsked := ATile;
  Result := FAnswer <> '';
  if Result then
  begin
    ATile.Title := FAnswer;
  end;
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.Load(const APersonal, ATeam: string);
begin
  FValues.WriteString(TAtlasWelcomeSettingsOwnTiles.cItemsKey, APersonal);
  FPart.OnReadTeam :=
    function: string
    begin
      Result := ATeam;
    end;
  FPart.Build(FHost, FForm);
  FForm.HandleNeeded;
  FPart.Load(FValues);
end;

function TAtlasWelcomeSettingsOwnTilesTests.Row(AIndex: Integer): string;
var
  mIndex: Integer;
begin
  Result := '-';
  if FPart.List.Items[AIndex].Checked then
  begin
    Result := 'x';
  end;
  for mIndex := 0 to FPart.List.Items[AIndex].SubItems.Count - 1 do
  begin
    Result := Result + '|' + FPart.List.Items[AIndex].SubItems[mIndex];
  end;
end;

function TAtlasWelcomeSettingsOwnTilesTests.Titles: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to FPart.List.Items.Count - 1 do
  begin
    Result := Result + FPart.List.Items[mIndex].SubItems[0] + ',';
  end;
end;

function TAtlasWelcomeSettingsOwnTilesTests.Stored: TArray<TAtlasOwnTile>;
begin
  FPart.Save(FValues);
  Result := TAtlasOwnTiles.Read(FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cItemsKey),
    TAtlasOwnTileSource.Personal);
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.Tick(AIndex: Integer; AChecked: Boolean);
begin
  FPart.List.Items[AIndex].Checked := AChecked;
end;

function TAtlasWelcomeSettingsOwnTilesTests.IsFree(AButton: TAtlasOwnTileButton): Boolean;
begin
  Result := FPart.Buttons[AButton].Enabled;
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.RowsShowWhatATileIs;
begin
  Load(cPersonal, cTeam);
  Assert.AreEqual(3, Integer(FPart.List.Items.Count));
  Assert.AreEqual('x|Fehler 2.6|Query|Firma · Saved search “Offen”|5 min|Me', Row(0));
  Assert.AreEqual('-|Release|Note|2 lines|–|Me', Row(1));
  Assert.AreEqual('x|Team links|Links|1 entry|–|Project', Row(2));
  Assert.AreEqual('New ▾: Query · Note · Links · Numbers', FPart.NoteLabel.Caption);
  Assert.IsTrue(IsFree(TAtlasOwnTileButton.Edit));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Up), 'erste Zeile gewählt');
  Assert.IsTrue(IsFree(TAtlasOwnTileButton.Down));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.UntouchedSettingsKeepTheirText;
const
  cUnknown = '[ {"id":"x","type":"later","title":"Aus einer neueren Fassung"} ]';
begin
  Load(cUnknown, '');
  FPart.Save(FValues);
  Assert.AreEqual(cUnknown, FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cItemsKey));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Edit), 'leere Liste');
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Copy));
  Assert.IsTrue(IsFree(TAtlasOwnTileButton.New));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.NewTileStandsInTheListAfterOk;
begin
  Load(cPersonal, cTeam);
  FAnswer := '';
  FPart.NewTile(TAtlasOwnTileKind.Numbers);
  Assert.AreEqual('Atlas numbers', FAsked.Title);
  Assert.IsTrue(FAsked.Kind = TAtlasOwnTileKind.Numbers);
  Assert.AreEqual('Fehler 2.6,Release,Team links,', Titles, 'Abbruch');
  Assert.AreEqual(0, FFake.Changes);
  FAnswer := 'Stand';
  FPart.NewTile(TAtlasOwnTileKind.Numbers);
  Assert.AreEqual('Fehler 2.6,Release,Stand,Team links,', Titles);
  Assert.AreEqual(2, FPart.List.SelectedRow, 'neue Kachel gewählt');
  Assert.AreEqual(1, FFake.Changes);
  Assert.AreEqual(3, Integer(Length(Stored)));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.ChangeCopyMoveAndRemove;
begin
  Load(cPersonal, '');
  FAnswer := 'Fehler 2.7';
  FPart.Buttons[TAtlasOwnTileButton.Edit].Click;
  Assert.AreEqual('bugs', FAsked.Id);
  Assert.AreEqual('Fehler 2.7,Release,', Titles);
  FPart.Buttons[TAtlasOwnTileButton.Copy].Click;
  Assert.AreEqual('Fehler 2.7,Copy of Fehler 2.7,Release,', Titles);
  Assert.AreEqual(1, FPart.List.SelectedRow, 'Kopie gewählt');
  FPart.Buttons[TAtlasOwnTileButton.Up].Click;
  Assert.AreEqual('Copy of Fehler 2.7,Fehler 2.7,Release,', Titles);
  FPart.Buttons[TAtlasOwnTileButton.Down].Click;
  FPart.Buttons[TAtlasOwnTileButton.Down].Click;
  Assert.AreEqual('Fehler 2.7,Release,Copy of Fehler 2.7,', Titles);
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Down));
  FPart.Buttons[TAtlasOwnTileButton.Remove].Click;
  Assert.AreEqual('Fehler 2.7,Release,', Titles);
  Assert.AreEqual('Fehler 2.7', Stored[0].Title);
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.TeamTileIsOnlyHiddenAndCopied;
begin
  Load('[]', cTeam);
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Edit));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Remove));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Down));
  Assert.IsTrue(string(FPart.NoteLabel.Caption).Contains('.atlas'), FPart.NoteLabel.Caption);
  FPart.Buttons[TAtlasOwnTileButton.Copy].Click;
  Assert.AreEqual('Copy of Team links,Team links,', Titles);
  Assert.IsTrue(IsFree(TAtlasOwnTileButton.Edit), 'Kopie gehört dem Benutzer');
  Assert.AreEqual(1, Integer(Length(Stored)));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.CheckMarksShowAndHide;
const
  cTeamOff = '[{"id":"off","title":"Aus","type":"numbers","enabled":false},' +
    '{"id":"on","title":"An","type":"numbers"}]';
begin
  Load(cPersonal, cTeamOff);
  Tick(1, True);
  Assert.IsTrue(Stored[1].Enabled);
  Tick(3, False);
  FPart.Save(FValues);
  Assert.AreEqual('atlas.widget.team.on', FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cHiddenKey));
  Tick(2, True);
  Assert.IsFalse(FPart.List.Items[2].Checked, 'in der .atlas abgeschaltet');
  Tick(3, True);
  FPart.Save(FValues);
  Assert.AreEqual('', FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cHiddenKey));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.KeysOfTheList;
var
  mKey: Word;
begin
  Load(cPersonal, cTeam);
  FAnswer := 'Neu';
  mKey := VK_F2;
  FPart.List.OnKeyDown(FPart.List, mKey, []);
  Assert.AreEqual('Neu,Release,Team links,', Titles);
  mKey := VK_DELETE;
  FPart.List.OnKeyDown(FPart.List, mKey, []);
  Assert.AreEqual('Release,Team links,', Titles);
  FPart.List.Items[1].Selected := True;
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Remove));
  mKey := VK_DELETE;
  FPart.List.OnKeyDown(FPart.List, mKey, []);
  Assert.AreEqual('Release,Team links,', Titles, 'Kachel der .atlas');
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.WithoutSelectionOnlyNewIsFree;
var
  mKey: Word;
begin
  Load(cPersonal, cTeam);
  FPart.List.Items[0].Selected := False;
  Assert.IsTrue(IsFree(TAtlasOwnTileButton.New));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Edit));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Copy));
  mKey := VK_DELETE;
  FPart.List.OnKeyDown(FPart.List, mKey, []);
  Assert.AreEqual('Fehler 2.6,Release,Team links,', Titles);
  FPart.List.Items[1].Selected := True;
  Assert.IsTrue(IsFree(TAtlasOwnTileButton.Edit));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.FullTableAllowsNoNewTile;
var
  mTiles: TArray<TAtlasOwnTile>;
  mTile: TAtlasOwnTile;
  mIndex: Integer;
begin
  mTiles := nil;
  for mIndex := 1 to TAtlasOwnTiles.cMaxTiles do
  begin
    mTile := Default(TAtlasOwnTile);
    mTile.Id := 'n' + IntToStr(mIndex);
    mTile.Title := mTile.Id;
    mTile.Kind := TAtlasOwnTileKind.Numbers;
    mTile.Enabled := True;
    mTiles := mTiles + [mTile];
  end;
  Load(TAtlasOwnTiles.ToJson(mTiles), '');
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.New));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Copy));
  Assert.IsTrue(string(FPart.NoteLabel.Caption).Contains('12'), FPart.NoteLabel.Caption);
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.UnreadableTilesAllowNoNewTile;
const
  cBroken = '[{"id":"bugs","title":"Fehler"';
begin
  Load(cBroken, cTeam);
  Assert.AreEqual('Team links,', Titles);
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.New));
  Assert.IsFalse(IsFree(TAtlasOwnTileButton.Copy));
  Assert.IsTrue(string(FPart.NoteLabel.Caption).Contains(TAtlasWelcomeSettingsOwnTiles.cItemsKey),
    FPart.NoteLabel.Caption);
  FAnswer := 'Stand';
  FPart.NewTile(TAtlasOwnTileKind.Numbers);
  FPart.Save(FValues);
  Assert.AreEqual(cBroken, FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cItemsKey));
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.ListFillsWithTheWindow;
begin
  FFake.Ready := False;
  Load(cPersonal, cTeam);
  Assert.AreEqual(2, Integer(Length(Stored)), 'Speichern geht auch ohne Fenster');
  FFake.Ready := True;
  FPart.WindowReady;
  Assert.AreEqual('Fehler 2.6,Release,Team links,', Titles);
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.ButtonsWrapInANarrowRow;
var
  mNew, mDown: Integer;
  mHeight: Integer;
begin
  Load(cPersonal, cTeam);
  FPart.Buttons[TAtlasOwnTileButton.New].Parent.HandleNeeded;
  FPart.WindowReady;
  mNew := FPart.Buttons[TAtlasOwnTileButton.New].Top;
  Assert.AreEqual(mNew, FPart.Buttons[TAtlasOwnTileButton.Down].Top, 'breit in einer Zeile');
  mHeight := FPart.Buttons[TAtlasOwnTileButton.New].Parent.Height;
  FForm.ClientWidth := 300;
  mDown := FPart.Buttons[TAtlasOwnTileButton.Down].Top;
  Assert.IsTrue(mDown > mNew, 'schmal umbrochen');
  Assert.IsTrue(FPart.Buttons[TAtlasOwnTileButton.New].Parent.Height > mHeight, 'Zeile wächst mit');
end;

procedure TAtlasWelcomeSettingsOwnTilesTests.AfterCloseNothingReachesTheSection;
begin
  Load(cPersonal, cTeam);
  FPart.Close;
  FForm.ClientWidth := 300;
  FPart.WindowReady;
  FPart.Save(FValues);
  Assert.AreEqual(cPersonal, FValues.ReadString(TAtlasWelcomeSettingsOwnTiles.cItemsKey));
  Assert.IsNull(FPart.List);
  Assert.AreEqual(0, FFake.Changes);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasWelcomeSettingsOwnTilesTests);

end.
