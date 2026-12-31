/// <summary>Tests der Liste „Offene Issues zu dieser Unit“ (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionList.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

type
  /// <summary>Titel, Zeilen und Sprungziele.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionListTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Zwei Issues zu Shop.Kasse.</summary>
    FBook: IAtlasMentionBook;
    /// <summary>Nennung im Issue AKey ab Zeile AFrom bis ATo.</summary>
    function Lines(const AKey, ACommit: string; AFrom, ATo: Integer): TAtlasIssueMention;
    /// <summary>Nennung von ASymbol im Issue AKey.</summary>
    function Symbol(const AKey, ASymbol: string): TAtlasIssueMention;
  public
    /// <summary>Deutsche Texte und das Buch.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Titel mit Anzahl und Stand, je Issue seine Stellen ohne Doppelte.</summary>
    [Test]
    procedure RowsWithPlaces;
    /// <summary>Kein Issue, noch nichts geholt, gescheitert, alter Stand nach einem Fehler.</summary>
    [Test]
    procedure TitlesWithoutRows;
    /// <summary>Kommt noch etwas, wartet nur die leere Liste.</summary>
    [Test]
    procedure WaitsOnlyWithoutRows;
    /// <summary>Sprung zum Kopf, ohne Kopf zur genannten Zeile, nie hinter das Ende.</summary>
    [Test]
    procedure LineOfPlace;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.MentionBook,
  Atlas.IDE.Tracker.Issues.Internals.MentionList;

const
  /// <summary>Unit des Buchs.</summary>
  cUnit = 'Shop.Kasse';

{ TAtlasMentionListTests }

function TAtlasMentionListTests.Lines(const AKey, ACommit: string; AFrom, ATo: Integer): TAtlasIssueMention;
begin
  Result := Default(TAtlasIssueMention);
  Result.IssueKey := AKey;
  Result.UnitName := cUnit;
  Result.Kind := TAtlasMentionKind.FileLine;
  Result.Line := AFrom;
  Result.LineTo := ATo;
  Result.Commit := ACommit;
end;

function TAtlasMentionListTests.Symbol(const AKey, ASymbol: string): TAtlasIssueMention;
begin
  Result := Lines(AKey, '', 0, 0);
  Result.Kind := TAtlasMentionKind.Method;
  Result.Symbol := ASymbol;
end;

procedure TAtlasMentionListTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FBook := TAtlasMentionBook.Create([TAtlasIssueText.Create('#7', 'Buchen', ''), TAtlasIssueText.Create('#8', '', '')],
    [Symbol('#7', 'TKasse.Buchen'), Lines('#7', '', 120, 120), Lines('#7', '', 5, 9), Symbol('#7', 'TKasse.Buchen'),
    Symbol('#8', ''), Lines('#8', 'ab12cd34ef', 3, 3)], nil,
    TTimeZone.Local.ToUniversalTime(EncodeDate(2026, 12, 22) + EncodeTime(8, 5, 0, 0)));
end;

procedure TAtlasMentionListTests.TearDown;
begin
  FBook := nil;
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasMentionListTests.RowsWithPlaces;
var
  mList: TAtlasMentionList;
begin
  mList := TAtlasMentionLists.ListOf(FBook, cUnit, False, TAtlasCiFetchError.None);
  Assert.AreEqual('Offene Issues zu Shop.Kasse: 2 (Stand 22.12.2026 08:05)', mList.Title);
  Assert.AreEqual(2, Integer(Length(mList.Rows)));
  Assert.AreEqual('#7 Buchen', mList.Rows[0].Text);
  Assert.AreEqual(3, Integer(Length(mList.Rows[0].Places)));
  Assert.AreEqual('TKasse.Buchen', mList.Rows[0].Places[0].Text);
  Assert.AreEqual('Zeile 120', mList.Rows[0].Places[1].Text);
  Assert.AreEqual('Zeilen 5–9', mList.Rows[0].Places[2].Text);
  Assert.AreEqual(5, mList.Rows[0].Places[2].Mention.Line);
  Assert.AreEqual('#8', mList.Rows[1].Text);
  Assert.AreEqual('nennt die Unit', mList.Rows[1].Places[0].Text);
  Assert.AreEqual('Zeile 3 im Stand ab12cd3', mList.Rows[1].Places[1].Text);
end;

procedure TAtlasMentionListTests.TitlesWithoutRows;
begin
  Assert.AreEqual('Kein offenes Issue nennt Shop.Lager (Stand 22.12.2026 08:05)',
    TAtlasMentionLists.ListOf(FBook, 'Shop.Lager', False, TAtlasCiFetchError.None).Title);
  Assert.AreEqual('Offene Issues zu Shop.Lager: werden noch geholt und zugeordnet …',
    TAtlasMentionLists.ListOf(nil, 'Shop.Lager', True, TAtlasCiFetchError.None).Title);
  Assert.AreEqual('Offene Issues zu Shop.Lager nicht abrufbar: Tracker nicht erreichbar.',
    TAtlasMentionLists.ListOf(nil, 'Shop.Lager', False, TAtlasCiFetchError.Network).Title);
  Assert.AreEqual('Kein offenes Issue nennt Shop.Lager (Stand 22.12.2026 08:05) · letzte Abfrage gescheitert: ' +
    'Tracker nicht erreichbar.',
    TAtlasMentionLists.ListOf(FBook, 'Shop.Lager', False, TAtlasCiFetchError.Network).Title);
end;

procedure TAtlasMentionListTests.WaitsOnlyWithoutRows;
var
  mList: TAtlasMentionList;
begin
  mList := TAtlasMentionLists.ListOf(FBook, 'Shop.Lager', True, TAtlasCiFetchError.Network);
  Assert.IsTrue(mList.Waiting, 'das Buch stammt aus einem anderen Projekt');
  Assert.AreEqual('Offene Issues zu Shop.Lager: werden noch geholt und zugeordnet …', mList.Title);
  Assert.IsFalse(TAtlasMentionLists.ListOf(FBook, cUnit, True, TAtlasCiFetchError.None).Waiting);
  Assert.IsFalse(TAtlasMentionLists.ListOf(nil, cUnit, False, TAtlasCiFetchError.Network).Waiting);
end;

procedure TAtlasMentionListTests.LineOfPlace;
const
  cText = 'unit Shop.Kasse;'#13#10'implementation'#13#10'procedure TKasse.Buchen;'#13#10'end.';
begin
  Assert.AreEqual(3, TAtlasMentionLists.LineOf(cText, Symbol('#7', 'TKasse.Buchen')));
  Assert.AreEqual(1, TAtlasMentionLists.LineOf(cText, Symbol('#7', 'TKasse.Fehlt')));
  Assert.AreEqual(2, TAtlasMentionLists.LineOf(cText, Lines('#7', '', 2, 2)));
  Assert.AreEqual(4, TAtlasMentionLists.LineOf(cText, Lines('#7', '', 99, 99)));
  Assert.AreEqual(1, TAtlasMentionLists.LineOf('', Symbol('#7', '')));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionListTests);

end.
