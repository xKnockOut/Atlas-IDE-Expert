unit Atlas.Common.Licenses.Tests;

// Tests der Lizenzerkennung der Stückliste (#3614): SPDX-Ausdrücke (Atlas.Common.Licenses.SpdxExpression mit den
// Listen aus Atlas.Common.Licenses.Internals.SpdxIds) und Lizenztexte (Atlas.Common.Licenses.TextMatch mit den Fingerabdrücken aus
// Atlas.Common.Licenses.Internals.TextSamples). Die Texte stehen in Tests\Data\Licenses; der Test der Fingerabdrücke rechnet
// die Tabelle aus ihnen nach und merkt, wenn Tools\Update-LicenseData.ps1 nicht gelaufen ist.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSpdxExpressionTests = class
  public
    [Test]
    procedure SimpleIdIsWrittenAsInTheList;
    [Test]
    procedure OperatorsAreWrittenUpperCase;
    [Test]
    procedure BracketsAndPrecedenceAreKept;
    [Test]
    procedure PlusAndExceptionAreAccepted;
    [Test]
    procedure LicenseRefIsAccepted;
    [Test]
    procedure BrokenExpressionsAreRefused;
    [Test]
    procedure UnknownIdIsNamedInTheError;
    [Test]
    procedure IdentifiersIgnoreOperatorsAndExceptions;
    [Test]
    procedure SimpleIsTold;
    /// <summary>Suggest nennt die Kennung, die bis auf Schreibweise gleicht, und sonst nichts.</summary>
    [Test]
    procedure SuggestNamesTheIdWrittenDifferently;
    /// <summary>Was keiner Kennung gleicht, bekommt keinen Vorschlag.</summary>
    [Test]
    procedure SuggestGivesNothingForUnknownText;
  end;

  [TestFixture]
  TLicenseTextTests = class
  public
    [Test]
    procedure EveryReferenceTextIsRecognised;
    [Test]
    procedure FingerprintsMatchTheReferenceTexts;
    [Test]
    procedure CopyrightLineAndWrappingDoNotMatter;
    [Test]
    procedure BsdTwoAndThreeClauseAreTold;
    [Test]
    procedure LesserLicenseIsNotTheGeneralOne;
    [Test]
    procedure ExtraConditionsGiveNoId;
    [Test]
    procedure TrimmedTextStillMatches;
    [Test]
    procedure UnknownTextGivesNoId;
    [Test]
    procedure ShortTextGivesNoId;
    [Test]
    procedure TwoLicensesInOneFileGiveNoId;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Atlas.Common.Licenses.Internals.TextSamples,
  Atlas.Common.Licenses.TextMatch,
  Atlas.Common.Licenses.Internals.SpdxIds,
  Atlas.Common.Licenses.SpdxExpression,
  Atlas.Tests.Files;

function Reference(const AId: string): string;
begin
  Result := TTestData.Fixture('Licenses', AId + '.txt');
end;

function Canonical(const AText: string): string;
var
  mError: string;
begin
  Assert.IsTrue(TSpdxExpression.Parse(AText, Result, mError), AText + ': ' + mError);
end;

function Refused(const AText: string): string;
var
  mCanonical: string;
begin
  Assert.IsFalse(TSpdxExpression.Parse(AText, mCanonical, Result), AText + ' sollte abgelehnt werden');
  Assert.AreNotEqual('', Result);
end;

{ TSpdxExpressionTests }

procedure TSpdxExpressionTests.SimpleIdIsWrittenAsInTheList;
begin
  Assert.AreEqual('MIT', Canonical('mit'));
  Assert.AreEqual('Apache-2.0', Canonical('  apache-2.0 '));
  Assert.AreEqual('LGPL-2.1-only', Canonical('LGPL-2.1-ONLY'));
  Assert.AreEqual(Integer(745), Integer(Length(cSpdxLicenseIds)));
end;

