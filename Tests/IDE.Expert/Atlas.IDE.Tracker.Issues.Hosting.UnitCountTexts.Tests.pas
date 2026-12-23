/// <summary>Tests der Texte des Issue-Hinweises an der unit-Zeile (#2440).</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.UnitCountTexts.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Einzahl, Mehrzahl, höchstens drei Kennungen, beide Sprachen.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasUnitCountStringsTests = class
  private
    /// <summary>Der Hinweis zu ACount Issues mit AKeys lautet AGerman bzw. AEnglish (jeweils ohne Zeichen davor).
    /// </summary>
    procedure Expect(const AGerman, AEnglish: string; ACount: Integer; const AKeys: TArray<string>);
  public
    /// <summary>Ein Issue: eigene Form.</summary>
    [Test]
    procedure OneIssue;
    /// <summary>Drei Issues: alle Kennungen, kein „…“.</summary>
    [Test]
    procedure ThreeIssuesNameAllKeys;
    /// <summary>Mehr als drei: drei Kennungen und „…“.</summary>
    [Test]
    procedure MoreIssuesEndWithDots;
    /// <summary>Weniger Kennungen als Issues: „…“ auch dann; ohne Kennungen nur die Zahl.</summary>
    [Test]
    procedure MissingKeysAreHinted;
    /// <summary>Nie mehr Kennungen als Issues.</summary>
    [Test]
    procedure NotMoreKeysThanIssues;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tracker.Issues.Contract.Counts,
  Atlas.IDE.Tracker.Issues.Hosting.UnitCountTexts;

{ TAtlasUnitCountStringsTests }

procedure TAtlasUnitCountStringsTests.Expect(const AGerman, AEnglish: string; ACount: Integer;
  const AKeys: TArray<string>);
var
  mCount: TAtlasMentionCount;
begin
  mCount := TAtlasMentionCount.Create(ACount, AKeys);
  AssertInBothLanguages(#$2691 + ' ' + AGerman, #$2691 + ' ' + AEnglish,
    function: string
    begin
      Result := TAtlasUnitCountStrings.HintText(mCount);
    end);
end;

procedure TAtlasUnitCountStringsTests.OneIssue;
begin
  Expect('1 offenes Issue erwähnt diese Unit · ATL-2431', '1 open issue mentions this unit · ATL-2431', 1,
    ['ATL-2431']);
end;

procedure TAtlasUnitCountStringsTests.ThreeIssuesNameAllKeys;
begin
  Expect('3 offene Issues erwähnen diese Unit · ATL-2431, ATL-2398, ATL-7',
    '3 open issues mention this unit · ATL-2431, ATL-2398, ATL-7', 3, ['ATL-2431', 'ATL-2398', 'ATL-7']);
end;

procedure TAtlasUnitCountStringsTests.MoreIssuesEndWithDots;
begin
  Expect('4 offene Issues erwähnen diese Unit · #1, #2, #3, …', '4 open issues mention this unit · #1, #2, #3, …', 4,
    ['#1', '#2', '#3', '#4']);
end;

procedure TAtlasUnitCountStringsTests.MissingKeysAreHinted;
begin
  Expect('3 offene Issues erwähnen diese Unit · #1, …', '3 open issues mention this unit · #1, …', 3, ['#1']);
  Expect('3 offene Issues erwähnen diese Unit', '3 open issues mention this unit', 3, nil);
end;

procedure TAtlasUnitCountStringsTests.NotMoreKeysThanIssues;
begin
  Expect('1 offenes Issue erwähnt diese Unit · #1', '1 open issue mentions this unit · #1', 1, ['#1', '#2']);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitCountStringsTests);

end.
