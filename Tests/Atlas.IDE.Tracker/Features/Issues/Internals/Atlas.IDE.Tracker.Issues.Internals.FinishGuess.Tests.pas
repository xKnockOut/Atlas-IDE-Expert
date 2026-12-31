/// <summary>Tests zur Anfrage der KI-Einschätzung beim Beenden (#2053) und zum Lesen der Antwort, ohne
/// Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Internals.FinishGuess.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck,
  Atlas.Plugin.Localization.Language;

type
  /// <summary>Tests von TAtlasFinishGuessing.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasFinishGuessTests = class
  private
    FLanguage: TAtlasLanguage;
    FItems: TArray<string>;
    FExcerpt: TAtlasFinishExcerpt;
    /// <summary>Auszug zu AItems aus der neuen Datei C:\Src\Laden.pas mit AText.</summary>
    class function ExcerptOf(const AItems: TArray<string>; const AText: string): TAtlasFinishExcerpt; static;
    /// <summary>Antwort AJson zu FItems und FExcerpt lesen; sie muss lesbar sein.</summary>
    function Read(const AJson: string): TArray<TAtlasFinishGuess>;
  public
    /// <summary>Zwei Punkte, eine geänderte Datei, Oberfläche deutsch.</summary>
    [Setup]
    procedure SetUp;
    /// <summary>Sprache zurücksetzen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Anfrage nennt Punkte mit Nummer, dann den Auszug; die Anweisung verlangt Vorsicht und die Sprache
    /// der Oberfläche.</summary>
    [Test]
    procedure RequestHoldsItemsAndExcerpt;
    /// <summary>Die Antwort bekommt Platz je Punkt.</summary>
    [Test]
    procedure TokensFollowTheItems;
    /// <summary>Auch mit der Höchstzahl langer Punkte bleiben Anfrage und Antwort in ihren Grenzen, und der Auszug
    /// behält Platz.</summary>
    [Test]
    procedure MostItemsStayInTheLimit;
    /// <summary>Je Punkt die belegende Stelle mit vollem Pfad und Grund.</summary>
    [Test]
    procedure ReadsCoveredItems;
    /// <summary>Erfundene Dateien und Zeilen, die nicht im Auszug stehen, belegen nichts.</summary>
    [Test]
    procedure InventedPlacesCoverNothing;
    /// <summary>„covered“: false gilt auch mit Stelle.</summary>
    [Test]
    procedure UncoveredStaysUncovered;
    /// <summary>Fehlende Punkte sind nicht erkennbar, fremde Nummern zählen nicht, bei doppelten gilt die letzte.
    /// </summary>
    [Test]
    procedure MissingAndForeignNumbers;
    /// <summary>Antworten im Codeblock und mit Text darum sind lesbar.</summary>
    [Test]
    procedure ReadsAnswersInACodeBlock;
    /// <summary>Ohne JSON oder ohne „items“ ist die Antwort nicht lesbar.</summary>
    [Test]
    procedure RefusesOtherAnswers;
    /// <summary>Ein langer oder mehrzeiliger Grund wird eine kurze Zeile.</summary>
    [Test]
    procedure ShortensTheReason;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Internals.FinishGuess;

const
  /// <summary>Wurzel der Arbeitskopie.</summary>
  cRoot = 'C:\Src';
  /// <summary>Punkt 1 belegt durch Zeile 2, Punkt 2 nicht.</summary>
  cAnswer = '{"items":[{"n":1,"covered":true,"file":"Laden.pas","line":2,"why":"Licht geht an"},' +
    '{"n":2,"covered":false,"file":"","line":0,"why":""}]}';

{ TAtlasFinishGuessTests }

