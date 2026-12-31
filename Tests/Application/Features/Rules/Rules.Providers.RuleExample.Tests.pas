unit Rules.Providers.RuleExample.Tests;

// Tests des Vorschlags „Regel daraus …“ (#2609): ein Symbol an der Stelle (Aufruf, Typ, Konstante …) mit dem Namen,
// den forbidden-symbol vergleicht, oder die Unit eines uses-Eintrags. Ohne Text, ohne Umfeld und ohne Symbol an der
// Stelle gibt es keinen Vorschlag; der Anbieter schreibt nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleExampleProviderTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SuggestsTheCalledRoutineWithItsFirstArgument;
    [Test]
    procedure SuggestsTheUnitOfAUsesEntry;
    [Test]
    procedure SuggestsNothingBetweenTheNames;
    [Test]
    procedure UnreadableFileGivesNoSuggestion;
    [Test]
    procedure FileWithoutContextGivesNoSuggestion;
    [Test]
    procedure UsesOfContainsAndRequiresListsAreNotSuggested;
    [Test]
    procedure PositionOutsideOfTheTextGivesNoSuggestion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Uris,
  Rules.Internals.Builtin,
  Rules.Contract.CheckContext,
  Rules.Contract.Api,
  Rules.Providers.RuleExample;

const
  cQueue = 'unit U;'#10#10'interface'#10#10'uses'#10'  System.Classes, Alt.Werkzeug;'#10#10'implementation'#10#10 +
    'procedure Weg;'#10'begin'#10'  Unbekannt.Queue(nil, nil);'#10'end;'#10#10'end.'#10;
  cPackage = 'package P;'#10#10'requires'#10'  Alt.Werkzeug;'#10#10'contains'#10'  Neu.Werkzeug;'#10#10'end.'#10;

var
  GWithContext: Boolean;
  GText: string;
  GReadable: Boolean;
  GLastUri: string;

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := GText;
  Result := GReadable;
end;

function Contexts: TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := TServerSettings.Default;
      AContext.RelativePath := 'Src\U.pas';
      GLastUri := AUri;
      Result := GWithContext;
    end;
end;

function Provider: IRuleWorkspaceExample;
begin
  Result := TRuleExampleProvider.Create(Contexts(), ReadText);
end;

procedure TRuleExampleProviderTests.TearDown;
begin
  GWithContext := True;
  GReadable := True;
  GText := cQueue;
  GLastUri := '';
end;

procedure TRuleExampleProviderTests.SuggestsTheCalledRoutineWithItsFirstArgument;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  GText := cQueue;
  // Zeile 11 (ab 0), Zeichen 14: mitten in Queue.
  Assert.IsTrue(Provider.Suggest('C:\P\U.pas', 11, 14, mSuggestion));
  Assert.AreEqual(Ord(TRuleExampleKind.Symbol), Ord(mSuggestion.Kind));
  Assert.AreEqual('Unbekannt.Queue', mSuggestion.Name);
  Assert.AreEqual('Unbekannt.Queue', mSuggestion.Written);
  Assert.AreEqual('nil', mSuggestion.FirstArgument);
  Assert.AreEqual(1, mSuggestion.Overloads);
  Assert.AreEqual(TDocumentUris.FromPath('C:\P\U.pas'), GLastUri);
end;

procedure TRuleExampleProviderTests.SuggestsTheUnitOfAUsesEntry;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  GText := cQueue;
  // Zeile 5: "  System.Classes, Alt.Werkzeug;" Zeichen 20 liegt in Alt.Werkzeug.
  Assert.IsTrue(Provider.Suggest('C:\P\U.pas', 5, 20, mSuggestion));
  Assert.AreEqual(Ord(TRuleExampleKind.UsedUnit), Ord(mSuggestion.Kind));
  Assert.AreEqual('Alt.Werkzeug', mSuggestion.Name);
  Assert.AreEqual('', mSuggestion.FirstArgument);
  Assert.AreEqual('', mSuggestion.DeclaringUnit);
  // Die erste Unit der Liste.
  Assert.IsTrue(Provider.Suggest('C:\P\U.pas', 5, 4, mSuggestion));
  Assert.AreEqual('System.Classes', mSuggestion.Name);
end;

procedure TRuleExampleProviderTests.SuggestsNothingBetweenTheNames;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  GText := cQueue;
  Assert.IsFalse(Provider.Suggest('C:\P\U.pas', 1, 0, mSuggestion), 'Leerzeile');
  Assert.AreEqual(Ord(TRuleExampleKind.None), Ord(mSuggestion.Kind));
  Assert.AreEqual('', mSuggestion.Name);
  Assert.IsFalse(Provider.Suggest('C:\P\U.pas', 10, 3, mSuggestion), 'begin');
end;

procedure TRuleExampleProviderTests.UnreadableFileGivesNoSuggestion;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  GReadable := False;
  Assert.IsFalse(Provider.Suggest('C:\P\U.pas', 11, 14, mSuggestion));
  Assert.AreEqual(Ord(TRuleExampleKind.None), Ord(mSuggestion.Kind));
end;

procedure TRuleExampleProviderTests.FileWithoutContextGivesNoSuggestion;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  GWithContext := False;
  Assert.IsFalse(Provider.Suggest('C:\P\U.pas', 11, 14, mSuggestion));
  Assert.AreEqual(Ord(TRuleExampleKind.None), Ord(mSuggestion.Kind));
end;

procedure TRuleExampleProviderTests.UsesOfContainsAndRequiresListsAreNotSuggested;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  // forbidden-uses prüft uses-Klauseln, keine requires- oder contains-Listen eines Packages.
  GText := cPackage;
  Assert.IsFalse(Provider.Suggest('C:\P\P.dpk', 3, 4, mSuggestion), 'requires');
  Assert.IsFalse(Provider.Suggest('C:\P\P.dpk', 6, 4, mSuggestion), 'contains');
end;

procedure TRuleExampleProviderTests.PositionOutsideOfTheTextGivesNoSuggestion;
var
  mSuggestion: TRuleExampleSuggestion;
begin
  GText := cQueue;
  Assert.IsFalse(Provider.Suggest('C:\P\U.pas', 400, 0, mSuggestion));
  Assert.IsFalse(Provider.Suggest('C:\P\U.pas', 11, 400, mSuggestion));
end;

initialization
  GWithContext := True;
  GReadable := True;
  GText := cQueue;
  TDUnitX.RegisterTestFixture(TRuleExampleProviderTests);

end.