procedure TSpdxExpressionTests.OperatorsAreWrittenUpperCase;
begin
  Assert.AreEqual('MIT OR Apache-2.0', Canonical('mit or apache-2.0'));
  Assert.AreEqual('MIT AND BSD-3-Clause', Canonical('MIT   and   BSD-3-Clause'));
end;

procedure TSpdxExpressionTests.BracketsAndPrecedenceAreKept;
begin
  Assert.AreEqual('(MIT OR Apache-2.0) AND BSD-3-Clause', Canonical('( MIT OR Apache-2.0 )AND BSD-3-Clause'));
  Assert.AreEqual('MIT OR (Apache-2.0 AND BSD-2-Clause)', Canonical('MIT OR (Apache-2.0 AND BSD-2-Clause)'));
  Assert.AreEqual('((MIT))', Canonical('((MIT))'));
end;

procedure TSpdxExpressionTests.PlusAndExceptionAreAccepted;
begin
  Assert.AreEqual('Apache-2.0+', Canonical('Apache-2.0+'));
  Assert.AreEqual('GPL-2.0-only WITH Classpath-exception-2.0', Canonical('gpl-2.0-only with classpath-exception-2.0'));
  Assert.AreEqual('MPL-1.1 OR LGPL-2.1-or-later', Canonical('MPL-1.1 OR LGPL-2.1-or-later'));
end;

procedure TSpdxExpressionTests.LicenseRefIsAccepted;
begin
  Assert.AreEqual('LicenseRef-Embarcadero-EULA', Canonical('LicenseRef-Embarcadero-EULA'));
  Assert.AreEqual('DocumentRef-spdx-tool-1.2:LicenseRef-MIT-Style-2', Canonical('DocumentRef-spdx-tool-1.2:LicenseRef-MIT-Style-2'));
  Refused('LicenseRef-');
  Refused('LicenseRef-with space');
  Refused('LicenseRef-a_b');
  Refused('DocumentRef-a_b!:LicenseRef-X');
  Refused('DocumentRef-a:b:LicenseRef-X');
end;

procedure TSpdxExpressionTests.BrokenExpressionsAreRefused;
var
  mText: string;
begin
  for mText in TArray<string>.Create('', '   ', 'MIT OR', 'AND MIT', 'MIT MIT', '(MIT', 'MIT)', '()', 'MIT WITH',
    'MIT WITH Nonsense-exception', '(MIT) WITH Classpath-exception-2.0', 'MIT OR OR Apache-2.0', 'NONE', 'NOASSERTION',
    'MIT, Apache-2.0') do
  begin
    Refused(mText);
  end;
end;

procedure TSpdxExpressionTests.UnknownIdIsNamedInTheError;
begin
  Assert.IsTrue(ContainsText(Refused('Apache-2.0 OR Gnarly-1.0'), 'Gnarly-1.0'));
  Assert.IsTrue(ContainsText(Refused('MIT WITH Nonsense'), 'Nonsense'));
end;

procedure TSpdxExpressionTests.IdentifiersIgnoreOperatorsAndExceptions;
var
  mIds: TArray<string>;
begin
  mIds := TSpdxExpression.Identifiers(Canonical('(MIT OR Apache-2.0+) AND GPL-2.0-only WITH Classpath-exception-2.0 AND MIT'));
  Assert.AreEqual(Integer(3), Integer(Length(mIds)));
  Assert.AreEqual('MIT', mIds[0]);
  Assert.AreEqual('Apache-2.0', mIds[1]);
  Assert.AreEqual('GPL-2.0-only', mIds[2]);
end;

procedure TSpdxExpressionTests.SimpleIsTold;
begin
  Assert.IsTrue(TSpdxExpression.IsSimple('MIT'));
  Assert.IsFalse(TSpdxExpression.IsSimple('MIT OR Apache-2.0'));
  Assert.IsFalse(TSpdxExpression.IsSimple('(MIT)'));
  Assert.IsFalse(TSpdxExpression.IsSimple(''));
end;