procedure TAtlasFinishGuessTests.SetUp;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FItems := TArray<string>.Create('Licht beim Öffnen', 'Handtest');
  FExcerpt := ExcerptOf(FItems, 'Kasse(1);'#13#10'Licht(True);');
end;

procedure TAtlasFinishGuessTests.TearDown;
begin
  FItems := nil;
  FExcerpt := Default(TAtlasFinishExcerpt);
  TAtlasTextLanguage.Current := FLanguage;
end;

class function TAtlasFinishGuessTests.ExcerptOf(const AItems: TArray<string>; const AText: string):
  TAtlasFinishExcerpt;
var
  mExcerpts: TAtlasFinishExcerpts;
  mChange: TAtlasChangedFile;
begin
  mChange := Default(TAtlasChangedFile);
  mChange.FileName := 'C:\Src\Laden.pas';
  mChange.Whole := True;
  mExcerpts := TAtlasFinishExcerpts.Create(cRoot);
  try
    mExcerpts.Add(mChange, AText);
    Result := mExcerpts.Build(TAtlasFinishGuessing.RoomFor(AItems));
  finally
    mExcerpts.Free;
  end;
end;

function TAtlasFinishGuessTests.Read(const AJson: string): TArray<TAtlasFinishGuess>;
begin
  Assert.IsTrue(TAtlasFinishGuessing.TryParse(AJson, FItems, FExcerpt, Result), AJson);
end;

procedure TAtlasFinishGuessTests.RequestHoldsItemsAndExcerpt;
var
  mRequest: TAtlasAiTextRequest;
begin
  mRequest := TAtlasFinishGuessing.Request(FItems, FExcerpt);
  Assert.IsTrue(mRequest.Task.StartsWith('Checklist items:'#10'1. Licht beim Öffnen'#10'2. Handtest'#10#10 +
    'Changed files'), mRequest.Task);
  Assert.IsTrue(mRequest.Task.EndsWith('2: Licht(True);'#10), mRequest.Task);
  Assert.IsTrue(mRequest.Instructions.Contains('A wrong "true" is worse than a "false".'));
  Assert.IsTrue(mRequest.Instructions.Contains('in German'), mRequest.Instructions);
  Assert.AreEqual('', mRequest.FileName, 'mehrere Dateien: vorher einzeln gefiltert');
  TAtlasTextLanguage.Current := TAtlasLanguage.English;
  Assert.IsTrue(TAtlasFinishGuessing.Request(FItems, FExcerpt).Instructions.Contains('in English'));
end;

procedure TAtlasFinishGuessTests.TokensFollowTheItems;
begin
  Assert.AreEqual(Integer(TAtlasFinishGuessing.cBaseTokens + 2 * TAtlasFinishGuessing.cItemTokens),
    TAtlasFinishGuessing.Request(FItems, FExcerpt).MaxTokens);
end;

procedure TAtlasFinishGuessTests.MostItemsStayInTheLimit;
var
  mItems: TArray<string>;
  mIndex: Integer;
  mRequest: TAtlasAiTextRequest;
begin
  mItems := nil;
  SetLength(mItems, TAtlasFinishGuessing.cMaxItems);
  for mIndex := 0 to High(mItems) do
  begin
    mItems[mIndex] := StringOfChar('p', 900);
  end;
  mRequest := TAtlasFinishGuessing.Request(mItems, ExcerptOf(mItems, string.Join(#10, TArray<string>.Create('Kasse;',
    StringOfChar('b', 100), StringOfChar('c', 60000)))));
  Assert.IsTrue(mRequest.Task.Contains('2: ' + StringOfChar('b', 100)), 'Auszug trotz vieler Punkte');
  Assert.IsFalse(mRequest.Task.Contains(StringOfChar('p', TAtlasFinishGuessing.cMaxItem)), 'Punkt gekürzt');
  Assert.IsTrue(Length(mRequest.Task) <= TAtlasFinishGuessing.cMaxInput, Length(mRequest.Task).ToString);
  Assert.IsTrue(mRequest.MaxTokens <= 4096, 'so viel liefert jedes Modell');
end;

procedure TAtlasFinishGuessTests.ReadsCoveredItems;
var
  mGuesses: TArray<TAtlasFinishGuess>;
begin
  mGuesses := Read(cAnswer);
  Assert.AreEqual(Integer(2), Integer(Length(mGuesses)));
  Assert.AreEqual('Licht beim Öffnen', mGuesses[0].Item);
  Assert.IsTrue(mGuesses[0].Covered);
  Assert.AreEqual('C:\Src\Laden.pas', mGuesses[0].FileName);
  Assert.AreEqual(Integer(2), mGuesses[0].Line);
  Assert.AreEqual('Licht geht an', mGuesses[0].Why);
  Assert.AreEqual('Handtest', mGuesses[1].Item);
  Assert.IsFalse(mGuesses[1].Covered);
end;

procedure TAtlasFinishGuessTests.InventedPlacesCoverNothing;
var
  mGuesses: TArray<TAtlasFinishGuess>;
begin
  mGuesses := Read('{"items":[{"n":1,"covered":true,"file":"Kasse.pas","line":2,"why":"erfunden"},' +
    '{"n":2,"covered":true,"file":"Laden.pas","line":7,"why":"erfunden"}]}');
  Assert.IsFalse(mGuesses[0].Covered, 'Datei erfunden');
  Assert.AreEqual('', mGuesses[0].Why);
  Assert.IsFalse(mGuesses[1].Covered, 'Zeile erfunden');
  Assert.AreEqual(Integer(0), mGuesses[1].Line);
end;

procedure TAtlasFinishGuessTests.UncoveredStaysUncovered;
begin
  Assert.IsFalse(Read('{"items":[{"n":1,"covered":false,"file":"Laden.pas","line":2,"why":"nein"}]}')[0].Covered);
  Assert.IsFalse(Read('{"items":[{"n":1,"file":"Laden.pas","line":2}]}')[0].Covered, 'ohne Angabe');
end;

procedure TAtlasFinishGuessTests.MissingAndForeignNumbers;
var
  mGuesses: TArray<TAtlasFinishGuess>;
begin
  mGuesses := Read('{"items":[{"n":9,"covered":true,"file":"Laden.pas","line":1,"why":"a"},' +
    '{"n":0,"covered":true,"file":"Laden.pas","line":1,"why":"b"},' +
    '{"n":2,"covered":true,"file":"Laden.pas","line":1,"why":"c"},' +
    '{"n":2,"covered":true,"file":"Laden.pas","line":2,"why":"d"},7]}');
  Assert.AreEqual(Integer(2), Integer(Length(mGuesses)));
  Assert.IsFalse(mGuesses[0].Covered, 'fehlt in der Antwort');
  Assert.AreEqual('Licht beim Öffnen', mGuesses[0].Item);
  Assert.AreEqual('d', mGuesses[1].Why);
  Assert.AreEqual(Integer(2), mGuesses[1].Line);
end;

procedure TAtlasFinishGuessTests.ReadsAnswersInACodeBlock;
begin
  Assert.IsTrue(Read('Hier die Antwort:'#10'```json'#10 + cAnswer + #10'```'#10'Fertig.')[0].Covered);
end;

procedure TAtlasFinishGuessTests.RefusesOtherAnswers;
var
  mText: string;
  mGuesses: TArray<TAtlasFinishGuess>;
begin
  for mText in TArray<string>.Create('', 'Das weiß ich nicht.', '{"items":', '{"punkte":[]}', '{"items":3}') do
  begin
    Assert.IsFalse(TAtlasFinishGuessing.TryParse(mText, FItems, FExcerpt, mGuesses), mText);
    Assert.AreEqual(Integer(0), Integer(Length(mGuesses)), mText);
  end;
end;

procedure TAtlasFinishGuessTests.ShortensTheReason;
var
  mWhy: string;
begin
  mWhy := Read('{"items":[{"n":1,"covered":true,"file":"Laden.pas","line":2,"why":"eins\nzwei ' +
    StringOfChar('w', 400) + '"}]}')[0].Why;
  Assert.IsTrue(mWhy.StartsWith('eins zwei www'), mWhy);
  Assert.AreEqual(Integer(TAtlasFinishGuessing.cMaxReason), Integer(Length(mWhy)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFinishGuessTests);

end.
