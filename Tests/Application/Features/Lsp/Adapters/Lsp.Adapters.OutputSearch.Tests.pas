unit Lsp.Adapters.OutputSearch.Tests;

// Tests des Befehls atlas.server.findOutputSource (#2613): Zeilen und Grenze aus den Argumenten, Antwort je Zeile
// mit Muster, Stelle, Werten und anderer Sprache, Dienst erst beim ersten Aufruf; mit outputRoutines nur
// Ausgabestellen samt Aufruf, Routine und gleichem Text (#4002).

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.OutputSearch;

type
  [TestFixture]
  TLspOutputSearchTests = class
  private
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FReads: Integer;
    /// <summary>Der Index entsteht noch.</summary>
    FIndexing: Boolean;
    function NewSearch: TLspOutputSearch;
    /// <summary>Zweite Unit mit einem Logger-Aufruf und einer Zuweisung desselben Texts.</summary>
    procedure AddDataUnit;
    /// <summary>Antwort von ASearch auf den eingefügten Text AText als JSON-Text; ARoutines: Argument
    /// outputRoutines als JSON-Text ('' = ohne).</summary>
    function Find(ASearch: TLspOutputSearch; const AText: string; const ARoutines: string = ''): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RequestSplitsLines;
    [Test]
    procedure AnswerPerLine;
    [Test]
    procedure ReadsUnitsOnlyWhenAsked;
    [Test]
    procedure RequestReadsOutputRoutines;
    [Test]
    procedure SitesNameCallAndRoutine;
    /// <summary>Solange der Index entsteht, sagt die Antwort es dazu: Es können Units fehlen.</summary>
    [Test]
    procedure AnswerTellsWhileIndexing;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex;

const
  cUnit =
    'unit uLauf;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cTexts: array[0..0] of TAtlasText = ('#10 +
    '    (De: ''Zeitgrenze von %d s erreicht, Lauf abgebrochen.''; En: ''Time limit of %d s reached, run aborted.''));'#10 +
    'implementation'#10 +
    'end.'#10;
  cDataUnit =
    'unit uData;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'procedure TData.Connect;'#10 +
    'begin'#10 +
    '  FLog.Warn(Format(''Verbindung zu %s getrennt, neuer Versuch in %d s'', [FServer, 5]));'#10 +
    '  S := ''Verbindung zu %s getrennt, neuer Versuch in %d s'';'#10 +
    'end;'#10 +
    'end.'#10;

{ TLspOutputSearchTests }

procedure TLspOutputSearchTests.Setup;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FReads := 0;
  FIndexing := False;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'uLauf';
  mUnit.FileName := '/p/uLauf.pas';
  mUnit.Stamp := 1;
  FIndex.AddUnit(mUnit);
  FTexts.Add(mUnit.FileName, cUnit);
end;

procedure TLspOutputSearchTests.AddDataUnit;
var
  mUnit: TUnitIndex;
begin
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'uData';
  mUnit.FileName := '/p/uData.pas';
  mUnit.Stamp := 1;
  SetLength(mUnit.Symbols, 1);
  mUnit.Symbols[0].Name := 'Connect';
  mUnit.Symbols[0].Container := 'TData';
  mUnit.Symbols[0].Kind := TIndexSymbolKind.Method;
  mUnit.Symbols[0].Range := TTextRange.Create(3, 0, 7, 4);
  FIndex.AddUnit(mUnit);
  FTexts.Add(mUnit.FileName, cDataUnit);
end;

procedure TLspOutputSearchTests.TearDown;
begin
  FTexts.Free;
  FTexts := nil;
  FIndex := nil;
end;

function TLspOutputSearchTests.NewSearch: TLspOutputSearch;
var
  mTexts: TDictionary<string, string>;
  mSelf: TLspOutputSearchTests;
begin
  mTexts := FTexts;
  mSelf := Self;
  Result := TLspOutputSearch.Create(FIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mSelf.FReads);
      Result := mTexts.TryGetValue(AFileName, AText);
    end,
    function: Boolean
    begin
      Result := mSelf.FIndexing;
    end);
end;

function TLspOutputSearchTests.Find(ASearch: TLspOutputSearch; const AText, ARoutines: string): string;
var
  mArguments: TJSONArray;
  mArgument: TJSONObject;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  try
    mArgument := TJSONObject.Create;
    mArgument.AddPair('text', AText);
    if ARoutines <> '' then
    begin
      mArgument.AddPair('outputRoutines', TJSONObject.ParseJSONValue(ARoutines));
    end;
    mArguments.AddElement(mArgument);
    mAnswer := ASearch.Execute(mArguments);
    try
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
  end;
end;

