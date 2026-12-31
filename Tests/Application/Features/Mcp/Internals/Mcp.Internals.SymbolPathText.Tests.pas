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
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Architecture.SymbolPath.Search,
  Mcp.Internals.SymbolPathText;

function UnitNode(const AName, AFileName: string): TSymbolPathNode;
begin
  Result := Default(TSymbolPathNode);
  Result.IsUnit := True;
  Result.UnitName := AName;
  Result.FileName := AFileName;
end;

function Step(AKind: TSymbolPathEdgeKind; const AFileName: string; ALine: Integer;
  AInferred: Boolean): TSymbolPathStep;
begin
  Result := Default(TSymbolPathStep);
  Result.Kind := AKind;
  Result.Reverse := AInferred;
  Result.Inferred := AInferred;
  Result.FileName := AFileName;
  Result.Position.Line := ALine;
end;

/// <summary>Ergebnis mit einem Weg aus zwei Schritten: Methode ruft Interface-Methode, deren Umsetzung im Ziel
/// liegt.</summary>
function Sample: TSymbolPathResult;
var
  mRoute: TSymbolPathRoute;
begin
  Result := Default(TSymbolPathResult);
  Result.Status := TSymbolPathStatus.Found;
  Result.From := 'uForm';
  Result.To_ := 'uRepo';
  mRoute := Default(TSymbolPathRoute);
  mRoute.Nodes := [UnitNode('uForm', 'C:\P\uForm.pas'), UnitNode('uDienst', 'C:\P\uDienst.pas'),
    UnitNode('uRepo', 'D:\Lib\uRepo.pas')];
  mRoute.Steps := [Step(TSymbolPathEdgeKind.Calls, 'C:\P\uForm.pas', 12, False),
    Step(TSymbolPathEdgeKind.Implements, 'D:\Lib\uRepo.pas', 6, True)];
  Result.Routes := [mRoute];
  Result.RouteCount := 1;
  Result.Visited := 7;
  Result.Target := UnitNode('uRepo', 'D:\Lib\uRepo.pas');
end;

procedure TSymbolPathReportTests.FoundListsStepsAndTarget;
var
  mFound: TSymbolPathResult;
  mText: string;
begin
  mFound := Sample;
  mFound.Target := UnitNode('uDaten', 'C:\P\uDaten.pas');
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
  mFound := Sample;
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
  mFound.Candidates := [UnitNode('uRepo', 'C:\P\uRepo.pas'), UnitNode('uCache', 'C:\P\uCache.pas')];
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

end.
