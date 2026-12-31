unit Lsp.Internals.Hover.Rationale.Tests;

// Begründungen als Abschnitte im Hover (#1123): Verweise auf ADR-Dateien und Links.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  THoverRationaleTests = class
  public
    [Test]
    procedure KeepsAdrWithoutFileAsText;
    [Test]
    procedure WritesUrlsAsLinks;
    [Test]
    procedure TextsCarryHeadingAndMarkers;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Rationale.Contract,
  Lsp.Internals.Hover.Rationale;

procedure THoverRationaleTests.KeepsAdrWithoutFileAsText;
var
  mSections: TJSONArray;
  mRuns: TJSONArray;
begin
  mSections := TJSONArray.Create;
  try
    THoverRationale.AddSections(mSections, [TRationaleEntry.Create('WHY', 'Siehe ADR 9', 0)], ['C:\adr\0007-a.md']);
    mRuns := mSections.Items[0].GetValue<TJSONArray>('runs');
    Assert.AreEqual(2, Integer(mRuns.Count));
    Assert.AreEqual('text', mRuns.Items[1].GetValue<string>('kind'));
    Assert.AreEqual('ADR 9', mRuns.Items[1].GetValue<string>('text'));
  finally
    mSections.Free;
  end;
end;

procedure THoverRationaleTests.WritesUrlsAsLinks;
var
  mSections: TJSONArray;
  mRuns: TJSONArray;
begin
  mSections := TJSONArray.Create;
  try
    THoverRationale.AddSections(mSections, [TRationaleEntry.Create('HACK', 'https://example.org/qc/1', 0)], nil);
    mRuns := mSections.Items[0].GetValue<TJSONArray>('runs');
    Assert.AreEqual(1, Integer(mRuns.Count));
    Assert.AreEqual('link', mRuns.Items[0].GetValue<string>('kind'));
    Assert.AreEqual('https://example.org/qc/1', mRuns.Items[0].GetValue<string>('target'));
  finally
    mSections.Free;
  end;
end;

procedure THoverRationaleTests.TextsCarryHeadingAndMarkers;
var
  mEntries: TArray<TRationaleEntry>;
begin
  mEntries := [TRationaleEntry.Create('WHY', 'Grund', 0)];
  Assert.AreEqual('**Begründung**'#10#10'- **WHY:** Grund', THoverRationale.ToMarkdown(mEntries));
  Assert.AreEqual('Begründung'#10'WHY: Grund', THoverRationale.ToPlainText(mEntries));
  Assert.AreEqual('', THoverRationale.ToMarkdown(nil));
  Assert.AreEqual('', THoverRationale.ToPlainText(nil));
end;

end.
