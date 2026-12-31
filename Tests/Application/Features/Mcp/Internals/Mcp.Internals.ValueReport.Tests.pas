unit Mcp.Internals.ValueReport.Tests;

// Tests für find_value (#2607): Fundstellen über alle Projekt-Units, ohne Bibliotheken, Filter unit, Systemfarben,
// Grenze und Argumente.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TMcpValueReportTests = class
  private
    FIndex: ISymbolIndex;
    function Report(const AValue: string; ASystemColors: Boolean = False; const AUnit: string = ''): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsHitsOfProjectUnitsWithLine;
    [Test]
    procedure SkipsLibraryUnits;
    [Test]
    procedure FiltersByUnit;
    [Test]
    procedure SystemColorsOnRequest;
    [Test]
    procedure NoHitsNamesUnitCount;
    [Test]
    procedure InvalidValueRaises;
    [Test]
    procedure LimitsHits;
    [Test]
    procedure ReadsArguments;
    [Test]
    procedure ValueTextShowsHex;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Mcp.Contract.Errors,
  Mcp.Internals.ValueReport;

const
  cFarbenFile = 'C:\P\Farben.pas';
  cZeitFile = 'C:\P\Zeit.pas';
  cRtlFile = 'C:\Rtl\Graphics.pas';
  cVieleFile = 'C:\P\Viele.pas';
  cFarben =
    'unit Farben;'#10 +                      // 1
    'interface'#10 +                         // 2
    'const'#10 +                             // 3
    '  cPanel = $00F0F0F0;'#10 +             // 4
    'implementation'#10 +                    // 5
    'procedure P;'#10 +                      // 6
    'begin'#10 +                             // 7
    '  C := RGB(240, 240, 240);'#10 +        // 8
    '  C := clBtnFace;'#10 +                 // 9
    'end;'#10 +                              // 10
    'end.';
  cZeit =
    'unit Zeit;'#10 +                        // 1
    'interface'#10 +                         // 2
    'implementation'#10 +                    // 3
    'procedure Q;'#10 +                      // 4
    'begin'#10 +                             // 5
    '  T := 15790320;'#10 +                  // 6
    'end;'#10 +                              // 7
    'end.';
  cRtl =
    'unit Graphics;'#10 +
    'interface'#10 +
    'const'#10 +
    '  clGrau = $F0F0F0;'#10 +
    'implementation'#10 +
    'end.';

function VieleText: string;
var
  mIndex: Integer;
begin
  Result := 'unit Viele;'#10'interface'#10'implementation'#10'procedure V;'#10'begin'#10;
  for mIndex := 1 to TMcpValueReport.cMaxHits + 5 do
  begin
    Result := Result + '  X := 77;'#10;
  end;
  Result := Result + 'end;'#10'end.';
end;

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cFarbenFile) then
  begin
    AText := cFarben;
  end
  else if SameText(AFileName, cZeitFile) then
  begin
    AText := cZeit;
  end
  else if SameText(AFileName, cRtlFile) then
  begin
    AText := cRtl;
  end
  else if SameText(AFileName, cVieleFile) then
  begin
    AText := VieleText;
  end
  else
  begin
    Result := False;
  end;
end;

{ TMcpValueReportTests }

procedure TMcpValueReportTests.Setup;
var
  mUnit: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cFarben, cFarbenFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cZeit, cZeitFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(VieleText, cVieleFile, nil));
  mUnit := TIndexExtractor.ExtractText(cRtl, cRtlFile, nil);
  mUnit.Library_ := True;
  FIndex.AddUnit(mUnit);
end;

procedure TMcpValueReportTests.TearDown;
begin
  FIndex := nil;
end;

function TMcpValueReportTests.Report(const AValue: string; ASystemColors: Boolean; const AUnit: string): string;
var
  mRequest: TMcpValueRequest;
begin
  mRequest := Default(TMcpValueRequest);
  mRequest.Value := AValue;
  mRequest.SystemColors := ASystemColors;
  mRequest.UnitFilter := AUnit;
  Result := TMcpValueReport.Report(FIndex, ReadText, mRequest);
end;

procedure TMcpValueReportTests.ListsHitsOfProjectUnitsWithLine;
var
  mText: string;
begin
  mText := Report('RGB(240, 240, 240)');
  Assert.StartsWith('3 Fundstellen für 15790320 ($F0F0F0) in 2 Units:', mText);
  Assert.Contains(mText, cFarbenFile + ':4:12: $00F0F0F0 (hex) | cPanel = $00F0F0F0;');
  Assert.Contains(mText, cFarbenFile + ':8:8: RGB(240, 240, 240) (rgb) | C := RGB(240, 240, 240);');
  Assert.Contains(mText, cZeitFile + ':6:8: 15790320 (decimal) | T := 15790320;');
end;

procedure TMcpValueReportTests.SkipsLibraryUnits;
begin
  Assert.DoesNotContain(Report('$F0F0F0'), cRtlFile);
end;

procedure TMcpValueReportTests.FiltersByUnit;
var
  mText: string;
begin
  mText := Report('15790320', False, 'zeit');
  Assert.StartsWith('1 Fundstellen für 15790320', mText);
  Assert.DoesNotContain(mText, cFarbenFile);
end;

procedure TMcpValueReportTests.SystemColorsOnRequest;
begin
  Assert.Contains(Report('15790320', True), cFarbenFile + ':9:8: clBtnFace (system color)');
  Assert.DoesNotContain(Report('15790320'), 'clBtnFace');
end;

procedure TMcpValueReportTests.NoHitsNamesUnitCount;
begin
  Assert.AreEqual('Keine Fundstellen für 4711 ($1267) in 3 Units des Projekts.', Report('4711'));
end;

procedure TMcpValueReportTests.InvalidValueRaises;
begin
  Assert.WillRaise(
    procedure
    begin
      Report('Kunde');
    end, EMcpToolError);
end;

procedure TMcpValueReportTests.LimitsHits;
var
  mText: string;
  mLines: TArray<string>;
begin
  mText := Report('77');
  mLines := mText.Split([sLineBreak]);
  Assert.AreEqual(TMcpValueReport.cMaxHits + 2, Integer(Length(mLines)));
  Assert.StartsWith(Format('%d Fundstellen', [TMcpValueReport.cMaxHits + 5]), mText);
  Assert.AreEqual('… und 5 weitere; mit unit eingrenzen.', mLines[High(mLines)]);
end;

procedure TMcpValueReportTests.ReadsArguments;
var
  mArguments: TJSONObject;
  mRequest: TMcpValueRequest;
begin
  mArguments := TJSONObject.ParseJSONValue('{"value":"clRed","systemColors":true,"unit":" Farben "}') as TJSONObject;
  try
    mRequest := TMcpValueRequest.FromArguments(mArguments);
    Assert.AreEqual('clRed', mRequest.Value);
    Assert.IsTrue(mRequest.SystemColors);
    Assert.AreEqual('Farben', mRequest.UnitFilter);
  finally
    mArguments.Free;
  end;
  mArguments := TJSONObject.ParseJSONValue('{"unit":"Farben"}') as TJSONObject;
  try
    Assert.WillRaise(
      procedure
      begin
        TMcpValueRequest.FromArguments(mArguments);
      end, EMcpToolError);
  finally
    mArguments.Free;
  end;
end;

procedure TMcpValueReportTests.ValueTextShowsHex;
begin
  Assert.AreEqual('-5 ($FFFFFFFB)', TMcpValueReport.ValueText(-5));
  Assert.AreEqual('255 ($FF)', TMcpValueReport.ValueText(255));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpValueReportTests);

end.
