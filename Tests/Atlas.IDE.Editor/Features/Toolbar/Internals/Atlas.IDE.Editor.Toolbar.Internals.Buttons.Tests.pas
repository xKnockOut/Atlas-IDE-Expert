unit Atlas.IDE.Editor.Toolbar.Internals.Buttons.Tests;

// Knöpfe der Editorleiste (TAtlasToolbarButtons): welche Einträge aus der Belegung da sind, Beschriftung, Tooltip
// mit Taste, Abschnittsknöpfe, Zustand aus den Diensten und der Hinweis zum Rücksprung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasToolbarButtonsTests = class
  private
    FLanguage: TAtlasLanguage;
    FHooks: TAtlasToolbarHooks;
    FSections: IAtlasToolbarSections;
    FReads: Integer;
    /// <summary>Knöpfe zur Belegung AItems mit dem Cursor in Zeile ALine der Unit.</summary>
    function Entries(const AItems: string; ALine: Integer = 0): TArray<TAtlasToolbarEntry>;
    /// <summary>Der einzige Knopf der Belegung AId.</summary>
    function Entry(const AId: string; ALine: Integer = 0): TAtlasToolbarEntry;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure UnknownCommandsAreMissing;
    [Test]
    procedure CaptionWithoutPrefixAndKeyInHint;
    [Test]
    procedure LeadingSectionsArePinned;
    [Test]
    procedure SectionButtonShowsCurrentSection;
    [Test]
    procedure MissingSectionIsDisabledWithReason;
    [Test]
    procedure UsesHintNamesOtherClause;
    [Test]
    procedure NoSectionsWithoutFile;
    [Test]
    procedure FindingsGiveDotAndCount;
    [Test]
    procedure HistoryEnablesBackAndForward;
    [Test]
    procedure CommandsAreReadOnlyOnDemand;
    [Test]
    procedure ReturnHintNamesLineAndMethod;
    [Test]
    procedure CommandInfosEndWithPalette;
    [Test]
    procedure WorksWithoutHooks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Settings.ToolbarItems,
  Atlas.IDE.Editor.Toolbar.Internals.Sections,
  Atlas.IDE.Editor.Toolbar.Internals.Buttons;

const
  cFile = 'C:\Projekt\Unit1.pas';
  cUnit = 'unit Unit1;'#10'interface'#10'uses A;'#10'implementation'#10'end.';
  cFormat = 'Atlas.FormatCode';

