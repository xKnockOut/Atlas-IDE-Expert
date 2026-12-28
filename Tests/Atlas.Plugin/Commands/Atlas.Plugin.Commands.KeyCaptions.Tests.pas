unit Atlas.Plugin.Commands.KeyCaptions.Tests;

// Namen der Atlas-Funktionen mit Taste (#520): je Funktion ein eigener, nicht leerer Name ohne „:“ und „…“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasKeyCaptionsTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FunctionCaptionsWithoutPunctuation;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Commands.KeyCaptions;

var
  Language: TAtlasLanguage;

/// <summary>Jede Funktion hat eine eigene, nicht leere Beschriftung ohne Doppelpunkt oder Auslassung.</summary>
procedure AssertCaptionsPlainAndUnique;
var
  mFunc, mOther: TAtlasKeyFunction;
  mCaption: string;
begin
  for mFunc := Low(TAtlasKeyFunction) to High(TAtlasKeyFunction) do
  begin
    mCaption := TAtlasKeyCaptions.FunctionCaption(mFunc);
    Assert.AreNotEqual('', mCaption);
    Assert.IsFalse(mCaption.EndsWith(':') or mCaption.EndsWith('…'), mCaption);
    // Jede Funktion hat ihren eigenen Namen: Eine neue Funktion ohne eigenen Zweig fiele hier auf.
    for mOther := Low(TAtlasKeyFunction) to High(TAtlasKeyFunction) do
    begin
      if mOther <> mFunc then
      begin
        Assert.AreNotEqual(mCaption, TAtlasKeyCaptions.FunctionCaption(mOther), mCaption);
      end;
    end;
  end;
end;

{ TAtlasKeyCaptionsTests }

procedure TAtlasKeyCaptionsTests.Setup;
begin
  Language := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasKeyCaptionsTests.TearDown;
begin
  TAtlasStrings.Language := Language;
end;

procedure TAtlasKeyCaptionsTests.FunctionCaptionsWithoutPunctuation;
begin
  AssertCaptionsPlainAndUnique;
  Assert.AreEqual('Deklaration/Implementierung wechseln',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.MethodToggleUp));
  Assert.AreEqual('Zwischen Unit und Testunit wechseln',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.TestUnit));
  Assert.AreEqual('Units suchen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.UnitSearch));
  Assert.AreEqual('Lesezeichen setzen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.Bookmark));
  Assert.AreEqual('Erzeugen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.GenerateMenu));
  Assert.AreEqual('Benachrichtigungen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.Notifications));
  Assert.AreEqual('Element ausblenden', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.HideElement));
  Assert.AreEqual('Nächster Befund', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.NextProblem));
  Assert.AreEqual('Vorheriger Befund', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.PreviousProblem));
  Assert.AreEqual('Schnell öffnen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.QuickOpen));
  Assert.AreEqual('Letzte Bearbeitungsstelle', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.LastEdit));
  Assert.AreEqual('Definition einblenden', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.PeekDefinition));
  Assert.AreEqual('Referenzen einblenden', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.PeekReferences));
  Assert.AreEqual('Brotkrumenleiste', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.Breadcrumbs));
  Assert.AreEqual('Zum Gegenstück springen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.JumpToMatch));
  Assert.AreEqual('Bis zum Gegenstück markieren',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.JumpToMatchSelect));
  Assert.AreEqual('Nächste Änderung', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.NextChange));
  Assert.AreEqual('Vorherige Änderung', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.PreviousChange));
  Assert.AreEqual('Zeilen nach oben verschieben', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.MoveLinesUp));
  Assert.AreEqual('Anweisung vervollständigen',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.CompleteStatement));
  Assert.AreEqual('Formatieren', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.FormatCode));
  Assert.AreEqual('Blockkommentar umschalten',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.ToggleBlockComment));
  Assert.AreEqual('Neue Zeile darunter', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.NewLineBelow));
  Assert.AreEqual('Neue Zeile darüber', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.NewLineAbove));
  Assert.AreEqual('Umschließung entfernen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.Unwrap));
  Assert.AreEqual('Typ des Ausdrucks', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.ExpressionType));
  Assert.AreEqual('Fenster „Atlas-Prüfung“', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.ProblemsWindow));
  Assert.AreEqual('Zum interface-Teil', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.SectionInterface));
  Assert.AreEqual('Zum implementation-Teil',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.SectionImplementation));
  Assert.AreEqual('Lesezeichen 1–9 setzen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.QuickBookmarkSet));
  Assert.AreEqual('Zu Lesezeichen 1–9 springen',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.QuickBookmarkJump));
  Assert.AreEqual('Nächstes Lesezeichen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.NextBookmark));
  Assert.AreEqual('Zeilen darunter duplizieren',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.DuplicateLinesDown));
  // #764: Schnellaktionen der Willkommensseite.
  Assert.AreEqual('Schnellaktion „Öffnen und bauen“',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.WelcomeQuickBuild));
  Assert.AreEqual('Schnellaktion „Tests“', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.WelcomeQuickTests));
  Assert.AreEqual('Code-Aktionen', TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.CodeActions));
  Assert.AreEqual('Suchfeld der Willkommensseite',
    TAtlasKeyCaptions.FunctionCaption(TAtlasKeyFunction.WelcomeSearch));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasKeyCaptionsTests);

end.
