unit Rules.Internals.Builtin.Ownership.StreamWrappers.Tests;

// Tests der Regel stream-wrapper-owns-nothing (#3836): Beispiel aus dem Issue mit Meldung und sicherer Korrektur,
// die vier Klassen, Strom in einer Variablen, die Gegenbeispiele (Besitz gesetzt, Variable mit try/finally,
// Dateiname statt Strom), die Option wrapperClasses und die Anmeldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStreamWrapperOwnsNothingTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    [Test]
    procedure OwnStreamAfterCreateIsSilent;
    [Test]
    procedure WriterWithFix;
    [Test]
    procedure BinaryReaderOwnership;
    [Test]
    procedure BinaryWriterWithFix;
    [Test]
    procedure InlineVariable;
    [Test]
    procedure StreamInVariable;
    [Test]
    procedure StreamInVariableReleased;
    [Test]
    procedure StreamInVariableTakenElsewhere;
    /// <summary>#4588: Die Variable bekommt einen vorhandenen Strom, der dem Aufrufer gehört.</summary>
    [Test]
    procedure ExistingStreamInVariableIsSilent;
    /// <summary>nil vor der Erzeugung ändert nichts am verlorenen Strom.</summary>
    [Test]
    procedure NilBeforeCreateIsReported;
    [Test]
    procedure SilentCases;
    [Test]
    procedure ResultOfFunction;
    [Test]
    procedure WrapperClassesOption;
    [Test]
    procedure OwnStreamOnOtherVariableDoesNotCount;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.Ownership.StreamWrappers,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

/// <summary>Unit mit der Routine Probe, den Variablen AVars und den Anweisungen AStatements.</summary>
function Fall(const AVars, AStatements: string): string;
begin
  Result := 'unit Fall;'#10'interface'#10'implementation'#10 +
    'procedure Probe(const AName: string; AStream: TStream);'#10 + AVars + 'begin'#10 + AStatements + 'end;'#10'end.';
end;

function Findings(const ASource: string; const AOptions: string = ''): TArray<TRuleFinding>;
begin
  Result := TRuleAssert.Findings(TStreamWrapperOwnsNothingRule.Create, ASource, AOptions, 'Fall.pas');
end;

function Count(const ASource: string): Integer;
begin
  Result := Length(Findings(ASource));
end;

