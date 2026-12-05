unit Lsp.OutputSearch.Tests;

// Tests des Befehls atlas.server.findOutputSource (#2613): Zeilen und Grenze aus den Argumenten, Antwort je Zeile
// mit Muster, Stelle, Werten und anderer Sprache, Dienst erst beim ersten Aufruf.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Lsp.OutputSearch;

type
  [TestFixture]
  TLspOutputSearchTests = class
  private
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FReads: Integer;
    function NewSearch: TLspOutputSearch;
    /// <summary>Antwort von ASearch auf den eingefügten Text AText als JSON-Text.</summary>
    function Find(ASearch: TLspOutputSearch; const AText: string): string;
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
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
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

{ TLspOutputSearchTests }

procedure TLspOutputSearchTests.Setup;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FReads := 0;
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'uLauf';
  mUnit.FileName := '/p/uLauf.pas';
  mUnit.Stamp := 1;
  FIndex.AddUnit(mUnit);
  FTexts.Add(mUnit.FileName, cUnit);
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
    end);
end;

function TLspOutputSearchTests.Find(ASearch: TLspOutputSearch; const AText: string): string;
var
  mArguments: TJSONArray;
  mArgument: TJSONObject;
  mAnswer: TJSONValue;
begin
  mArguments := TJSONArray.Create;
  try
    mArgument := TJSONObject.Create;
    mArgument.AddPair('text', AText);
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

initialization
  TDUnitX.RegisterTestFixture(TLspOutputSearchTests);

end.