function Command(const AId, ACaption: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
end;

{ TAtlasToolbarButtonsTests }

procedure TAtlasToolbarButtonsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FReads := 0;
  FHooks := Default(TAtlasToolbarHooks);
  FHooks.Commands :=
    function: TArray<TAtlasCommand>
    begin
      Inc(FReads);
      Result := [Command(cFormat, 'Atlas: Code formatieren'), Command('Atlas.ProblemsWindow', 'Probleme'),
        Command('Atlas.NavBack', 'Zurück'), Command('Atlas.NavForward', 'Vor'),
        Command(TAtlasToolbarItems.cGotoInterface, 'Zum interface-Teil'),
        Command(TAtlasToolbarItems.cGotoImplementation, 'Zum implementation-Teil'),
        Command(TAtlasToolbarItems.cGotoUses, 'Zur uses-Klausel'),
        Command(TAtlasToolbarItems.cGotoInitialization, 'Zur initialization')];
    end;
  FHooks.ShortCuts :=
    function: TFunc<string, string>
    begin
      Result :=
        function(AId: string): string
        begin
          Result := '';
          if (AId = cFormat) or (AId = TAtlasToolbarItems.cGotoUses) then
          begin
            Result := 'Strg+D';
          end;
        end;
    end;
  FSections := TAtlasToolbarSections.Create;
  FSections.Read(cFile, cUnit, 1);
end;

procedure TAtlasToolbarButtonsTests.TearDown;
begin
  FHooks := Default(TAtlasToolbarHooks);
  FSections := nil;
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasToolbarButtonsTests.Entries(const AItems: string; ALine: Integer): TArray<TAtlasToolbarEntry>;
var
  mButtons: IAtlasToolbarButtons;
begin
  mButtons := TAtlasToolbarButtons.Create(FHooks, FSections);
  mButtons.ReadCommands;
  Result := mButtons.Entries(AItems, cFile, ALine, 0);
end;

function TAtlasToolbarButtonsTests.Entry(const AId: string; ALine: Integer): TAtlasToolbarEntry;
var
  mEntries: TArray<TAtlasToolbarEntry>;
begin
  mEntries := Entries(AId, ALine);
  Assert.AreEqual(1, Integer(Length(mEntries)), AId);
  Result := mEntries[0];
end;

procedure TAtlasToolbarButtonsTests.UnknownCommandsAreMissing;
var
  mEntries: TArray<TAtlasToolbarEntry>;
begin
  mEntries := Entries('Atlas.Unbekannt,' + cFormat + ',|,' + TAtlasToolbarItems.cCommandPalette);
  Assert.AreEqual(3, Integer(Length(mEntries)));
  Assert.AreEqual(cFormat, mEntries[0].Id);
  Assert.IsTrue(TAtlasToolbarItems.IsSeparator(mEntries[1].Id), 'Trennstrich');
  Assert.IsFalse(mEntries[1].Enabled);
  Assert.AreEqual('Befehlspalette', mEntries[2].Caption, 'die Palette ist kein Palettenbefehl');
end;

procedure TAtlasToolbarButtonsTests.CaptionWithoutPrefixAndKeyInHint;
var
  mEntry: TAtlasToolbarEntry;
begin
  mEntry := Entry(cFormat);
  Assert.AreEqual('Code formatieren', mEntry.Caption);
  Assert.AreEqual('Code formatieren (Strg+D)', mEntry.Hint);
  Assert.IsTrue(mEntry.Enabled);
  Assert.AreEqual('Zurück', Entry('Atlas.NavBack').Hint, 'ohne Taste nur der Name');
end;

procedure TAtlasToolbarButtonsTests.LeadingSectionsArePinned;
var
  mEntries: TArray<TAtlasToolbarEntry>;
begin
  mEntries := Entries('Atlas.GotoInterface,Atlas.GotoImplementation,' + cFormat);
  Assert.IsTrue(mEntries[0].Pinned);
  Assert.IsTrue(mEntries[1].Pinned);
  Assert.IsFalse(mEntries[2].Pinned);
end;

procedure TAtlasToolbarButtonsTests.SectionButtonShowsCurrentSection;
begin
  Assert.IsTrue(Entry(TAtlasToolbarItems.cGotoInterface, 1).Pressed);
  Assert.IsFalse(Entry(TAtlasToolbarItems.cGotoImplementation, 1).Pressed);
  Assert.IsTrue(Entry(TAtlasToolbarItems.cGotoImplementation, 3).Pressed);
end;

procedure TAtlasToolbarButtonsTests.MissingSectionIsDisabledWithReason;
var
  mEntry: TAtlasToolbarEntry;
begin
  mEntry := Entry(TAtlasToolbarItems.cGotoInitialization);
  Assert.IsFalse(mEntry.Enabled);
  Assert.AreEqual('Atlas: „Zur initialization“ – diese Datei hat keinen solchen Abschnitt.', mEntry.Hint);
  FSections.Read('C:\Projekt\P.dpr', 'program P;'#10'begin'#10'end.', 1);
  mEntry := Entry(TAtlasToolbarItems.cGotoInterface);
  Assert.IsFalse(mEntry.Enabled);
  Assert.IsFalse(mEntry.Pressed);
  Assert.AreEqual('Diese Datei hat keinen interface-/implementation-Teil', mEntry.Hint);
end;

procedure TAtlasToolbarButtonsTests.UsesHintNamesOtherClause;
begin
  Assert.AreEqual('Zur uses-Klausel (implementation) (Strg+D)', Entry(TAtlasToolbarItems.cGotoUses, 2).Hint);
  Assert.AreEqual('Zur uses-Klausel (Strg+D)', Entry(TAtlasToolbarItems.cGotoUses, 1).Hint, 'außerhalb der Klausel');
end;

procedure TAtlasToolbarButtonsTests.NoSectionsWithoutFile;
begin
  FSections.Forget;
  Assert.IsFalse(Entry(TAtlasToolbarItems.cGotoInterface).Enabled);
end;

procedure TAtlasToolbarButtonsTests.FindingsGiveDotAndCount;
var
  mFindings: Integer;
  mEntry: TAtlasToolbarEntry;
begin
  mFindings := 3;
  FHooks.FindingsOf :=
    function(AFileName: string): Integer
    begin
      Result := mFindings;
    end;
  mEntry := Entry('Atlas.ProblemsWindow');
  Assert.IsTrue(mEntry.Dot);
  Assert.AreEqual('Probleme · 3 Befunde', mEntry.Hint);
  mFindings := 0;
  mEntry := Entry('Atlas.ProblemsWindow');
  Assert.IsFalse(mEntry.Dot);
  Assert.AreEqual('Probleme', mEntry.Hint);
end;

procedure TAtlasToolbarButtonsTests.HistoryEnablesBackAndForward;
begin
  FHooks.CanGoBack :=
    function: Boolean
    begin
      Result := False;
    end;
  FHooks.CanGoForward :=
    function: Boolean
    begin
      Result := True;
    end;
  Assert.IsFalse(Entry('Atlas.NavBack').Enabled);
  Assert.IsTrue(Entry('Atlas.NavForward').Enabled);
end;

procedure TAtlasToolbarButtonsTests.CommandsAreReadOnlyOnDemand;
var
  mButtons: IAtlasToolbarButtons;
begin
  mButtons := TAtlasToolbarButtons.Create(FHooks, FSections);
  Assert.AreEqual(0, Integer(Length(mButtons.Entries(cFormat, cFile, 0, 0))), 'noch nicht gelesen');
  mButtons.ReadCommands;
  mButtons.Entries(cFormat, cFile, 0, 0);
  Assert.AreEqual(1, Integer(Length(mButtons.Entries(cFormat, cFile, 0, 0))));
  Assert.AreEqual(1, FReads, 'nicht je Knopf und Takt');
end;

procedure TAtlasToolbarButtonsTests.ReturnHintNamesLineAndMethod;
var
  mButtons: IAtlasToolbarButtons;
  mPoint: TAtlasReturnPoint;
begin
  mButtons := TAtlasToolbarButtons.Create(FHooks, FSections);
  mPoint := Default(TAtlasReturnPoint);
  mPoint.Line := 213;
  Assert.AreEqual('Zurück zu Zeile 214', mButtons.ReturnHint(mPoint));
  mPoint.Context := 'TfrmKunde.Laden';
  Assert.AreEqual('Zurück zu Zeile 214 · TfrmKunde.Laden', mButtons.ReturnHint(mPoint));
end;

procedure TAtlasToolbarButtonsTests.CommandInfosEndWithPalette;
var
  mButtons: IAtlasToolbarButtons;
  mInfos: TArray<TAtlasToolbarCommandInfo>;
begin
  mButtons := TAtlasToolbarButtons.Create(FHooks, FSections);
  mInfos := mButtons.CommandInfos;
  Assert.AreEqual(9, Integer(Length(mInfos)));
  Assert.AreEqual('Code formatieren', mInfos[0].Caption);
  Assert.AreEqual(TAtlasToolbarItems.cCommandPalette, mInfos[8].Id);
end;

procedure TAtlasToolbarButtonsTests.WorksWithoutHooks;
begin
  FHooks := Default(TAtlasToolbarHooks);
  Assert.AreEqual('Befehlspalette', Entry(TAtlasToolbarItems.cCommandPalette).Hint);
  Assert.AreEqual(0, Integer(Length(Entries(cFormat))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasToolbarButtonsTests);

end.
