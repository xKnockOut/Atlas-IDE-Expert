unit Atlas.IDE.Search.Find.Providers.ValueHits.Tests;

// Tests für den Schalter „Wert“ der Atlas-Suche (#2607) ohne Server: Antwort lesen (Treffer, Schreibweise, Fehler,
// Treffer über mehrere Zeilen), Bereich, Zwischenspeicher und Prüfen der Eingabe. Die Logik mit dem Modus „Wert“
// prüft Atlas.IDE.Search.Find.Providers.Logic.Tests.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Search.Find.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasValueHitsTests = class
  private
    FCalls: Integer;
    FLastText: string;
    FLastWithText: Boolean;
    FAnswer: string;
    FLastArguments: string;
    FSystemColors: Boolean;
    function Request: TAtlasValueRequest;
    function SystemColors: TFunc<Boolean>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ReadsHitsWithForm;
    [Test]
    procedure MultiLineHitEndsWithFirstLine;
    [Test]
    procedure KeepsOnlyHitsInArea;
    [Test]
    procedure AsksOnceForSameText;
    [Test]
    procedure AsksAgainWithoutAnswer;
    [Test]
    procedure ClearForgetsAnswers;
    [Test]
    procedure CheckReportsError;
    [Test]
    procedure CheckWithoutServer;
    [Test]
    procedure EmptyValueAsksNothing;
    /// <summary>Argumente von atlas.server.findValue: Wert, Systemfarben laut Einstellung, Text nur beim
    /// Suchen.</summary>
    [Test]
    procedure BuildsArguments;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.IDE.Search.Find.Providers.ValueHits;

const
  cLines: array[0..2] of string = ('  C := $F0F0F0;', '  C := RGB(240,', '    240, 240);');
  cAnswer = '{"value":15790320,"display":"15790320 ($F0F0F0)","hits":[' +
    '{"line":0,"character":7,"endLine":0,"endCharacter":14,"form":"hex","text":"$F0F0F0"},' +
    '{"line":1,"character":7,"endLine":2,"endCharacter":13,"form":"rgb","text":"RGB(240, 240, 240)"}]}';

function Lines: TArray<string>;
begin
  Result := TArray<string>.Create(cLines[0], cLines[1], cLines[2]);
end;

{ TAtlasValueHitsTests }

procedure TAtlasValueHitsTests.Setup;
begin
  FCalls := 0;
  FLastText := '';
  FLastWithText := False;
  FSystemColors := False;
  FAnswer := cAnswer;
end;

procedure TAtlasValueHitsTests.TearDown;
begin
  FLastText := '';
  FLastArguments := '';
  FAnswer := '';
end;

function TAtlasValueHitsTests.Request: TAtlasValueRequest;
begin
  Result :=
    function(const ACommand: string; AArguments: TJSONArray; ATimeoutMs: Cardinal): string
    begin
      Inc(FCalls);
      try
        FLastWithText := TJSONObject(AArguments.Items[0]).TryGetValue<string>('text', FLastText);
        FLastArguments := ACommand + ' ' + AArguments.ToJSON;
      finally
        AArguments.Free;
      end;
      Result := FAnswer;
    end;
end;

function TAtlasValueHitsTests.SystemColors: TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := FSystemColors;
    end;
end;

procedure TAtlasValueHitsTests.ReadsHitsWithForm;
var
  mValues: IAtlasValueSearch;
  mHits: TArray<TAtlasSearchHit>;
