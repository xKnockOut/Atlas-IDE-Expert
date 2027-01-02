unit Mcp.Internals.SymbolPathText.Tests;

// Weg zwischen Symbolen als Text für die KI (#1117): Fund, Mehrdeutigkeit, kein Weg und Abbruch.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSymbolPathReportTests = class
  public
    [Test]
    procedure FoundListsStepsAndTarget;
    [Test]
    procedure SeveralRoutesAreNumbered;
    [Test]
    procedure AmbiguousListsCandidates;
    [Test]
    procedure NoPathNamesLimitAndRestriction;
    [Test]
    procedure UnknownNameAndAbort;
    [Test]
    procedure DurationFollowsLanguage;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Architecture.SymbolPath.Search,
  Atlas.Tests.SymbolPathSamples,
  Mcp.Internals.SymbolPathText,
  Atlas.Common.Localization.Texts;

procedure TSymbolPathReportTests.FoundListsStepsAndTarget;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := TSymbolPathSamples.Found;
  mFound.Target := TSymbolPathSamples.UnitNode('uDaten', 'C:\P\uDaten.pas');
  mText := TSymbolPathReport.Text(mFound, 'C:\P\');
  Assert.IsTrue(StartsStr('Kürzester Weg (2 Schritte):', mText), mText);
  Assert.IsTrue(ContainsStr(mText, '1. uForm'), mText);
  Assert.IsTrue(ContainsStr(mText, 'ruft auf          uForm.pas:13'), mText);
  Assert.IsTrue(ContainsStr(mText, 'umgesetzt von     [erschlossen] D:\Lib\uRepo.pas:7'), mText);
  Assert.IsTrue(ContainsStr(mText, 'gehört zu uDaten'), mText);
  Assert.IsTrue(ContainsStr(mText, 'Durchsucht: 7 Knoten'), mText);
end;

procedure TSymbolPathReportTests.SeveralRoutesAreNumbered;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := TSymbolPathSamples.Found;
  mFound.Routes := [mFound.Routes[0], mFound.Routes[0]];
  mFound.RouteCount := 2;
  mText := TSymbolPathReport.Text(mFound, '');
  Assert.IsTrue(ContainsStr(mText, ', 2 Wege gleich lang):'), mText);
  Assert.IsTrue(ContainsStr(mText, 'Weg 2:'), mText);
  Assert.IsFalse(ContainsStr(mText, 'gehört zu'), mText);
end;

procedure TSymbolPathReportTests.AmbiguousListsCandidates;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := Default(TSymbolPathResult);
  mFound.Status := TSymbolPathStatus.Ambiguous;
  mFound.Subject := 'Laden';
  mFound.Candidates := [TSymbolPathSamples.UnitNode('uRepo', 'C:\P\uRepo.pas'),
    TSymbolPathSamples.UnitNode('uCache', 'C:\P\uCache.pas')];
  mText := TSymbolPathReport.Text(mFound, 'C:\P');
  Assert.IsTrue(StartsStr('"Laden" ist mehrdeutig (2 Treffer):', mText), mText);
  Assert.IsTrue(ContainsStr(mText, '  uRepo  uRepo.pas:1'), mText);
end;

procedure TSymbolPathReportTests.NoPathNamesLimitAndRestriction;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := Default(TSymbolPathResult);
  mFound.Status := TSymbolPathStatus.NoPath;
  mFound.MaxSteps := 8;
  Assert.IsTrue(StartsStr('Kein Weg in höchstens 8 Schritten.' + sLineBreak, TSymbolPathReport.Text(mFound, '')));
  mFound.MaxSteps := 1;
  mFound.Restricted := True;
  mText := TSymbolPathReport.Text(mFound, '');
  Assert.IsTrue(StartsStr('Kein Weg in höchstens 1 Schritt. Nur die erlaubten Kantenarten', mText), mText);
end;

procedure TSymbolPathReportTests.UnknownNameAndAbort;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := Default(TSymbolPathResult);
  mFound.Status := TSymbolPathStatus.NotFound;
  mFound.Subject := 'TGibtEsNicht';
  Assert.AreEqual('Kein Symbol und keine Unit "TGibtEsNicht" im Index.', TSymbolPathReport.Text(mFound, ''));
  mFound.Status := TSymbolPathStatus.Aborted;
  mFound.SearchedSteps := 2;
  mFound.Visited := 3;
  mFound.AbortReason := 'Knotengrenze';
  mText := TSymbolPathReport.Text(mFound, '');
  Assert.IsTrue(StartsStr('Kein Weg gefunden in 2 Schritten (Suche nach 3 Knoten abgebrochen: Knotengrenze).', mText),
    mText);
end;

procedure TSymbolPathReportTests.DurationFollowsLanguage;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := TSymbolPathSamples.Found;
  mFound.ElapsedMs := 120;
  Assert.IsTrue(ContainsStr(TSymbolPathReport.Text(mFound, ''), '0,12 s'), TSymbolPathReport.Text(mFound, ''));
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := TSymbolPathReport.Text(mFound, '');
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  Assert.IsTrue(ContainsStr(mText, '0.12 s'), mText);
end;

end.
