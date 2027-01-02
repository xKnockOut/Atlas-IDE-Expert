/// <summary>Tests zum Lesen eines Befehls in der Schreibweise der GitHub-Suche (#3804).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubCommandText.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Teile, Anführungszeichen, Stellen und Fehler.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasGitHubCommandTextTests = class
  public
    /// <summary>Labels, Zuständige und Meilenstein, je hinzufügen und entfernen; Schlüssel ohne Groß/Klein.
    /// </summary>
    [Test]
    procedure ReadsAllKinds;
    /// <summary>Anführungszeichen halten Werte mit Leerzeichen und Doppelpunkt zusammen und gehören nicht zum
    /// Wert.</summary>
    [Test]
    procedure QuotesKeepValuesTogether;
    /// <summary>Anführungszeichen mitten im Wert gehören dazu; zwischen Anführungszeichen stehen sie als \".</summary>
    [Test]
    procedure InnerQuotesBelongToValue;
    /// <summary>Stelle des Teils und seines Werts, beides ab 0.</summary>
    [Test]
    procedure KnowsPlaces;
    /// <summary>„-milestone:“ braucht keinen Wert, die übrigen schon.</summary>
    [Test]
    procedure MissingValueIsAProblem;
    /// <summary>Unbekannte Wörter und Schlüssel mit ihrer Stelle; die übrigen Teile bleiben lesbar.</summary>
    [Test]
    procedure UnknownWordIsAProblem;
    /// <summary>Ein offenes Anführungszeichen; der angefangene Wert ist für die Vorschläge trotzdem da.</summary>
    [Test]
    procedure OpenQuoteIsAProblem;
    /// <summary>Zwei Meilensteine sind einer zu viel; alten entfernen und neuen setzen geht.</summary>
    [Test]
    procedure OnlyOneMilestone;
    /// <summary>Dasselbe hinzufügen und entfernen widerspricht sich, auch in anderer Schreibweise.</summary>
    [Test]
    procedure ContradictionIsAProblem;
    /// <summary>Leerer Text und Leerraum.</summary>
    [Test]
    procedure EmptyHasNoParts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.GitHubCommandText;

/// <summary>Teile als „±Art=Wert“, mit Semikolon; Art: ? unbekannt, l Label, a Zuständige, m Meilenstein.</summary>
function Shown(const ACommand: TAtlasGitHubCommand): string;
const
  cKinds: array[TAtlasGitHubCommandKind] of string = ('?', 'l', 'a', 'm');
  cSigns: array[Boolean] of string = ('+', '-');
var
  mPart: TAtlasGitHubCommandPart;
begin
  Result := '';
  for mPart in ACommand.Parts do
  begin
    Result := Result + cSigns[mPart.Remove] + cKinds[mPart.Kind] + '=' + mPart.Value + ';';
  end;
end;

/// <summary>Teile und Fehler von AText wie erwartet; der Fehler steht an der Stelle AStart mit ALength Zeichen.
/// </summary>
procedure AssertProblem(const AText, AParts: string; AProblem: TAtlasGitHubCommandProblem; AStart, ALength: Integer);
var
  mCommand: TAtlasGitHubCommand;
begin
  mCommand := TAtlasGitHubCommand.Read(AText);
  Assert.AreEqual(AParts, Shown(mCommand), AText);
  Assert.AreEqual(Ord(AProblem), Ord(mCommand.Problem), AText);
  Assert.AreEqual(AStart, mCommand.ProblemPlace.Start, AText + ': Anfang');
  Assert.AreEqual(ALength, mCommand.ProblemPlace.Length, AText + ': Länge');
end;

{ TAtlasGitHubCommandTextTests }

procedure TAtlasGitHubCommandTextTests.ReadsAllKinds;
begin
  AssertProblem('label:bug -Label:doku assignee:@me -assignee:kim milestone:v2 -milestone:v1',
    '+l=bug;-l=doku;+a=@me;-a=kim;+m=v2;-m=v1;', TAtlasGitHubCommandProblem.None, 0, 0);
end;

procedure TAtlasGitHubCommandTextTests.QuotesKeepValuesTogether;
begin
  AssertProblem('  label:"good first issue"  milestone:"v2.6: Editor" ', '+l=good first issue;+m=v2.6: Editor;',
    TAtlasGitHubCommandProblem.None, 0, 0);
end;