begin
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  mHits := mValues.FindAll(Lines, '$F0F0F0', TAtlasSearchArea.Whole(Lines));
  Assert.AreEqual(2, Integer(Length(mHits)));
  Assert.AreEqual(0, mHits[0].Line);
  Assert.AreEqual(7, mHits[0].Character);
  Assert.AreEqual(7, mHits[0].Length);
  Assert.AreEqual('hex', mHits[0].Note);
  Assert.AreEqual('rgb', mHits[1].Note);
  Assert.AreEqual(cLines[0] + #10 + cLines[1] + #10 + cLines[2], FLastText, 'Zeilen mit #10 an den Server');
  Assert.IsTrue(FLastWithText);
end;

procedure TAtlasValueHitsTests.MultiLineHitEndsWithFirstLine;
var
  mAnswer: TAtlasValueAnswer;
begin
  mAnswer := TAtlasValueAnswer.Parse(cAnswer, Lines);
  Assert.IsTrue(mAnswer.Answered);
  Assert.AreEqual('15790320 ($F0F0F0)', mAnswer.Display);
  Assert.AreEqual(1, mAnswer.Hits[1].Line);
  Assert.AreEqual(Integer(Length(cLines[1])) - 7, mAnswer.Hits[1].Length);
end;

procedure TAtlasValueHitsTests.KeepsOnlyHitsInArea;
var
  mValues: IAtlasValueSearch;
  mHits: TArray<TAtlasSearchHit>;
begin
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  mHits := mValues.FindAll(Lines, '15790320', TAtlasSearchArea.Create(1, 0, 2, 20));
  Assert.AreEqual(1, Integer(Length(mHits)));
  Assert.AreEqual('rgb', mHits[0].Note);
end;

procedure TAtlasValueHitsTests.AsksOnceForSameText;
var
  mValues: IAtlasValueSearch;
begin
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  mValues.FindAll(Lines, '$F0F0F0', TAtlasSearchArea.Whole(Lines));
  mValues.FindAll(Lines, ' $F0F0F0 ', TAtlasSearchArea.Create(0, 0, 0, 20));
  Assert.AreEqual(1, FCalls, 'gleicher Wert, gleicher Text: aus dem Zwischenspeicher');
  mValues.FindAll(Lines, '15790320', TAtlasSearchArea.Whole(Lines));
  Assert.AreEqual(2, FCalls, 'anderer Wert');
end;

procedure TAtlasValueHitsTests.AsksAgainWithoutAnswer;
var
  mValues: IAtlasValueSearch;
begin
  FAnswer := '';
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  Assert.AreEqual(0, Integer(Length(mValues.FindAll(Lines, '1', TAtlasSearchArea.Whole(Lines)))));
  mValues.FindAll(Lines, '1', TAtlasSearchArea.Whole(Lines));
  Assert.AreEqual(2, FCalls, 'ohne Antwort nichts merken');
end;

procedure TAtlasValueHitsTests.ClearForgetsAnswers;
var
  mValues: IAtlasValueSearch;
begin
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  mValues.FindAll(Lines, '1', TAtlasSearchArea.Whole(Lines));
  mValues.Clear;
  mValues.FindAll(Lines, '1', TAtlasSearchArea.Whole(Lines));
  Assert.AreEqual(2, FCalls);
end;

procedure TAtlasValueHitsTests.CheckReportsError;
var
  mValues: IAtlasValueSearch;
  mError: string;
begin
  FAnswer := '{"error":"No value recognizable"}';
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  Assert.AreEqual(Ord(TAtlasValueCheck.Invalid), Ord(mValues.Check('Hallo', mError)));
  Assert.AreEqual('No value recognizable', mError);
  Assert.IsFalse(FLastWithText, 'Prüfen schickt keinen Text');
  Assert.AreEqual(0, Integer(Length(mValues.FindAll(Lines, 'Hallo', TAtlasSearchArea.Whole(Lines)))));
end;

procedure TAtlasValueHitsTests.CheckWithoutServer;
var
  mValues: IAtlasValueSearch;
  mError: string;
begin
  mValues := TAtlasValueHits.Create(nil, nil);
  Assert.AreEqual(Ord(TAtlasValueCheck.NoServer), Ord(mValues.Check('42', mError)));
  Assert.AreEqual(Ord(TAtlasValueCheck.Valid), Ord(mValues.Check('  ', mError)), 'leer ist gültig');
  Assert.AreEqual('', mValues.Display('42'));
end;

procedure TAtlasValueHitsTests.EmptyValueAsksNothing;
var
  mValues: IAtlasValueSearch;
begin
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  Assert.AreEqual(0, Integer(Length(mValues.FindAll(Lines, ' ', TAtlasSearchArea.Whole(Lines)))));
  Assert.AreEqual(0, FCalls);
end;

procedure TAtlasValueHitsTests.BuildsArguments;
var
  mValues: IAtlasValueSearch;
  mError: string;
begin
  mValues := TAtlasValueHits.Create(Request(), SystemColors());
  mValues.Check('42', mError);
  Assert.AreEqual('atlas.server.findValue [{"value":"42","systemColors":false}]', FLastArguments);
  FSystemColors := True;
  mValues.FindAll(TArray<string>.Create('A'), '42', TAtlasSearchArea.Whole(TArray<string>.Create('A')));
  Assert.AreEqual('atlas.server.findValue [{"value":"42","systemColors":true,"text":"A"}]', FLastArguments);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasValueHitsTests);

end.
