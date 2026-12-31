unit Atlas.IDE.Build.Tasks.Setup.Model.Tests;

// Tests für den Stand des Dialogs „Projektaufgaben einrichten“ (#2298) und die Texte der Einrichtung in beiden
// Sprachen: Vorauswahl, geänderte Gruppe und Muster, vorhandene Namen, Vorschau, Knopf-Aufschrift, Meldungen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Tasks.Setup.Fakes;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTaskSetupModelTests = class
  private
    FFake: TAtlasTaskSetupFake;
    FRoot: string;
    FLanguage: TAtlasLanguage;
    function NewModel(const AExisting: TArray<string>): TObject;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PreselectionTakesNewChecksTestsAndBuilds;
    [Test]
    procedure ExistingNamesCannotBeChecked;
    [Test]
    procedure EditedGroupAndMatcherGoIntoTheSelection;
    [Test]
    procedure BeforeBuildNeedsASelectedCheck;
    [Test]
    procedure TargetStaysInRange;
    [Test]
    procedure PreviewFollowsTheSelection;
    [Test]
    procedure ModelWorksThroughTheContract;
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
  Atlas.IDE.Build.Tasks.Setup.Contract,
  Atlas.IDE.Build.Tasks.Setup.Candidates,
  Atlas.IDE.Build.Tasks.Setup.Flow,
  Atlas.IDE.Build.Tasks.Internals.Setup.Json,
  Atlas.IDE.Build.Tasks.Setup.Model,
  Atlas.IDE.Build.Tasks.Setup.Texts;

procedure TAtlasTaskSetupModelTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  FFake := TAtlasTaskSetupFake.Create;
  FRoot := TAtlasTaskSetupFake.Root('atlas');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-A.ps1'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Check-B.ps1'), 'param([Parameter(Mandatory)]$X)');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Test-C.py'), '');
  FFake.Add(TAtlasTaskSetupFake.Path(FRoot, 'Tools/Update-D.ps1'), '');
end;

procedure TAtlasTaskSetupModelTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FreeAndNil(FFake);
  FRoot := '';
end;

function TAtlasTaskSetupModelTests.NewModel(const AExisting: TArray<string>): TObject;
begin
  Result := TAtlasTaskSetupModel.Create(TAtlasTaskSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '',
    AExisting, FFake.Files));
end;

procedure TAtlasTaskSetupModelTests.PreselectionTakesNewChecksTestsAndBuilds;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    Assert.AreEqual(4, Integer(mModel.Count));
    Assert.IsTrue(mModel.Checked(0), 'Check-A');
    Assert.IsFalse(mModel.Checked(1), 'Check-B hat Pflichtparameter');
    Assert.IsTrue(mModel.Checked(2), 'Test-C');
    Assert.IsFalse(mModel.Checked(3), 'Update-D ist other');
    Assert.AreEqual(2, mModel.SelectedCount);
    Assert.IsTrue(mModel.CanApply);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.ExistingNamesCannotBeChecked;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(TArray<string>.Create('check-a')) as TAtlasTaskSetupModel;
  try
    Assert.IsFalse(mModel.IsNew(0));
    Assert.IsFalse(mModel.Checked(0));
    mModel.SetChecked(0, True);
    Assert.IsFalse(mModel.Checked(0));
    mModel.SetChecked(1, True);
    Assert.IsTrue(mModel.Checked(1));
    Assert.AreEqual(2, mModel.SelectedCount);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.EditedGroupAndMatcherGoIntoTheSelection;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    mModel.SetGroup(0, TAtlasTaskGroup.Build);
    mModel.SetMatcher(0, TAtlasTaskMatcherKind.None);
    Assert.IsTrue(mModel.Selected[0].Group = TAtlasTaskGroup.Build);
    Assert.IsTrue(mModel.Selected[0].Matcher = TAtlasTaskMatcherKind.None);
    // Die Suche selbst bleibt unverändert.
    Assert.IsTrue(mModel.Plan.Candidates[0].Group = TAtlasTaskGroup.Check);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.BeforeBuildNeedsASelectedCheck;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    Assert.IsTrue(mModel.HasSelectedCheck);
    mModel.SetChecked(0, False);
    Assert.IsFalse(mModel.HasSelectedCheck, 'nur noch Test-C');
    mModel.SetGroup(2, TAtlasTaskGroup.Check);
    Assert.IsTrue(mModel.HasSelectedCheck);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.TargetStaysInRange;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    mModel.Target := 5;
    Assert.AreEqual(0, mModel.Target);
    mModel.Target := -1;
    Assert.AreEqual(0, mModel.Target);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.PreviewFollowsTheSelection;