procedure TLspOutputSearchTests.RequestSplitsLines;
var
  mArguments: TJSONArray;
  mRequest: TLspOutputRequest;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"text": " eins \r\n\r\nzwei\n", "limit": 99}'));
    mRequest := TLspOutputRequest.From(mArguments);
    Assert.AreEqual(2, Integer(Length(mRequest.Lines)));
    Assert.AreEqual('eins', mRequest.Lines[0]);
    Assert.AreEqual('zwei', mRequest.Lines[1]);
    Assert.AreEqual(TLspOutputSearch.cMaxLimit, mRequest.Limit);
  finally
    mArguments.Free;
  end;
  mRequest := TLspOutputRequest.From(nil);
  Assert.AreEqual(0, Integer(Length(mRequest.Lines)));
  Assert.AreEqual(TLspOutputSearch.cDefaultLimit, mRequest.Limit);
end;

procedure TLspOutputSearchTests.AnswerPerLine;
var
  mSearch: TLspOutputSearch;
  mAnswer: string;
begin
  mSearch := NewSearch;
  try
    mAnswer := Find(mSearch, 'Time limit of 600 s reached, run aborted.'#10'nichts davon steht im Quelltext');
  finally
    mSearch.Free;
  end;
  Assert.IsTrue(mAnswer.Contains('"units":1'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('{"text":"Time limit of 600 s reached, run aborted.","matches":[{"pattern":' +
    '"Time limit of %d s reached, run aborted.","file":"/p/uLauf.pas","line":4,'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"values":"%d = 600","partner":"Zeitgrenze von %d s erreicht, Lauf abgebrochen."'),
    mAnswer);
  Assert.IsTrue(mAnswer.Contains('{"text":"nichts davon steht im Quelltext","matches":[]}'), mAnswer);
end;

procedure TLspOutputSearchTests.ReadsUnitsOnlyWhenAsked;
var
  mSearch: TLspOutputSearch;
begin
  mSearch := NewSearch;
  try
    Find(mSearch, '');
    Assert.AreEqual(0, FReads, 'ohne Zeile liest der Dienst nichts');
    Find(mSearch, 'Zeitgrenze von 5 s erreicht, Lauf abgebrochen.');
    Assert.AreEqual(1, FReads);
    Find(mSearch, 'Zeitgrenze von 6 s erreicht, Lauf abgebrochen.');
    Assert.AreEqual(1, FReads, 'unveränderte Units nicht neu');
  finally
    mSearch.Free;
  end;
end;

procedure TLspOutputSearchTests.RequestReadsOutputRoutines;
var
  mArguments: TJSONArray;
  mRequest: TLspOutputRequest;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue('{"text": "a", "outputRoutines": [" TLogger.Warn ", "", 3]}'));
    mRequest := TLspOutputRequest.From(mArguments);
    Assert.IsTrue(mRequest.Sites);
    Assert.AreEqual(1, Integer(Length(mRequest.OutputRoutines)));
    Assert.AreEqual('TLogger.Warn', mRequest.OutputRoutines[0]);
  finally
    mArguments.Free;
  end;
  Assert.IsFalse(TLspOutputRequest.From(nil).Sites, 'ohne outputRoutines alle Muster wie bisher');
end;

procedure TLspOutputSearchTests.SitesNameCallAndRoutine;
var
  mSearch: TLspOutputSearch;
  mWith, mWithout: string;
begin
  AddDataUnit;
  mSearch := NewSearch;
  try
    mWith := Find(mSearch, 'Verbindung zu FB getrennt, neuer Versuch in 5 s', '["TLogger.Warn"]');
    mWithout := Find(mSearch, 'Verbindung zu FB getrennt, neuer Versuch in 5 s', '[]');
  finally
    mSearch.Free;
  end;
  Assert.IsTrue(mWith.Contains('"file":"/p/uData.pas","line":5,'), mWith);
  Assert.IsTrue(mWith.Contains('"call":"FLog.Warn","routine":"TData.Connect","exact":false'), mWith);
  Assert.IsFalse(mWith.Contains('"line":6'), 'Zuweisung ist keine Ausgabestelle: ' + mWith);
  Assert.IsTrue(mWithout.Contains('"matches":[]'), 'TLogger.Warn nicht eingetragen: ' + mWithout);
end;

procedure TLspOutputSearchTests.AnswerTellsWhileIndexing;
var
  mSearch: TLspOutputSearch;
begin
  mSearch := NewSearch;
  try
    FIndexing := True;
    Assert.IsTrue(Find(mSearch, 'fremd', '[]').Contains('"indexing":true'));
    FIndexing := False;
    Assert.IsFalse(Find(mSearch, 'fremd', '[]').Contains('"indexing"'), 'fertig: ohne den Hinweis');
  finally
    mSearch.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TLspOutputSearchTests);

end.
