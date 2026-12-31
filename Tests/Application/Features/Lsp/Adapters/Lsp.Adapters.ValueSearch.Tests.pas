unit Lsp.Adapters.ValueSearch.Tests;

// Tests des Befehls atlas.server.findValue (#2607): Fundstellen in einem mitgeschickten Text, Konstanten aus dem
// Index, Datei über uri, nur Prüfen der Eingabe und Fehler bei nicht lesbarer Eingabe.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLspValueSearchTests = class
  private
    FIndex: ISymbolIndex;
    FReads: Integer;
    function ReadFile(const AFileName: string; out AText: string): Boolean;
    /// <summary>Antwort auf AArgument (JSON-Objekt) als JSON-Text.</summary>
    function Run(const AArgument: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FindsAllNotationsInText;
    [Test]
    procedure ConstantComesFromIndex;
    [Test]
    procedure ReadsFileForUri;
    [Test]
    procedure ChecksValueWithoutText;
    [Test]
    procedure RejectsTextWithoutValue;
    [Test]
    procedure SystemColorsOnlyOnRequest;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Text.Json,
  Lsp.Adapters.ValueSearch;

const
  cBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'const'#10 +
    '  cPanel = $00F0F0F0;'#10 +
    'implementation'#10 +
    'end.';

  cCode =
    'unit Code;'#10 +                     // 0
    'implementation'#10 +                 // 1
    'procedure P;'#10 +                   // 2
    'begin'#10 +                          // 3
    '  C := $F0F0F0;'#10 +                // 4
    '  C := RGB(240, 240, 240);'#10 +     // 5
    '  C := cPanel;'#10 +                 // 6
    '  C := clBtnFace;'#10 +              // 7
    '  // 15790320'#10 +                  // 8
    'end;'#10 +                           // 9
    'end.';

{ TLspValueSearchTests }

procedure TLspValueSearchTests.Setup;
begin
  FReads := 0;
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cBasis, 'C:\P\Basis.pas', nil));
end;

procedure TLspValueSearchTests.TearDown;
begin
  FIndex := nil;
end;

function TLspValueSearchTests.ReadFile(const AFileName: string; out AText: string): Boolean;
begin
  Inc(FReads);
  AText := cCode;
  Result := True;
end;

function TLspValueSearchTests.Run(const AArgument: string): string;
var
  mSearch: TLspValueSearch;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  mSearch := TLspValueSearch.Create(FIndex, ReadFile);
  mArguments := TJSONArray.Create;
  try
    mArguments.AddElement(TJSONObject.ParseJSONValue(AArgument));
    mAnswer := mSearch.Execute(mArguments);
    try
      Result := mAnswer.ToJSON([]);
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mSearch.Free;
  end;
end;

procedure TLspValueSearchTests.FindsAllNotationsInText;
var
  mAnswer: string;
begin
  mAnswer := Run('{"value": "15790320", "text": ' + TJsonText.Quote(cCode) + '}');
  Assert.IsTrue(mAnswer.Contains('"value":15790320'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"display":"15790320 ($F0F0F0)"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('{"line":4,"character":7,"endLine":4,"endCharacter":14,"form":"hex"'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"line":5,"character":7'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"form":"rgb"'), mAnswer);
  // Kommentare zählen nicht.
  Assert.IsFalse(mAnswer.Contains('"line":8'), mAnswer);
  Assert.AreEqual(0, FReads);
end;

procedure TLspValueSearchTests.ConstantComesFromIndex;
var
  mAnswer: string;
begin
  mAnswer := Run('{"value": "cPanel", "text": ' + TJsonText.Quote(cCode) + '}');
  Assert.IsTrue(mAnswer.Contains('"value":15790320'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"line":6,"character":7'), mAnswer);
  Assert.IsTrue(mAnswer.Contains('"form":"constant cPanel"'), mAnswer);
end;

procedure TLspValueSearchTests.ReadsFileForUri;
var
  mAnswer: string;
begin
  mAnswer := Run('{"value": "$F0F0F0", "uri": "file:///C:/P/Code.pas"}');
  Assert.AreEqual(1, FReads);
  Assert.IsTrue(mAnswer.Contains('"line":4,"character":7'), mAnswer);
end;

procedure TLspValueSearchTests.ChecksValueWithoutText;
var
  mAnswer: string;
begin
  mAnswer := Run('{"value": "10 * 60 * 1000"}');
  Assert.AreEqual('{"value":600000,"display":"600000 ($927C0)","hits":[]}', mAnswer);
  Assert.AreEqual(0, FReads);
end;

procedure TLspValueSearchTests.RejectsTextWithoutValue;
var
  mAnswer: string;
begin
  mAnswer := Run('{"value": "Hallo Welt", "text": "x"}');
  Assert.IsTrue(mAnswer.StartsWith('{"error":'), mAnswer);
  Assert.IsFalse(mAnswer.Contains('"hits"'), mAnswer);
end;

procedure TLspValueSearchTests.SystemColorsOnlyOnRequest;
var
  mWithout, mWith: string;
begin
  mWithout := Run('{"value": "$F0F0F0", "text": ' + TJsonText.Quote(cCode) + '}');
  mWith := Run('{"value": "$F0F0F0", "systemColors": true, "text": ' + TJsonText.Quote(cCode) + '}');
  Assert.IsFalse(mWithout.Contains('"line":7'), mWithout);
  Assert.IsTrue(mWith.Contains('"line":7'), mWith);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspValueSearchTests);

end.