/// <summary>Wendet die erste Korrektur des ersten Befunds an.</summary>
function Fixed(const ASource: string): string;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := Findings(ASource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  Result := TTextChanges.Apply(ASource, mFound[0].Fixes[0].Edits);
  mFound := nil;
end;

const
  cReader = 'var'#10'  mReader: TStreamReader;'#10;
  cWriter = 'var'#10'  mWriter: TStreamWriter;'#10;
  cBinReader = 'var'#10'  mReader: TBinaryReader;'#10;
  cBinWriter = 'var'#10'  mWriter: TBinaryWriter;'#10;

{ TStreamWrapperOwnsNothingTests }

procedure TStreamWrapperOwnsNothingTests.IssueExampleWithFix;
var
  mSource, mFound: string;
  mItems: TArray<TRuleFinding>;
begin
  mSource := Fall(cReader, '  mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10);
  mItems := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mItems)));
  mFound := TRuleAssert.NumberedMessages(mItems, ' | ', 0);
  Assert.IsTrue(Pos('TFileStream.Create(AName, fmOpenRead) geht an TStreamReader, der den Strom nicht freigibt', mFound) > 0,
    mFound);
  Assert.AreEqual(Fall(cReader, '  mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10 +
    '  mReader.OwnStream;'#10), Fixed(mSource));
  Assert.AreEqual(0, Count(Fixed(mSource)));
  mItems := nil;
end;

procedure TStreamWrapperOwnsNothingTests.OwnStreamAfterCreateIsSilent;
begin
  Assert.AreEqual(0, Count(Fall(cReader, '  mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10 +
    '  mReader.OwnStream;'#10)));
  Assert.AreEqual(0, Count(Fall(cReader, '  mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10 +
    '  try'#10'    mReader.OwnStream;'#10'  finally'#10'    mReader.Free;'#10'  end;'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.WriterWithFix;
begin
  Assert.AreEqual(Fall(cWriter, '  mWriter := TStreamWriter.Create(TFileStream.Create(AName, fmCreate), TEncoding.UTF8);'#10 +
    '  mWriter.OwnStream;'#10),
    Fixed(Fall(cWriter, '  mWriter := TStreamWriter.Create(TFileStream.Create(AName, fmCreate), TEncoding.UTF8);'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.BinaryReaderOwnership;
begin
  Assert.AreEqual(Fall(cBinReader, '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead), nil, True);'#10),
    Fixed(Fall(cBinReader, '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead));'#10)));
  Assert.AreEqual(Fall(cBinReader, '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead), TEncoding.UTF8, True);'#10),
    Fixed(Fall(cBinReader, '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead), TEncoding.UTF8);'#10)));
  Assert.AreEqual(0, Count(Fall(cBinReader, '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead), nil, True);'#10)));
  // Besitz aus einer Variablen: nicht zu entscheiden.
  Assert.AreEqual(0, Count(Fall(cBinReader + '  mOwns: Boolean;'#10,
    '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead), nil, mOwns);'#10)));
  // Ausdrücklich False: gemeldet, die Korrektur setzt True.
  Assert.AreEqual(1, Count(Fall(cBinReader, '  mReader := TBinaryReader.Create(TFileStream.Create(AName, fmOpenRead), nil, False);'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.BinaryWriterWithFix;
begin
  Assert.AreEqual(Fall(cBinWriter, '  mWriter := TBinaryWriter.Create(TFileStream.Create(AName, fmCreate), nil, True);'#10),
    Fixed(Fall(cBinWriter, '  mWriter := TBinaryWriter.Create(TFileStream.Create(AName, fmCreate));'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.InlineVariable;
begin
  Assert.AreEqual(Fall('', '  var mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10 +
    '  mReader.OwnStream;'#10),
    Fixed(Fall('', '  var mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10)));
  Assert.AreEqual(0, Count(Fall('', '  var mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10 +
    '  mReader.OwnStream;'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.StreamInVariable;
var
  mSource: string;
  mItems: TArray<TRuleFinding>;
begin
  mSource := Fall(cReader + '  mStream: TFileStream;'#10,
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10);
  mItems := Findings(mSource);
  Assert.AreEqual(1, Integer(Length(mItems)));
  Assert.AreEqual(Fall(cReader + '  mStream: TFileStream;'#10,
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10 +
    '  mReader.OwnStream;'#10), Fixed(mSource));
  mItems := nil;
end;

procedure TStreamWrapperOwnsNothingTests.StreamInVariableReleased;
begin
  Assert.AreEqual(0, Count(Fall(cReader + '  mStream: TFileStream;'#10,
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  try'#10'    mReader := TStreamReader.Create(mStream);'#10 +
    '    mReader.Free;'#10'  finally'#10'    mStream.Free;'#10'  end;'#10)));
  Assert.AreEqual(0, Count(Fall(cReader + '  mStream: TFileStream;'#10,
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10 +
    '  FreeAndNil(mStream);'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.StreamInVariableTakenElsewhere;
begin
  // Der Strom wird auch anderswo gebraucht oder weitergegeben: Wer ihn frei gibt, ist nicht zu sehen.
  Assert.AreEqual(0, Count(Fall(cReader + '  mStream: TFileStream;'#10,
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10 +
    '  Keep(mStream);'#10)));
  Assert.AreEqual(0, Count(Fall(cReader + '  mStream: TFileStream;'#10,
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10 +
    '  FStream := mStream;'#10)));
  // Ein Strom, der als Parameter kommt, gehört dem Aufrufer.
  Assert.AreEqual(0, Count(Fall(cReader, '  mReader := TStreamReader.Create(AStream);'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.ExistingStreamInVariableIsSilent;
const
  cVars = cReader + '  mStream: TStream;'#10;
begin
  Assert.AreEqual(0, Count(Fall(cVars, '  mStream := AStream;'#10'  mReader := TStreamReader.Create(mStream);'#10)));
  Assert.AreEqual(0, Count(Fall(cVars, '  if AName = '''' then'#10'    mStream := AStream'#10'  else'#10 +
    '    mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10)));
  Assert.AreEqual(0, Count(Fall(cReader, '  var mStream := AStream;'#10 +
    '  mReader := TStreamReader.Create(mStream);'#10)));
  Assert.AreEqual(0, Count(Fall(cReader, '  var mStream: TStream := AStream;'#10 +
    '  if AName <> '''' then'#10'    mStream := TFileStream.Create(AName, fmOpenRead);'#10 +
    '  mReader := TStreamReader.Create(mStream);'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.NilBeforeCreateIsReported;
begin
  Assert.AreEqual(1, Count(Fall(cReader + '  mStream: TStream;'#10, '  mStream := nil;'#10 +
    '  if AName <> '''' then'#10'    mStream := TFileStream.Create(AName, fmOpenRead);'#10 +
    '  mReader := TStreamReader.Create(mStream);'#10)));
  Assert.AreEqual(1, Count(Fall(cReader, '  var mStream: TStream;'#10 +
    '  mStream := TFileStream.Create(AName, fmOpenRead);'#10'  mReader := TStreamReader.Create(mStream);'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.SilentCases;
begin
  // Dateiname statt Strom: Der Leser legt den Strom selbst an und gibt ihn frei.
  Assert.AreEqual(0, Count(Fall(cReader, '  mReader := TStreamReader.Create(AName, TEncoding.UTF8);'#10)));
  // Ein Strom, der nur über as oder als Parameter kommt, und Klassen, die keine Wrapper sind.
  Assert.AreEqual(0, Count(Fall(cReader, '  mReader := TOtherReader.Create(TFileStream.Create(AName, fmOpenRead));'#10)));
  // Kein Strom als Argument (TStringList ist kein Strom).
  Assert.AreEqual(0, Count(Fall(cReader, '  mReader := TStreamReader.Create(TStringList.Create);'#10)));
  // Ergebnis geht weiter (Argument eines Aufrufs): nicht zu sehen, wer den Besitz setzt.
  Assert.AreEqual(0, Count(Fall('', '  Use(TStreamReader.Create(TFileStream.Create(AName, fmOpenRead)));'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.ResultOfFunction;
const
  cOpen = 'function Open(const AName: string): TStreamReader;'#10'begin'#10;
begin
  Assert.AreEqual(1, Count('unit Fall;'#10'interface'#10'implementation'#10 + cOpen +
    '  Result := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10'end;'#10'end.'));
  Assert.AreEqual(0, Count('unit Fall;'#10'interface'#10'implementation'#10 + cOpen +
    '  Result := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10'  Result.OwnStream;'#10'end;'#10'end.'));
end;

procedure TStreamWrapperOwnsNothingTests.WrapperClassesOption;
const
  cStatement = '  mReader := TLineReader.Create(TFileStream.Create(AName, fmOpenRead));'#10;
var
  mSource: string;
  mItems: TArray<TRuleFinding>;
begin
  mSource := Fall('var'#10'  mReader: TLineReader;'#10, cStatement);
  Assert.AreEqual(0, Count(mSource));
  mItems := Findings(mSource, '{"rules": {"stream-wrapper-owns-nothing": {"wrapperClasses": ["TLineReader"]}}}');
  Assert.AreEqual(1, Integer(Length(mItems)));
  // Ohne bekannte Besitz-Methode keine Korrektur.
  Assert.AreEqual(0, Integer(Length(mItems[0].Fixes)));
  mItems := nil;
end;

procedure TStreamWrapperOwnsNothingTests.OwnStreamOnOtherVariableDoesNotCount;
begin
  Assert.AreEqual(1, Count(Fall(cReader + '  mOther: TStreamReader;'#10,
    '  mReader := TStreamReader.Create(TFileStream.Create(AName, fmOpenRead));'#10'  mOther.OwnStream;'#10)));
end;

procedure TStreamWrapperOwnsNothingTests.RuleIsRegistered;
var
  mRule: IRule;
  mFound: Boolean;
begin
  mFound := False;
  for mRule in BuiltinRules do
  begin
    mFound := mFound or (mRule.Descriptor.Id = cStreamWrapperOwnsNothingRuleId);
  end;
  Assert.IsTrue(mFound);
end;

initialization
  TDUnitX.RegisterTestFixture(TStreamWrapperOwnsNothingTests);

end.