procedure TSpdxExpressionTests.SuggestNamesTheIdWrittenDifferently;
begin
  Assert.AreEqual('Apache-2.0', TSpdxExpression.Suggest('apache 2.0'));
  Assert.AreEqual('Apache-2.0', TSpdxExpression.Suggest('Apache2'));
  Assert.AreEqual('MPL-2.0', TSpdxExpression.Suggest('MPL 2'));
  Assert.AreEqual('LGPL-2.1-only', TSpdxExpression.Suggest('lgpl_2.1_only'));
  Assert.AreEqual('MIT', TSpdxExpression.Suggest(' mit '));
end;

procedure TSpdxExpressionTests.SuggestGivesNothingForUnknownText;
begin
  Assert.AreEqual('', TSpdxExpression.Suggest('Hausmannskost'));
  Assert.AreEqual('', TSpdxExpression.Suggest(''));
  Assert.AreEqual('', TSpdxExpression.Suggest(' - '));
end;

{ TLicenseTextTests }

procedure TLicenseTextTests.EveryReferenceTextIsRecognised;
var
  mEntry: TLicenseSample;
  mId: string;
begin
  Assert.AreEqual(Integer(10), Integer(Length(cLicenseEntries)));
  for mEntry in cLicenseEntries do
  begin
    Assert.IsTrue(TLicenseTextMatch.Identify(Reference(mEntry.Id), mId), mEntry.Id);
    Assert.AreEqual(mEntry.Id, mId);
  end;
end;

procedure TLicenseTextTests.FingerprintsMatchTheReferenceTexts;
var
  mEntry: TLicenseSample;
  mWords: TArray<string>;
  mSamples: TArray<Cardinal>;
  mIndex: Integer;
begin
  for mEntry in cLicenseEntries do
  begin
    mWords := TLicenseTextMatch.Words(Reference(mEntry.Id));
    Assert.AreEqual(mEntry.Words, Integer(Length(mWords)), mEntry.Id + ': Wörter; Tools\Update-LicenseData.ps1 ausführen');
    mSamples := TLicenseTextMatch.Samples(TLicenseTextMatch.Shingles(mWords), Length(mWords));
    Assert.AreEqual(mEntry.Count, Integer(Length(mSamples)), mEntry.Id + ': Stichproben');
    for mIndex := 0 to High(mSamples) do
    begin
      Assert.AreEqual(Int64(cLicenseSamples[mEntry.First + mIndex]), Int64(mSamples[mIndex]),
        mEntry.Id + ': Stichprobe ' + IntToStr(mIndex));
    end;
  end;
end;

procedure TLicenseTextTests.CopyrightLineAndWrappingDoNotMatter;
var
  mText, mId: string;
