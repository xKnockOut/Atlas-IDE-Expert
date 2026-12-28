unit Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownTexts.Tests;

// Tests für die Texte von „Bedingung beim Halt zerlegen“ (#3927): Wortlaut in beiden Sprachen, jedes Feld des
// Vertrags belegt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConditionStringsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure German;
    [Test]
    procedure English;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.ConditionBreakdown,
  Atlas.IDE.Debugger.Debug.Hosting.ConditionBreakdownTexts;

/// <summary>Alle Texte des Vertrags, mit „|“ getrennt.</summary>
function Joined(const ATexts: TAtlasConditionTexts): string;
begin
  Result := string.Join('|', TArray<string>.Create(ATexts.ResultCaption, ATexts.SelectorCaption, ATexts.Open,
    ATexts.NotNeeded, ATexts.NotEvaluated, ATexts.Evaluate, ATexts.Unavailable, ATexts.More));
end;

{ TAtlasConditionStringsTests }

procedure TAtlasConditionStringsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
end;

procedure TAtlasConditionStringsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasConditionStringsTests.German;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Ergebnis: %s|Auswahl: %s|offen|nicht nötig|Aufruf, nicht ausgewertet|auswerten|' +
    'nicht verfügbar|%d weitere Teile zeigen', Joined(TAtlasConditionStrings.All));
end;

procedure TAtlasConditionStringsTests.English;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Result: %s|Selector: %s|open|not needed|Call, not evaluated|evaluate|' +
    'not available|Show %d more parts', Joined(TAtlasConditionStrings.All));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConditionStringsTests);

end.
