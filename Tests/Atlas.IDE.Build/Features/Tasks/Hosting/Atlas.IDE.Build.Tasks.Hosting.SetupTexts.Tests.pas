unit Atlas.IDE.Build.Tasks.Hosting.SetupTexts.Tests;

// Tests für die Texte der Projektaufgaben-Einrichtung (#2298) in beiden Sprachen: Dialog, Knopf-Aufschrift, Fundorte
// und Meldungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Contract.Setup,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupTextsTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FSetup: IAtlasTaskSetup;
    FRoot: string;
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DialogTextsCarryBothLanguages;
    [Test]
    procedure TextsAreWordedInBothLanguages;
    [Test]
    procedure ResultLinesNameTheOutcome;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Tasks.Contract,
  Atlas.IDE.Build.Tasks.Hosting.SetupTexts,
  Atlas.IDE.Build.Tasks.Providers.Setup;

{ TAtlasTaskSetupTextsTests }

procedure TAtlasTaskSetupTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  FFake := TAtlasTaskSetupFake.Create;
  FSetup := TAtlasTaskSetup.Create;
  FRoot := TAtlasTaskSetupFake.Root('atlas');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-A.ps1'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-B.ps1'), 'param([Parameter(Mandatory)]$X)');
end;

procedure TAtlasTaskSetupTextsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FSetup := nil;
  FreeAndNil(FFake);
  FRoot := '';
end;

procedure TAtlasTaskSetupTextsTests.DialogTextsCarryBothLanguages;
var
  mPlan: TAtlasTaskSetupPlan;
  mTexts: TAtlasTaskSetupDialogTexts;
begin
  mPlan := FSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  TAtlasStrings.Language := TAtlasLanguage.German;
  mTexts := TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, FSetup);
  Assert.AreEqual('Befehl', mTexts.ColumnCommand);
  Assert.AreEqual('Abbrechen', mTexts.Cancel);
  Assert.AreEqual('Vorschau JSON', mTexts.PreviewShow);
  Assert.AreEqual(1, Integer(Length(mTexts.TargetCaptions)));
  Assert.AreEqual('atlas.json neben App.dproj', mTexts.TargetCaptions[0]);
  Assert.AreEqual('4 Aufgaben anlegen', mTexts.CreateCaption(4));
  Assert.AreEqual('check', mTexts.GroupName(TAtlasTaskGroup.Check));
  Assert.AreEqual('pwsh', mTexts.MatcherName(TAtlasTaskMatcherKind.Pwsh));
  Assert.AreEqual('gibt es schon', mTexts.Note(mPlan.Candidates[0], False));
  Assert.AreEqual('', mTexts.Note(mPlan.Candidates[0], True));
  Assert.AreEqual('braucht Parameter', mTexts.Note(mPlan.Candidates[1], True));
  TAtlasStrings.Language := TAtlasLanguage.English;
  mTexts := TAtlasTaskSetupTexts.ForDialog(mPlan.Targets, FSetup);
  Assert.AreEqual('Command', mTexts.ColumnCommand);
  Assert.AreEqual('Cancel', mTexts.Cancel);
  Assert.AreEqual('atlas.json next to App.dproj', mTexts.TargetCaptions[0]);
  Assert.AreEqual('Create 4 tasks', mTexts.CreateCaption(4));
  Assert.AreEqual('already exists', mTexts.Note(mPlan.Candidates[0], False));
end;

procedure TAtlasTaskSetupTextsTests.TextsAreWordedInBothLanguages;
var
  mLanguage: TAtlasLanguage;
  mId: TAtlasTaskSetupTextId;
  mLocations: TAtlasTaskLocations;
begin
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    TAtlasStrings.Language := mLanguage;
    for mId := Low(TAtlasTaskSetupTextId) to High(TAtlasTaskSetupTextId) do
    begin
      Assert.IsTrue(TAtlasTaskSetupTexts.Text(mId) <> '', 'Text fehlt');
    end;
  end;
  SetLength(mLocations, 2);
  mLocations[0].Name := 'Tools/';
  mLocations[0].Count := 15;
  mLocations[1].Name := '.github/workflows/ci.yml';
  mLocations[1].Count := 1;
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Gefunden in Tools/ (15) und .github/workflows/ci.yml (1)', TAtlasTaskSetupTexts.FoundIn(mLocations));
  Assert.AreEqual('1 Aufgabe anlegen', TAtlasTaskSetupTexts.CreateCaption(1));
  Assert.AreEqual('4 Aufgaben anlegen', TAtlasTaskSetupTexts.CreateCaption(4));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Found in Tools/ (15) and .github/workflows/ci.yml (1)', TAtlasTaskSetupTexts.FoundIn(mLocations));
  Assert.AreEqual('Create 4 tasks', TAtlasTaskSetupTexts.CreateCaption(4));
end;

procedure TAtlasTaskSetupTextsTests.ResultLinesNameTheOutcome;
var
  mResult: TAtlasTaskSetupResult;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mResult := Default(TAtlasTaskSetupResult);
  mResult.FileName := 'atlas.json';
  mResult.Succeeded := True;
  mResult.Written := TArray<string>.Create('A', 'B');
  mResult.Skipped := TArray<string>.Create('C');
  Assert.AreEqual('2 Projektaufgaben in atlas.json angelegt. Schon vorhanden und unverändert: C',
    TAtlasTaskSetupTexts.ResultLine(mResult));
  mResult.Written := TArray<string>.Create('A');
  mResult.Skipped := nil;
  Assert.AreEqual('Eine Projektaufgabe in atlas.json angelegt.', TAtlasTaskSetupTexts.ResultLine(mResult));
  mResult.Written := nil;
  Assert.AreEqual('Alle gefundenen Aufgaben gibt es schon.', TAtlasTaskSetupTexts.ResultLine(mResult));
  mResult.Succeeded := False;
  mResult.JsonError := TAtlasTaskJsonError.Syntax;
  mResult.JsonPosition := 12;
  Assert.AreEqual('atlas.json ist kein gültiges JSON (Stelle 12); nichts geändert.',
    TAtlasTaskSetupTexts.ResultLine(mResult));
  mResult.JsonError := TAtlasTaskJsonError.None;
  mResult.FileError := 'Zugriff verweigert';
  Assert.AreEqual('atlas.json konnte nicht geschrieben werden: Zugriff verweigert',
    TAtlasTaskSetupTexts.ResultLine(mResult));
  mResult.Unreadable := True;
  Assert.AreEqual('atlas.json lässt sich nicht lesen; nichts geändert.', TAtlasTaskSetupTexts.ResultLine(mResult));
end;

end.
