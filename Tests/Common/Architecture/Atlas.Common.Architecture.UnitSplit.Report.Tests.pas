unit Atlas.Common.Architecture.UnitSplit.Report.Tests;

// Tests des Berichts zu „Unit aufteilen“ (#2154): Tabelle, uses-Kanten, Sichtbarkeit, Hinweise, gekürzte
// Mitgliederliste, leerer Vorschlag und JSON.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Architecture.UnitSplit;

type
  [TestFixture]
  TUnitSplitReportTests = class
  private
    FProposal: TUnitSplitProposal;
    FSaved: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarkdownListsGroupsAndUses;
    [Test]
    procedure MarkdownNamesVisibilityAndNotes;
    [Test]
    procedure LongMemberListIsCut;
    [Test]
    procedure EmptyProposalSaysSo;
    [Test]
    procedure JsonCarriesAllFields;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.Architecture.UnitSplit.Report;

{ TUnitSplitReportTests }

procedure TUnitSplitReportTests.Setup;
var
  mUse: TUnitSplitUse;
begin
  FSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
  FProposal := Default(TUnitSplitProposal);
  FProposal.UnitName := 'Probe';
  FProposal.TotalLines := 2400;
  FProposal.MaxLines := 2000;
  FProposal.NodeCount := 4;
  FProposal.BackEdges := 1;
  FProposal.MergedForCycles := 2;
  FProposal.MemberVisibility := ['TPainter.Scale'];
  SetLength(FProposal.Groups, 2);
  FProposal.Groups[0].UnitName := 'Probe';
  FProposal.Groups[0].Keeps := True;
  FProposal.Groups[0].Lines := 2100;
  FProposal.Groups[0].Members := ['TBuilder', 'cLimit'];
  FProposal.Groups[1].UnitName := 'Probe.Painter';
  FProposal.Groups[1].Lines := 300;
  FProposal.Groups[1].Members := ['TPainter'];
  FProposal.Groups[1].ToInterface := ['Scaled'];
  mUse := Default(TUnitSplitUse);
  mUse.Target := 1;
  mUse.InInterface := True;
  mUse.Names := ['TPainter'];
  FProposal.Groups[0].Uses_ := [mUse];
end;

procedure TUnitSplitReportTests.TearDown;
begin
  FProposal := Default(TUnitSplitProposal);
  TAtlasLocale.Use(FSaved);
end;

procedure TUnitSplitReportTests.MarkdownListsGroupsAndUses;
var
  mText: string;
begin
  mText := TUnitSplitReport.Markdown(FProposal);
  Assert.IsTrue(mText.StartsWith('Probe · 2400 Codezeilen · 4 Deklarationen → 2 Units (Grenze 2000 Codezeilen)'), mText);
  Assert.IsTrue(mText.Contains('| Probe | bleibt | 2100 | TBuilder, cLimit |'), mText);
  Assert.IsTrue(mText.Contains('| Probe.Painter | neu | 300 | TPainter |'), mText);
  Assert.IsTrue(mText.Contains('- Probe → Probe.Painter (interface: TPainter)'), mText);
end;

procedure TUnitSplitReportTests.MarkdownNamesVisibilityAndNotes;
var
  mText: string;
begin
  mText := TUnitSplitReport.Markdown(FProposal);
  Assert.IsTrue(mText.Contains('- Probe.Painter: ins interface: Scaled'), mText);
  Assert.IsTrue(mText.Contains('TPainter.Scale'), mText);
  Assert.IsTrue(mText.Contains('- 2 Gruppen wegen Zyklen im interface verschmolzen.'), mText);
  Assert.IsTrue(mText.Contains('- 1 Gruppenpaare'), mText);
  Assert.IsTrue(mText.Contains('- Probe bleibt mit 2100 Codezeilen über der Grenze'), mText);
end;

procedure TUnitSplitReportTests.LongMemberListIsCut;
var
  mIndex: Integer;
  mText: string;
begin
  FProposal.Groups[1].Members := nil;
  for mIndex := 1 to TUnitSplitReport.cMaxMembers + 3 do
  begin
    FProposal.Groups[1].Members := FProposal.Groups[1].Members + ['T' + IntToStr(mIndex)];
  end;
  mText := TUnitSplitReport.Markdown(FProposal);
  Assert.IsTrue(mText.Contains('T12 … und 3 weitere |'), mText);
  Assert.IsFalse(mText.Contains('T13'), mText);
end;

procedure TUnitSplitReportTests.EmptyProposalSaysSo;
begin
  FProposal.Groups := nil;
  Assert.AreEqual('Probe enthält keine Deklarationen, die sich aufteilen lassen.',
    TUnitSplitReport.Markdown(FProposal));
end;

procedure TUnitSplitReportTests.JsonCarriesAllFields;
var
  mRoot, mGroup, mUse: TJSONObject;
begin
  mRoot := TJsonRead.ParseObject(TUnitSplitReport.Json(FProposal));
  try
    Assert.AreEqual('Probe', TJsonRead.Text(mRoot, 'unit'));
    Assert.AreEqual(2000, TJsonRead.Int(mRoot, 'maxLines'));
    Assert.AreEqual(2, TJsonRead.Int(mRoot, 'mergedForCycles'));
    mGroup := (mRoot.GetValue('groups') as TJSONArray).Items[0] as TJSONObject;
    Assert.IsTrue(TJsonRead.Flag(mGroup, 'keeps'));
    mUse := (mGroup.GetValue('uses') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('Probe.Painter', TJsonRead.Text(mUse, 'unit'));
    Assert.IsTrue(TJsonRead.Flag(mUse, 'interface'));
    mGroup := (mRoot.GetValue('groups') as TJSONArray).Items[1] as TJSONObject;
    Assert.AreEqual('Scaled', TJsonRead.FirstText(mGroup.GetValue('toInterface') as TJSONArray));
  finally
    mRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitSplitReportTests);

end.
