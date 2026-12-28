unit Atlas.IDE.Build.RuleGaps.Hosting.Service.Tests;

// „Regellücken …“ in der IDE (#3933), ohne IDE: Nach einem Abgleich mit Lücken steht eine Zeile in der
// Meldungsansicht, sonst keine; nach dem Abmelden geschieht nichts mehr. Der modale Dialog bleibt dem Handtest
// vorbehalten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapServiceTests = class
  private
    FMessages: TArray<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GapsAreReportedInTheMessageView;
    [Test]
    procedure NothingIsReportedWithoutGapsOrComparison;
    [Test]
    procedure NothingHappensAfterUninstall;
  end;

implementation

uses
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.Service,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts;

{ TAtlasRuleGapServiceTests }

procedure TAtlasRuleGapServiceTests.Setup;
var
  mServices: TAtlasRuleGapServices;
begin
  mServices := Default(TAtlasRuleGapServices);
  mServices.Message :=
    procedure(AText: string)
    begin
      FMessages := FMessages + [AText];
    end;
  TAtlasIdeRuleGaps.Install(mServices);
end;

procedure TAtlasRuleGapServiceTests.TearDown;
begin
  TAtlasIdeRuleGaps.Uninstall;
  FMessages := nil;
end;

procedure TAtlasRuleGapServiceTests.GapsAreReportedInTheMessageView;
begin
  Assert.IsTrue(TAtlasIdeRuleGaps.Installed);
  TAtlasIdeRuleGaps.CompareFinished(TAtlasRuleGapState.Done, 3);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Found, [3]), FMessages[0]);
end;

procedure TAtlasRuleGapServiceTests.NothingIsReportedWithoutGapsOrComparison;
begin
  TAtlasIdeRuleGaps.CompareFinished(TAtlasRuleGapState.Done, 0);
  TAtlasIdeRuleGaps.CompareFinished(TAtlasRuleGapState.Unchecked, 0);
  TAtlasIdeRuleGaps.CompareFinished(TAtlasRuleGapState.Failed, 2);
  Assert.AreEqual(0, Integer(Length(FMessages)), 'der Dialog nennt den Grund, die Meldungsansicht bleibt ruhig');
end;

procedure TAtlasRuleGapServiceTests.NothingHappensAfterUninstall;
begin
  TAtlasIdeRuleGaps.Uninstall;
  TAtlasIdeRuleGaps.CompareFinished(TAtlasRuleGapState.Done, 3);
  TAtlasIdeRuleGaps.Execute;
  Assert.AreEqual(0, Integer(Length(FMessages)));
  Assert.IsFalse(TAtlasIdeRuleGaps.Installed);
end;

end.
