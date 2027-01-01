unit Atlas.IDE.Build.RuleGaps.Hosting.Service.Tests;

// „Regellücken …“ in der IDE (#3933), ohne IDE: Nach einem Abgleich mit Lücken steht eine Zeile in der
// Meldungsansicht, sonst keine; nach dem Abmelden geschieht nichts mehr. Der modale Dialog bleibt dem Handtest
// vorbehalten.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.RuleGaps.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapServiceTests = class
  private
    FMessages: TArray<string>;
    FService: IAtlasRuleGapService;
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
    procedure NothingHappensAfterClose;
  end;

implementation

uses
  Atlas.IDE.Build.RuleGaps.Contract,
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
  FService := TAtlasRuleGapService.Create(mServices);
end;

procedure TAtlasRuleGapServiceTests.TearDown;
begin
  FService.Close;
  FService := nil;
  FMessages := nil;
end;

procedure TAtlasRuleGapServiceTests.GapsAreReportedInTheMessageView;
begin
  FService.CompareFinished(TAtlasRuleGapState.Done, 3);
  Assert.AreEqual(1, Integer(Length(FMessages)));
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Found, [3]), FMessages[0]);
end;

procedure TAtlasRuleGapServiceTests.NothingIsReportedWithoutGapsOrComparison;
begin
  FService.CompareFinished(TAtlasRuleGapState.Done, 0);
  FService.CompareFinished(TAtlasRuleGapState.Unchecked, 0);
  FService.CompareFinished(TAtlasRuleGapState.Failed, 2);
  Assert.AreEqual(0, Integer(Length(FMessages)), 'der Dialog nennt den Grund, die Meldungsansicht bleibt ruhig');
end;

procedure TAtlasRuleGapServiceTests.NothingHappensAfterClose;
begin
  FService.Close;
  FService.CompareFinished(TAtlasRuleGapState.Done, 3);
  FService.Execute;
  Assert.AreEqual(0, Integer(Length(FMessages)));
end;

end.