procedure TAtlasGitHubCommandTextTests.InnerQuotesBelongToValue;
begin
  AssertProblem('label:5" label:"5\" Display" milestone:"a\b"', '+l=5";+l=5" Display;+m=a\b;',
    TAtlasGitHubCommandProblem.None, 0, 0);
  AssertProblem('label:"5\"', '+l=5";', TAtlasGitHubCommandProblem.OpenQuote, 0, 10);
  Assert.AreEqual('"5\" Display"', TAtlasGitHubCommandText.Quoted('5" Display'));
  Assert.AreEqual('bug', TAtlasGitHubCommandText.Quoted('bug'));
  Assert.AreEqual('"good first issue"', TAtlasGitHubCommandText.Quoted('good first issue'));
  Assert.AreEqual('5"', TAtlasGitHubCommandText.Quoted('5"'));
  Assert.AreEqual('"\"neu\""', TAtlasGitHubCommandText.Quoted('"neu"'));
end;

procedure TAtlasGitHubCommandTextTests.KnowsPlaces;
var
  mCommand: TAtlasGitHubCommand;
begin
  mCommand := TAtlasGitHubCommand.Read(' -label:"a b"');
  Assert.AreEqual(1, mCommand.Parts[0].Place.Start);
  Assert.AreEqual(12, mCommand.Parts[0].Place.Length);
  Assert.AreEqual(8, mCommand.Parts[0].ValuePlace.Start);
  Assert.AreEqual(5, mCommand.Parts[0].ValuePlace.Length);
end;

procedure TAtlasGitHubCommandTextTests.MissingValueIsAProblem;
begin
  AssertProblem('label:', '+l=;', TAtlasGitHubCommandProblem.MissingValue, 0, 6);
  AssertProblem('label:bug assignee:""', '+l=bug;+a=;', TAtlasGitHubCommandProblem.MissingValue, 10, 11);
  AssertProblem('milestone:', '+m=;', TAtlasGitHubCommandProblem.MissingValue, 0, 10);
  AssertProblem('-label: bug', '-l=;+?=;', TAtlasGitHubCommandProblem.MissingValue, 0, 7);
  AssertProblem('-milestone:', '-m=;', TAtlasGitHubCommandProblem.None, 0, 0);
end;

procedure TAtlasGitHubCommandTextTests.UnknownWordIsAProblem;
begin
  AssertProblem('label:bug wip', '+l=bug;+?=;', TAtlasGitHubCommandProblem.UnknownWord, 10, 3);
  AssertProblem('state:closed label:bug', '+?=;+l=bug;', TAtlasGitHubCommandProblem.UnknownWord, 0, 12);
  AssertProblem('-', '-?=;', TAtlasGitHubCommandProblem.UnknownWord, 0, 1);
end;

procedure TAtlasGitHubCommandTextTests.OpenQuoteIsAProblem;
begin
  AssertProblem('label:"good first', '+l=good first;', TAtlasGitHubCommandProblem.OpenQuote, 0, 17);
end;

procedure TAtlasGitHubCommandTextTests.OnlyOneMilestone;
begin
  AssertProblem('milestone:v1 milestone:v2', '+m=v1;+m=v2;', TAtlasGitHubCommandProblem.SecondMilestone, 13, 12);
  AssertProblem('-milestone:v1 milestone:v2', '-m=v1;+m=v2;', TAtlasGitHubCommandProblem.None, 0, 0);
end;

procedure TAtlasGitHubCommandTextTests.ContradictionIsAProblem;
begin
  AssertProblem('label:bug -label:Bug', '+l=bug;-l=Bug;', TAtlasGitHubCommandProblem.Contradiction, 10, 10);
{$IFDEF MSWINDOWS}
  // Unter Linux gleicht AnsiSameText ohne cwstring nur ASCII ohne Groß/Klein ab.
  AssertProblem('label:Öffentlich -label:öffentlich', '+l=Öffentlich;-l=öffentlich;',
    TAtlasGitHubCommandProblem.Contradiction, 17, 17);
{$ENDIF}
  AssertProblem('-assignee:kim label:kim', '-a=kim;+l=kim;', TAtlasGitHubCommandProblem.None, 0, 0);
end;

procedure TAtlasGitHubCommandTextTests.EmptyHasNoParts;
begin
  AssertProblem('', '', TAtlasGitHubCommandProblem.Empty, 0, 0);
  AssertProblem('  ', '', TAtlasGitHubCommandProblem.Empty, 0, 0);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGitHubCommandTextTests);

end.
