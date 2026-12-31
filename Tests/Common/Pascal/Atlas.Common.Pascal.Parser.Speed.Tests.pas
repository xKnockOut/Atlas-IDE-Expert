unit Atlas.Common.Pascal.Parser.Speed.Tests;

// Leistung des Parsers an einer Unit mit etwa 3000 Zeilen, mit festen Zielwerten: Syntaxfehler, Gliederung und
// Faltbereiche. Die Zielwerte gelten für Delphi; die Robustheit prüft Atlas.Common.Pascal.Parser.Robustness.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPascalParserSpeedTests = class
  public
    [Test]
    [Category('Benchmark')]
    procedure SyntaxDiagnosticsWithin200Ms;
    [Test]
    [Category('Benchmark')]
    procedure OutlineAndFoldingWithin100Ms;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Atlas.Tests.LspRules,
  Lsp.Adapters.DocumentSymbols,
  Lsp.Adapters.FoldingRanges,
  Lsp.Providers.SyntaxDiagnostics;

/// <summary>Unit mit AClasses kleinen Klassen, je etwa 14 Zeilen.</summary>
function GenerateUnit(AClasses: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.AppendLine('unit Big;').AppendLine('interface').AppendLine('type');
    for mIndex := 1 to AClasses do
    begin
      mBuilder.AppendFormat('  TClass%d = class', [mIndex]).AppendLine
        .AppendLine('  private')
        .AppendLine('    FValue: Integer;')
        .AppendLine('  public')
        .AppendLine('    procedure Run(const A: string; B: Integer);')
        .AppendLine('    property Value: Integer read FValue write FValue;')
        .AppendLine('  end;');
    end;
    mBuilder.AppendLine('implementation');
    for mIndex := 1 to AClasses do
    begin
      mBuilder.AppendFormat('procedure TClass%d.Run(const A: string; B: Integer);', [mIndex]).AppendLine
        .AppendLine('var I: Integer;')
        .AppendLine('begin')
        .AppendLine('  for I := 0 to B do')
        .AppendLine('    if A <> '''' then FValue := FValue + Length(A) * I else Exit;')
        .AppendLine('end;');
    end;
    mBuilder.Append('end.');
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

{ TPascalParserSpeedTests }

procedure TPascalParserSpeedTests.SyntaxDiagnosticsWithin200Ms;
var
  mStore: IDocumentStore;
  mDocument: ITextDocument;
  mWatch: TStopwatch;
  mParams: TJSONObject;
begin
  // Etwa 3000 Zeilen; Zielwert der Spezifikation: Syntaxfehler < 200 ms.
  mStore := TDocumentStore.Create;
  mDocument := mStore.Open('file:///big.pas', 'objectpascal', 1, GenerateUnit(200));
  mWatch := TStopwatch.StartNew;
  mParams := TLspSyntaxDiagnostics.BuildParams(mDocument, nil, '', TTestLspRules.PlainDocument);
  mWatch.Stop;
  mParams.Free;
  Assert.IsTrue(mWatch.ElapsedMilliseconds + TLspSyntaxDiagnostics.cDefaultDelayMs < 200,
    Format('Parsen dauert %d ms', [mWatch.ElapsedMilliseconds]));
end;

procedure TPascalParserSpeedTests.OutlineAndFoldingWithin100Ms;
var
  mTree: TSyntaxTree;
  mWatch: TStopwatch;
  mSymbols: TJSONArray;
begin
  mTree := TPascalParser.Parse(GenerateUnit(200));
  try
    mWatch := TStopwatch.StartNew;
    mSymbols := TLspDocumentSymbols.BuildSymbols(mTree);
    mSymbols.Free;
    TLspFoldingRanges.Collect(mTree);
    mWatch.Stop;
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 100,
      Format('Gliederung und Faltbereiche: %d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mTree.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPascalParserSpeedTests);

end.
