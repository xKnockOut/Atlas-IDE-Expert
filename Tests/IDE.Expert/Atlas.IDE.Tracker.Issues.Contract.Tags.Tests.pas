/// <summary>Tests zu den Tags eines Issues (#3803): Farben, Menge und Auswahlliste.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.Tags.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasIssueTag.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIssueTagTests = class
  public
    /// <summary>Farben mit und ohne „#“, drei Stellen, Unsinn.</summary>
    [Test]
    procedure ColorsBecomeSixDigits;
    /// <summary>Setzen doppelt nichts, Entfernen nimmt nur das eine; die Vorlage bleibt unverändert.</summary>
    [Test]
    procedure AddedAndWithoutKeepTheOriginal;
    /// <summary>Gesetzte Tags stehen nicht in der Auswahl.</summary>
    [Test]
    procedure ChoicesLeaveOutSetTags;
    /// <summary>Filter ohne Groß- und Kleinschreibung, auch mit Umlaut; Reihenfolge nach Name.</summary>
    [Test]
    procedure ChoicesFilterAndSort;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Tags;

/// <summary>Tag ohne Farben.</summary>
function TagOf(const AId, AName: string): TAtlasIssueTag;
begin
  Result := TAtlasIssueTag.Create(AId, AName, '', '');
end;

/// <summary>Namen der Tags, mit Komma.</summary>
function Joined(const ATags: TArray<TAtlasIssueTag>): string;
begin
  Result := string.Join(',', TAtlasIssueTag.Names(ATags));
end;

{ TAtlasIssueTagTests }

procedure TAtlasIssueTagTests.ColorsBecomeSixDigits;
var
  mTag: TAtlasIssueTag;
begin
  mTag := TAtlasIssueTag.Create('6-5', 'Star', '#FED74A', 'fff');
  Assert.AreEqual('#fed74a', mTag.Back);
  Assert.AreEqual('#ffffff', mTag.Fore);
  Assert.AreEqual('#a1b2c3', TAtlasIssueTag.WebColor(' a1b2c3 '));
  Assert.AreEqual('', TAtlasIssueTag.WebColor('red'));
  Assert.AreEqual('', TAtlasIssueTag.WebColor('#12345'));
  Assert.AreEqual('', TAtlasIssueTag.WebColor(''));
end;

procedure TAtlasIssueTagTests.AddedAndWithoutKeepTheOriginal;
var
  mTags, mMore: TArray<TAtlasIssueTag>;
begin
  mTags := [TagOf('1', 'a'), TagOf('2', 'b')];
  mMore := TAtlasIssueTag.Added(mTags, TagOf('3', 'c'));
  Assert.AreEqual('a,b,c', Joined(mMore));
  Assert.AreEqual('a,b,c', Joined(TAtlasIssueTag.Added(mMore, TagOf('2', 'b'))));
  Assert.AreEqual('a,c', Joined(TAtlasIssueTag.Without(mMore, '2')));
  Assert.AreEqual('a,b', Joined(mTags));
  Assert.AreEqual(-1, TAtlasIssueTag.IndexOf(mTags, '3'));
  Assert.AreEqual(1, TAtlasIssueTag.IndexOf(mTags, '2'));
end;

procedure TAtlasIssueTagTests.ChoicesLeaveOutSetTags;
var
  mAll: TArray<TAtlasIssueTag>;
begin
  mAll := [TagOf('1', 'Star'), TagOf('2', 'Review'), TagOf('3', 'Star')];
  // Gleicher Name, anderer Besitzer: Es zählt die Kennung.
  Assert.AreEqual('Review,Star', Joined(TAtlasIssueTag.Choices(mAll, [TagOf('1', 'Star')], '')));
  Assert.AreEqual('', Joined(TAtlasIssueTag.Choices(mAll, mAll, '')));
end;

procedure TAtlasIssueTagTests.ChoicesFilterAndSort;
var
  mAll: TArray<TAtlasIssueTag>;
begin
  mAll := [TagOf('1', 'zu klären'), TagOf('2', 'Übergabe'), TagOf('3', 'Klärung'), TagOf('4', 'bug')];
  Assert.AreEqual('Klärung,zu klären', Joined(TAtlasIssueTag.Choices(mAll, nil, ' KLÄR ')));
  Assert.AreEqual('', Joined(TAtlasIssueTag.Choices(mAll, nil, 'fehlt')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIssueTagTests);

end.