begin
  mText := Reference('MIT').Replace('<year> <copyright holders>', '2024 Jane Doe') + #10 + #10;
  Assert.IsTrue(TLicenseTextMatch.Identify(mText, mId));
  Assert.AreEqual('MIT', mId);
  mText := 'The MIT License (MIT)'#13#10 + ReplaceStr(Reference('MIT'), #10, #13#10);
  Assert.IsTrue(TLicenseTextMatch.Identify(mText, mId));
  Assert.AreEqual('MIT', mId);
  mText := ReplaceStr(Reference('Apache-2.0'), ' the ', #10'the ');
  Assert.IsTrue(TLicenseTextMatch.Identify(mText, mId));
  Assert.AreEqual('Apache-2.0', mId);
end;

procedure TLicenseTextTests.BsdTwoAndThreeClauseAreTold;
var
  mId: string;
begin
  Assert.IsTrue(TLicenseTextMatch.Identify(Reference('BSD-2-Clause'), mId));
  Assert.AreEqual('BSD-2-Clause', mId);
  Assert.IsTrue(TLicenseTextMatch.Identify(Reference('BSD-3-Clause'), mId));
  Assert.AreEqual('BSD-3-Clause', mId);
end;

procedure TLicenseTextTests.LesserLicenseIsNotTheGeneralOne;
var
  mId: string;
begin
  Assert.IsTrue(TLicenseTextMatch.Identify(Reference('LGPL-3.0-only'), mId));
  Assert.AreEqual('LGPL-3.0-only', mId);
  Assert.IsTrue(TLicenseTextMatch.Identify(Reference('GPL-3.0-only'), mId));
  Assert.AreEqual('GPL-3.0-only', mId);
  Assert.IsTrue(TLicenseTextMatch.Identify(Reference('LGPL-2.1-only'), mId));
  Assert.AreEqual('LGPL-2.1-only', mId);
  Assert.IsTrue(TLicenseTextMatch.Identify(Reference('GPL-2.0-only'), mId));
  Assert.AreEqual('GPL-2.0-only', mId);
end;

procedure TLicenseTextTests.ExtraConditionsGiveNoId;
var
  mText, mId: string;
begin
  mText := Reference('MIT') + #10'The Software must not be used for military purposes. Any use for weapons is forbidden.'#10;
  Assert.IsFalse(TLicenseTextMatch.Identify(mText, mId), 'MIT mit Bedingung: ' + mId);
  mText := Reference('GPL-3.0-only') + #10 + Reference('MIT');
  Assert.IsFalse(TLicenseTextMatch.Identify(mText, mId), 'GPL und MIT: ' + mId);
  mText := Reference('GPL-2.0-only') + #10'Linking Exception: As a special exception, the copyright holders of this library give you ' +
    'permission to link this library with independent modules to produce an executable, regardless of the license ' +
    'terms of these independent modules, and to copy and distribute the resulting executable under terms of your ' +
    'choice, provided that you also meet, for each linked independent module, the terms and conditions of the ' +
    'license of that module. An independent module is a module which is not derived from or based on this library.'#10;
  Assert.IsFalse(TLicenseTextMatch.Identify(mText, mId), 'Ausnahme angehängt: ' + mId);
  mText := Copy(Reference('Apache-2.0'), 1, Length(Reference('Apache-2.0')) div 2);
  Assert.IsFalse(TLicenseTextMatch.Identify(mText, mId), 'halber Text');
end;

procedure TLicenseTextTests.TrimmedTextStillMatches;
var
  mText, mId: string;
  mCut: Integer;
begin
  mText := Reference('Apache-2.0');
  mCut := Pos('END OF TERMS AND CONDITIONS', mText);
  Assert.IsTrue(mCut > 0);
  Assert.IsTrue(TLicenseTextMatch.Identify(Copy(mText, 1, mCut + Length('END OF TERMS AND CONDITIONS')), mId),
    'ohne Anhang');
  Assert.AreEqual('Apache-2.0', mId);
end;

procedure TLicenseTextTests.UnknownTextGivesNoId;
var
  mId: string;
  mText: string;
begin
  mText := 'This software is provided to the customer for use inside the company only. It may not be copied, ' +
    'passed on or changed without written permission of the vendor. The vendor gives no warranty of any kind and ' +
    'is not liable for damages that arise from the use of the software, whether direct or indirect. All rights not ' +
    'expressly granted remain with the vendor. Use of the software means that the customer accepts these terms.';
  Assert.IsFalse(TLicenseTextMatch.Identify(mText, mId));
  Assert.AreEqual('', mId);
  Assert.IsFalse(TLicenseTextMatch.Identify(StringOfChar('x', 5000), mId));
end;

procedure TLicenseTextTests.ShortTextGivesNoId;
var
  mId: string;
begin
  Assert.IsFalse(TLicenseTextMatch.Identify('MIT', mId));
  Assert.IsFalse(TLicenseTextMatch.Identify('', mId));
  Assert.IsFalse(TLicenseTextMatch.Identify('Licensed under the MIT license.', mId));
end;

procedure TLicenseTextTests.TwoLicensesInOneFileGiveNoId;
var
  mId: string;
begin
  Assert.IsFalse(TLicenseTextMatch.Identify(Reference('LGPL-3.0-only') + #10 + Reference('GPL-3.0-only'), mId));
  Assert.IsFalse(TLicenseTextMatch.Identify(Reference('MPL-1.1') + #10 + Reference('Apache-2.0'), mId));
end;

end.
