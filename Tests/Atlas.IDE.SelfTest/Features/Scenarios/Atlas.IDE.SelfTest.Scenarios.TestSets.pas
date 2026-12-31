unit Atlas.IDE.SelfTest.Scenarios.TestSets;

// Hilfe für Tests über die Szenariosätze im Repository (Tests/Ide/Scenarios, #3638, #3926, #4013): Satz laden und die
// Regeln prüfen, die für jeden gelten: ohne Fehler lesbar, Projekt, Dateien und Stellen vorhanden, nur Prüfpunkte, die
// ein Modul anbietet. Keine Testunit.

interface

uses
  Atlas.IDE.SelfTest.Scenarios.Contract;

type
  /// <summary>Prüfungen über einen Satz; jede bricht den Test mit der Kennung des Szenarios ab.</summary>
  TAtlasTestSets = class
  public
    /// <summary>Der Satz ASet („smoke“) aus dem Repository.</summary>
    class function Load(const ASet: string): TAtlasScenarioSet; static;
    /// <summary>Ob AList den Eintrag AText enthält (genau, mit Groß- und Kleinschreibung).</summary>
    class function Listed(const AList: TArray<string>; const AText: string): Boolean; static;
    /// <summary>Der Satz heißt ASet, hat mindestens AMinimum Szenarien, und keins ist ungültig.</summary>
    class procedure AssertReadable(const ASet: string; AMinimum: Integer); static;
    /// <summary>Projekt und Datei jedes Szenarios (ohne Handschritt) liegen im Repository.</summary>
    class procedure AssertFilesExist(const ASet: TAtlasScenarioSet); static;
    /// <summary>Jede Stelle liegt im Text ihrer Datei.</summary>
    class procedure AssertPlacesExist(const ASet: TAtlasScenarioSet); static;
    /// <summary>Schritte und Erwartungen nennen nur Prüfpunkte aus AKnown.</summary>
    class procedure AssertProbesKnown(const ASet: TAtlasScenarioSet; const AKnown: TArray<string>); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DUnitX.TestFramework,
  Atlas.Tests.Files,
  Atlas.IDE.SelfTest.Scenarios.Internals.Paths,
  Atlas.IDE.SelfTest.Scenarios.Internals.Places,
  Atlas.IDE.SelfTest.Scenarios.Internals.Reader;

{ TAtlasTestSets }

class function TAtlasTestSets.Load(const ASet: string): TAtlasScenarioSet;
var
  mFile, mName: string;
begin
  mName := Format('Ide/Scenarios/%s.json', [ASet]);
  mFile := TTestData.Path(mName);
  Assert.IsTrue(mFile <> '', Format('Tests/%s nicht gefunden', [mName]));
  Result := TAtlasScenarioReader.ReadFile(mFile);
end;

class function TAtlasTestSets.Listed(const AList: TArray<string>; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or (mItem = AText);
  end;
end;

class procedure TAtlasTestSets.AssertReadable(const ASet: string; AMinimum: Integer);
var
  mSet: TAtlasScenarioSet;
  mScenario: TAtlasScenario;
begin
  mSet := Load(ASet);
  Assert.AreEqual(ASet, mSet.Id);
  Assert.IsTrue(Length(mSet.Scenarios) >= AMinimum, 'zu wenige Szenarien: ' + IntToStr(Length(mSet.Scenarios)));
  for mScenario in mSet.Scenarios do
  begin
    Assert.AreEqual('', mScenario.Invalid, mScenario.Id + ': ' + mScenario.Invalid);
  end;
end;

class procedure TAtlasTestSets.AssertFilesExist(const ASet: TAtlasScenarioSet);
var
  mScenario: TAtlasScenario;
begin
  for mScenario in ASet.Scenarios do
  begin
    if mScenario.Manual then
    begin
      Continue;
    end;
    Assert.IsTrue(TFile.Exists(TAtlasScenarioPaths.ProjectPath(mScenario)),
      mScenario.Id + ': Projekt fehlt: ' + TAtlasScenarioPaths.ProjectPath(mScenario));
    Assert.IsTrue(TFile.Exists(TAtlasScenarioPaths.FilePath(mScenario)),
      mScenario.Id + ': Datei fehlt: ' + TAtlasScenarioPaths.FilePath(mScenario));
  end;
end;

class procedure TAtlasTestSets.AssertPlacesExist(const ASet: TAtlasScenarioSet);
var
  mScenario: TAtlasScenario;
  mText: string;
  mLine, mCharacter: Integer;
begin
  for mScenario in ASet.Scenarios do
  begin
    if mScenario.Manual or (mScenario.Place.Kind = TAtlasScenarioPlaceKind.None) then
    begin
      Continue;
    end;
    mText := TFile.ReadAllText(TAtlasScenarioPaths.FilePath(mScenario), TEncoding.UTF8);
    Assert.IsTrue(TAtlasScenarioPlaces.Resolve(mScenario.Place, mText, mLine, mCharacter),
      mScenario.Id + ': Stelle nicht im Text von ' + mScenario.FileName);
  end;
end;

/// <summary>AProbe steht in AKnown; ein leerer Name (Schritt ohne Prüfpunkt) zählt nicht.</summary>
procedure AssertProbe(const AScenario: TAtlasScenario; const AProbe: string; const AKnown: TArray<string>);
begin
  Assert.IsTrue((AProbe = '') or TAtlasTestSets.Listed(AKnown, AProbe),
    Format('%s: unbekannter Prüfpunkt %s', [AScenario.Id, AProbe]));
end;

class procedure TAtlasTestSets.AssertProbesKnown(const ASet: TAtlasScenarioSet; const AKnown: TArray<string>);
var
  mScenario: TAtlasScenario;
  mStep: TAtlasScenarioStep;
  mExpectation: TAtlasScenarioExpectation;
begin
  for mScenario in ASet.Scenarios do
  begin
    for mStep in mScenario.Steps do
    begin
      AssertProbe(mScenario, mStep.Condition.Probe, AKnown);
    end;
    for mExpectation in mScenario.Expectations do
    begin
      AssertProbe(mScenario, mExpectation.Condition.Probe, AKnown);
    end;
  end;
end;

end.