var
  mModel: TAtlasTaskSetupModel;
begin
  mModel := NewModel(nil) as TAtlasTaskSetupModel;
  try
    Assert.IsTrue(Pos('"name": "Check-A"', mModel.Preview) > 0);
    Assert.IsFalse(Pos('"name": "Update-D"', mModel.Preview) > 0);
    mModel.SetChecked(3, True);
    Assert.IsTrue(Pos('"name": "Update-D"', mModel.Preview) > 0);
    Assert.IsFalse(Pos('beforeBuild', mModel.Preview) > 0);
    mModel.BeforeBuildWarn := True;
    Assert.IsTrue(Pos('"beforeBuild": "warn"', mModel.Preview) > 0);
    mModel.SetChecked(0, False);
    mModel.SetChecked(2, False);
    mModel.SetChecked(3, False);
    Assert.AreEqual('', mModel.Preview);
    Assert.IsFalse(mModel.CanApply);
  finally
    mModel.Free;
  end;
end;

procedure TAtlasTaskSetupModelTests.ModelWorksThroughTheContract;
var
  mModel: IAtlasTaskSetupModel;
begin
  mModel := TAtlasTaskSetupModel.Create(TAtlasTaskSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil,
    FFake.Files));
  Assert.AreEqual(4, Integer(mModel.Count));
  Assert.AreEqual(2, mModel.SelectedCount);
  Assert.AreEqual(0, mModel.Target);
  mModel.Target := 3;
  Assert.AreEqual(0, mModel.Target, 'ein Ziel außerhalb bleibt ohne Wirkung');
  Assert.IsFalse(mModel.BeforeBuildWarn);
  Assert.IsTrue(Pos('"beforeBuild"', mModel.Preview) = 0);
  mModel.BeforeBuildWarn := True;
  Assert.IsTrue(mModel.BeforeBuildWarn);
  Assert.IsTrue(Pos('"beforeBuild": "warn"', mModel.Preview) > 0);
  mModel.SetGroup(0, TAtlasTaskGroup.Other);
  Assert.IsTrue(mModel.Candidate(0).Group = TAtlasTaskGroup.Other);
  Assert.IsFalse(mModel.HasSelectedCheck, 'Check-A ist jetzt other, Test-C ist test');
end;

procedure TAtlasTaskSetupModelTests.DialogTextsCarryBothLanguages;
var
  mPlan: TAtlasTaskSetupPlan;
  mTexts: TAtlasTaskSetupDialogTexts;
begin
  mPlan := TAtlasTaskSetup.Scan(TAtlasTaskSetupFake.Path(FRoot, 'App.dproj'), '', nil, FFake.Files);
  TAtlasStrings.Language := TAtlasLanguage.German;
  mTexts := TAtlasTaskSetupTexts.ForDialog(mPlan.Targets);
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
  mTexts := TAtlasTaskSetupTexts.ForDialog(mPlan.Targets);
  Assert.AreEqual('Command', mTexts.ColumnCommand);
  Assert.AreEqual('Cancel', mTexts.Cancel);
  Assert.AreEqual('atlas.json next to App.dproj', mTexts.TargetCaptions[0]);
  Assert.AreEqual('Create 4 tasks', mTexts.CreateCaption(4));
  Assert.AreEqual('already exists', mTexts.Note(mPlan.Candidates[0], False));
end;

procedure TAtlasTaskSetupModelTests.TextsAreWordedInBothLanguages;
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

procedure TAtlasTaskSetupModelTests.ResultLinesNameTheOutcome;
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
