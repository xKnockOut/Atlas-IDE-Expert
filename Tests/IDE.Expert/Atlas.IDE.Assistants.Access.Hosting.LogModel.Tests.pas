unit Atlas.IDE.Assistants.Access.Hosting.LogModel.Tests;

// Ansichtsmodell des KI-Protokolls (#2049, #2616): Filter je Assistent in der Reihenfolge des ersten Eintrags,
// Farben je Nummer aus den Platzhaltern der Palette, unbekannte Herkunft gedämpft.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAssistantsLogModelTests = class
  public
    [Test]
    procedure FiltersByAssistant;
    [Test]
    procedure ColorsRepeatAfterThePalette;
    [Test]
    procedure ColorsComeFromThePalette;
  end;

implementation

uses
  Atlas.Plugin.Style.Palette,
  Atlas.Text.AssistantOrigin,
  Atlas.IDE.Assistants.Access.Contract.Log,
  Atlas.IDE.Assistants.Access.Hosting.LogModel;

function Entry(const AFileName, AClient, ASession: string): TAtlasAssistantsLogEntry;
begin
  Result := Default(TAtlasAssistantsLogEntry);
  Result.FileName := AFileName;
  Result.Client := AClient;
  Result.Session := ASession;
end;

{ TAtlasAssistantsLogModelTests }

procedure TAtlasAssistantsLogModelTests.FiltersByAssistant;
var
  mEntries: TArray<TAtlasAssistantsLogEntry>;
  mAssistants: TArray<TAtlasAssistantOrigin>;
begin
  // Älterer Server ohne Herkunft im letzten Eintrag.
  mEntries := TArray<TAtlasAssistantsLogEntry>.Create(Entry('A.pas', 'Assistent A', '3f2a'),
    Entry('P.dproj', 'Assistent B', 'a91b'), Entry('B.pas', 'Assistent A', '3f2a'), Entry('C.pas', '', ''));
  mAssistants := TAtlasLogFilter.AssistantsIn(mEntries);
  Assert.AreEqual(3, Integer(Length(mAssistants)));
  Assert.AreEqual('Assistent A', mAssistants[0].Client);
  Assert.AreEqual('a91b', mAssistants[1].Session);
  Assert.IsFalse(mAssistants[2].IsKnown);
  Assert.AreEqual(2, Integer(Length(TAtlasLogFilter.OfAssistant(mEntries, mAssistants[0]))));
  Assert.AreEqual('P.dproj', TAtlasLogFilter.OfAssistant(mEntries, mAssistants[1])[0].FileName);
  Assert.AreEqual('C.pas', TAtlasLogFilter.OfAssistant(mEntries, mAssistants[2])[0].FileName);
end;

procedure TAtlasAssistantsLogModelTests.ColorsRepeatAfterThePalette;
begin
  Assert.AreEqual(0, TAtlasAssistantColors.ColorIndex(0, 6));
  Assert.AreEqual(5, TAtlasAssistantColors.ColorIndex(5, 6));
  Assert.AreEqual(0, TAtlasAssistantColors.ColorIndex(6, 6));
  Assert.AreEqual(-1, TAtlasAssistantColors.ColorIndex(3, 0));
  Assert.AreEqual(-1, TAtlasAssistantColors.ColorIndex(-1, 6));
end;

procedure TAtlasAssistantsLogModelTests.ColorsComeFromThePalette;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasColors.Light;
  Assert.AreEqual(Cardinal(mColors.Muted), Cardinal(TAtlasAssistantColors.ColorOf(-1, mColors)));
  Assert.AreEqual(Cardinal(mColors.Placeholders[0]), Cardinal(TAtlasAssistantColors.ColorOf(0, mColors)));
  Assert.AreEqual(Cardinal(mColors.Placeholders[1]), Cardinal(TAtlasAssistantColors.ColorOf(1, mColors)));
  Assert.AreNotEqual(Cardinal(TAtlasAssistantColors.ColorOf(0, mColors)),
    Cardinal(TAtlasAssistantColors.ColorOf(1, mColors)));
  Assert.AreEqual(Cardinal(mColors.Placeholders[0]),
    Cardinal(TAtlasAssistantColors.ColorOf(Length(mColors.Placeholders), mColors)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAssistantsLogModelTests);

end.
