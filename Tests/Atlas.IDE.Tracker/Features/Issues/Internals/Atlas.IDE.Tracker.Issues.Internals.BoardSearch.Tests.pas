/// <summary>Tests des Suchtextes für das Board (#3803): Wörter und „tag:“.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.BoardSearch.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TAtlasBoardSearch.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasBoardSearchTests = class
  public
    /// <summary>tag:"…" trifft den ganzen Namen, nicht einen Teil davon.</summary>
    [Test]
    procedure QuotedNameIsExact;
    /// <summary>tag:Wort ohne Anführungszeichen trifft ebenso nur den ganzen Namen.</summary>
    [Test]
    procedure PlainNameIsExact;
    /// <summary>Mehrere Tags und weitere Wörter müssen alle passen, in jeder Reihenfolge.</summary>
    [Test]
    procedure CombinesTagsAndWords;
    /// <summary>Wörter finden auch einen Teil eines Tag-Namens, auch mit Umlaut.</summary>
    [Test]
    procedure WordsFindTagNames;
    /// <summary>Beim Tippen: „tag:“, offene und leere Anführung blenden nicht alles aus.</summary>
    [Test]
    procedure UnfinishedInputKeepsMatching;
    /// <summary>Der Text eines Chips findet sein Tag wieder, auch mit Leer- und Anführungszeichen im Namen.</summary>
    [Test]
    procedure TermFindsItsTag;
    /// <summary>„tag:“ mitten im Wort und einzelne Anführungszeichen bleiben gewöhnlicher Text.</summary>
    [Test]
    procedure OtherTextStaysText;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.BoardSearch;

const
  /// <summary>Text der geprüften Karte ohne ihre Tags.</summary>
  cCardText = 'ATL-7 Anmeldung prüfen Marco';

/// <summary>Passt ASearch zu einer Karte mit den Tags ANames?</summary>
function Fits(const ASearch: string; const ANames: TArray<string>): Boolean;
var
  mTags: TArray<TAtlasIssueTag>;
  mName: string;
begin
  mTags := nil;
  for mName in ANames do
  begin
    mTags := mTags + [TAtlasIssueTag.Create(mName, mName, '', '')];
  end;
  Result := TAtlasBoardSearch.Parse(ASearch).Fits(cCardText, mTags);
end;

/// <summary>Passt ASearch zu einer Karte mit den Tags „Needs review“ und „Überarbeiten“?</summary>
function FitsSample(const ASearch: string): Boolean;
begin
  Result := Fits(ASearch, TArray<string>.Create('Needs review', 'Überarbeiten'));
end;

{ TAtlasBoardSearchTests }

procedure TAtlasBoardSearchTests.QuotedNameIsExact;
begin
  Assert.IsTrue(FitsSample('tag:"Needs review"'));
  Assert.IsTrue(FitsSample('TAG:"needs REVIEW"'), 'ohne Groß- und Kleinschreibung');
  Assert.IsTrue(FitsSample('tag:"überarbeiten"'), 'Umlaut');
  Assert.IsFalse(FitsSample('tag:"Needs"'), 'nur der Anfang');
  Assert.IsFalse(FitsSample('tag:"Needs review now"'), 'mehr als der Name');
  Assert.IsFalse(Fits('tag:"Anmeldung"', nil), 'steht nur im Titel');
end;

procedure TAtlasBoardSearchTests.PlainNameIsExact;
begin
  Assert.IsTrue(Fits('tag:bug', TArray<string>.Create('Bug')));
  Assert.IsFalse(Fits('tag:bug', TArray<string>.Create('Bugfix')));
  Assert.IsFalse(FitsSample('tag:Needs'));
end;

procedure TAtlasBoardSearchTests.CombinesTagsAndWords;
begin
  Assert.IsTrue(FitsSample('tag:"Needs review" anmeldung'));
  Assert.IsTrue(FitsSample('marco'#9'tag:"Needs review"  tag:Überarbeiten ATL-7'));
  Assert.IsTrue(FitsSample('tag:"Needs review"anmeldung'), 'ohne Leerzeichen dahinter');
  Assert.IsFalse(FitsSample('tag:"Needs review" rechnung'), 'Wort fehlt');
  Assert.IsFalse(FitsSample('tag:"Needs review" tag:Bug'), 'zweites Tag fehlt');
  Assert.IsFalse(FitsSample('tag:Bug tag:"Needs review"'), 'erstes Tag fehlt');
end;

procedure TAtlasBoardSearchTests.WordsFindTagNames;
begin
  Assert.IsTrue(FitsSample('review'));
  Assert.IsTrue(FitsSample('ÜBERARB anmeld'));
  Assert.IsTrue(FitsSample(''), 'ohne Suche passt alles');
  Assert.IsFalse(FitsSample('bug'));
end;

procedure TAtlasBoardSearchTests.UnfinishedInputKeepsMatching;
begin
  Assert.IsTrue(FitsSample('tag:'), 'nur tag:');
  Assert.IsTrue(FitsSample('tag:"'), 'nur das öffnende Zeichen');
  Assert.IsTrue(FitsSample('tag:""'), 'leerer Name');
  Assert.IsTrue(FitsSample('anmeldung tag:"needs '), 'angefangener Name');
  Assert.IsTrue(FitsSample('tag:"Needs review'), 'ganzer Name');
  Assert.IsFalse(FitsSample('tag:"bug'), 'anderer Name');
  Assert.IsFalse(FitsSample('tag:"review überarb'), 'nicht über zwei Tags hinweg');
  Assert.IsFalse(FitsSample('rechnung tag:"needs'), 'Wörter davor gelten weiter');
end;

procedure TAtlasBoardSearchTests.TermFindsItsTag;
begin
  Assert.AreEqual('tag:"Bug"', TAtlasBoardSearch.TagTerm('Bug'));
  Assert.AreEqual('tag:"Needs review"', TAtlasBoardSearch.TagTerm('Needs review'));
  Assert.IsTrue(Fits(TAtlasBoardSearch.TagTerm('sagt "ja" dazu'), TArray<string>.Create('sagt "ja" dazu')));
  Assert.IsTrue(Fits(TAtlasBoardSearch.TagTerm('"'), TArray<string>.Create('"')));
  Assert.IsFalse(Fits(TAtlasBoardSearch.TagTerm('sagt "ja" dazu'), TArray<string>.Create('sagt ja dazu')));
end;

procedure TAtlasBoardSearchTests.OtherTextStaysText;
var
  mSearch: TAtlasBoardSearch;
begin
  mSearch := TAtlasBoardSearch.Parse('Stichtag:"heute" "so');
  Assert.AreEqual(2, Integer(Length(mSearch.Words)));
  Assert.AreEqual('stichtag:"heute"', mSearch.Words[0]);
  Assert.AreEqual('"so', mSearch.Words[1]);
  Assert.AreEqual(0, Integer(Length(mSearch.TagNames)));
  Assert.AreEqual('', mSearch.TagPart);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBoardSearchTests);

end.
