unit Rules.Builtin.Platform.StreamReadAtEnd.Tests;

// Tests der Regel stream-read-at-end (#3918): Beispiel aus dem Issue mit Meldung und sicherer Korrektur, die
// schreibenden und lesenden Aufrufe, die Gegenbeispiele (Position := 0, Seek, Clear, SetSize(0), Zweige, die
// zurücksetzen, Übergabe an fremden Code, gemerkte Position) und Grenzfälle (Schreiben im anderen Zweig, kein
// Strom).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TStreamReadAtEndTests = class
  public
    [Test]
    procedure IssueExampleWithFix;
    /// <summary>Liest eine Schleife den vorher geschriebenen Strom, steht die Korrektur vor der Schleife: Darin läse
    /// jeder Durchlauf wieder vom Anfang (Endlosschleife bei repeat … until Gelesen = 0).</summary>
    [Test]
    procedure FixGoesBeforeTheReadingLoop;
    /// <summary>Schreibt und liest derselbe Durchlauf, gehört die Korrektur in die Schleife.</summary>
    [Test]
    procedure FixStaysInTheLoopThatWrites;
    /// <summary>Vor einer Schleife direkt hinter then ist kein Platz: Befund ohne Korrektur.</summary>
    [Test]
    procedure NoFixForLoopWithoutBlock;
    [Test]
    procedure WritesFollowedByReads;
    [Test]
    procedure ResetsAreSilent;
    [Test]
    procedure BranchThatResetsIsSilent;
    [Test]
    procedure WriteInOtherBranchIsSilent;
    [Test]
    procedure ReadInSameBranchIsReported;
    [Test]
    procedure ForeignCodeAndRememberedPositionAreSilent;
    [Test]
    procedure CopyFromWithZeroRewinds;
    [Test]
    procedure NonStreamIsSilent;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  Rules.Contract,
  Rules.Builtin,
  Rules.Builtin.Platform.StreamReadAtEnd,
  Atlas.Common.Documents.TextChanges,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract;

const
  cStream = 'var'#10'  mStream: TStringStream;'#10;
  cMemory = 'var'#10'  mStream: TMemoryStream;'#10'  mOther: TMemoryStream;'#10;

/// <summary>Unit mit der Routine Probe(AList, AText, ABuffer) aus den Deklarationen und Anweisungen.</summary>
function Probe(const ADeclarations, AStatements: string): string;
begin
  Result := 'unit Probe;'#10'interface'#10'implementation'#10 +
    'procedure Probe(AList: TStrings; const AText: string; var ABuffer: TBytes);'#10 + ADeclarations + 'begin'#10 +
    AStatements + 'end;'#10'end.';
end;

function Hits(const ADeclarations, AStatements: string): Integer;
begin
  Result := TRuleAssert.FindingCount(TStreamReadAtEndRule.Create, Probe(ADeclarations, AStatements));
end;

/// <summary>Text nach der Korrektur des einzigen Befunds; '' ohne Korrektur.</summary>
function Fixed(const AStatements: string): string;
var
  mFound: TArray<TRuleFinding>;
begin
  mFound := TRuleAssert.Findings(TStreamReadAtEndRule.Create, Probe(cMemory, AStatements));
  Assert.AreEqual(1, Integer(Length(mFound)), AStatements);
  Result := '';
  if mFound[0].Fixes <> nil then
  begin
    Result := TTextChanges.Apply(Probe(cMemory, AStatements), mFound[0].Fixes[0].Edits);
  end;
end;

{ TStreamReadAtEndTests }

procedure TStreamReadAtEndTests.IssueExampleWithFix;
var
  mSource, mFixed: string;
  mFound: TArray<TRuleFinding>;
begin
  mSource := Probe(cStream, '  mStream := TStringStream.Create;'#10'  try'#10'    mStream.WriteString(AText);'#10 +
    '    AList.LoadFromStream(mStream);'#10'  finally'#10'    mStream.Free;'#10'  end;'#10);
  mFound := TRuleAssert.Findings(TStreamReadAtEndRule.Create, mSource);
  Assert.AreEqual(1, Integer(Length(mFound)));
  Assert.AreEqual('mStream wird ab dem Ende gelesen (zuletzt geschrieben in Zeile 10). Vorher mStream.Position := 0 ' +
    'setzen.', mFound[0].Message);
  Assert.AreEqual(10, mFound[0].Range.StartPos.Line);
  Assert.AreEqual(1, Integer(Length(mFound[0].Fixes)));
  Assert.IsTrue(mFound[0].Fixes[0].Safe);
  mFixed := TTextChanges.Apply(mSource, mFound[0].Fixes[0].Edits);
  Assert.AreEqual(Probe(cStream, '  mStream := TStringStream.Create;'#10'  try'#10'    mStream.WriteString(AText);'#10 +
    '    mStream.Position := 0;'#10'    AList.LoadFromStream(mStream);'#10'  finally'#10'    mStream.Free;'#10 +
    '  end;'#10), mFixed);
  TRuleAssert.Silent(TStreamReadAtEndRule.Create, mFixed);
  mFound := nil;
end;

procedure TStreamReadAtEndTests.FixGoesBeforeTheReadingLoop;
const
  cWrite = '  AList.SaveToStream(mStream);'#10;
  cRewind = '  mStream.Position := 0;'#10;
  cLoops: array[0..5] of string = (
    '  repeat'#10'    mCount := mStream.Read(ABuffer[0], 4);'#10'  until mCount = 0;'#10,
    '  while mCount > 0 do'#10'  begin'#10'    mCount := mStream.Read(ABuffer[0], 4);'#10'  end;'#10,
    '  while mStream.Read(ABuffer[0], 4) > 0 do'#10'    AList.Add(AText);'#10,
    '  for mIndex := 0 to 9 do'#10'    mStream.ReadBuffer(ABuffer[mIndex], 1);'#10,
    '  for mText in AList do'#10'  begin'#10'    mStream.ReadBuffer(ABuffer[0], 1);'#10'  end;'#10,
    '  for mIndex := 0 to 9 do'#10'  begin'#10'    AList.Add(AText);'#10'    repeat'#10 +
      '      mCount := mStream.Read(ABuffer[0], 4);'#10'    until mCount = 0;'#10'  end;'#10);
var
  mLoop: string;
begin
  for mLoop in cLoops do
  begin
    Assert.AreEqual(Probe(cMemory, cWrite + cRewind + mLoop), Fixed(cWrite + mLoop));
  end;
end;

procedure TStreamReadAtEndTests.FixStaysInTheLoopThatWrites;
begin
  Assert.AreEqual(Probe(cMemory, '  for mIndex := 0 to 9 do'#10'  begin'#10'    AList.SaveToStream(mStream);'#10 +
    '    mStream.Position := 0;'#10'    AList.LoadFromStream(mStream);'#10'  end;'#10),
    Fixed('  for mIndex := 0 to 9 do'#10'  begin'#10'    AList.SaveToStream(mStream);'#10 +
    '    AList.LoadFromStream(mStream);'#10'  end;'#10));
  Assert.AreEqual(Probe(cMemory, '  for mIndex := 0 to 9 do'#10'  begin'#10'    AList.SaveToStream(mStream);'#10 +
    '    mStream.Position := 0;'#10'    repeat'#10'      mCount := mStream.Read(ABuffer[0], 4);'#10 +
    '    until mCount = 0;'#10'  end;'#10),
    Fixed('  for mIndex := 0 to 9 do'#10'  begin'#10'    AList.SaveToStream(mStream);'#10'    repeat'#10 +
    '      mCount := mStream.Read(ABuffer[0], 4);'#10'    until mCount = 0;'#10'  end;'#10));
end;

procedure TStreamReadAtEndTests.NoFixForLoopWithoutBlock;
begin
  Assert.AreEqual('', Fixed('  AList.SaveToStream(mStream);'#10'  if AText <> '''' then'#10'    repeat'#10 +
    '      mCount := mStream.Read(ABuffer[0], 4);'#10'    until mCount = 0;'#10));
end;

procedure TStreamReadAtEndTests.WritesFollowedByReads;
begin
  Assert.AreEqual(1, Hits(cMemory, '  mStream.Write(ABuffer[0], Length(ABuffer));'#10'  mStream.Read(ABuffer[0], 4);'#10));
  Assert.AreEqual(1, Hits(cMemory, '  mStream.WriteBuffer(ABuffer[0], 4);'#10'  mStream.ReadBuffer(ABuffer[0], 4);'#10));
  Assert.AreEqual(1, Hits(cStream, '  mStream.WriteString(AText);'#10'  AList.Add(mStream.ReadString(4));'#10));
  Assert.AreEqual(1, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  AList.LoadFromStream(mStream);'#10));
  Assert.AreEqual(1, Hits(cMemory, '  mStream.CopyFrom(mOther, 0);'#10'  mOther.CopyFrom(mStream, mStream.Size);'#10));
  Assert.AreEqual(1, Hits(cMemory + '  mReader: TStreamReader;'#10, '  AList.SaveToStream(mStream);'#10 +
    '  mReader := TStreamReader.Create(mStream);'#10));
  // Feld oder unbekannte Variable, die im Rumpf einen neuen Strom erhält.
  Assert.AreEqual(1, Hits('', '  FStream := TMemoryStream.Create;'#10'  AList.SaveToStream(FStream);'#10 +
    '  AList.LoadFromStream(FStream);'#10));
end;

procedure TStreamReadAtEndTests.ResetsAreSilent;
const
  cResets: array[0..6] of string = ('mStream.Position := 0;', 'mStream.Seek(0, soFromBeginning);',
    'mStream.Seek(0, TSeekOrigin.soBeginning);', 'mStream.Clear;', 'mStream.SetSize(0);',
    'mStream := TMemoryStream.Create;', 'mStream.Size := 0;');
var
  mReset: string;
begin
  for mReset in cResets do
  begin
    Assert.AreEqual(0, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  ' + mReset + #10 +
      '  AList.LoadFromStream(mStream);'#10), mReset);
  end;
  // SetSize mit anderer Größe lässt die Position am Ende.
  Assert.AreEqual(1, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  mStream.SetSize(100);'#10 +
    '  AList.LoadFromStream(mStream);'#10));
end;

procedure TStreamReadAtEndTests.BranchThatResetsIsSilent;
begin
  Assert.AreEqual(0, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  if AText <> '''' then'#10 +
    '    mStream.Position := 0;'#10'  AList.LoadFromStream(mStream);'#10));
end;

procedure TStreamReadAtEndTests.WriteInOtherBranchIsSilent;
begin
  Assert.AreEqual(0, Hits(cMemory, '  if AText <> '''' then'#10'    AList.SaveToStream(mStream)'#10'  else'#10 +
    '    AList.LoadFromStream(mStream);'#10));
  // Geschrieben nur vielleicht (Zweig), gelesen danach: nicht sicher.
  Assert.AreEqual(0, Hits(cMemory, '  if AText <> '''' then'#10'    AList.SaveToStream(mStream);'#10 +
    '  AList.LoadFromStream(mStream);'#10));
  Assert.AreEqual(0, Hits(cMemory, '  for AText in AList do'#10'    mStream.WriteString(AText);'#10 +
    '  AList.LoadFromStream(mStream);'#10));
end;

procedure TStreamReadAtEndTests.ReadInSameBranchIsReported;
begin
  Assert.AreEqual(1, Hits(cMemory, '  if AText <> '''' then'#10'  begin'#10'    AList.SaveToStream(mStream);'#10 +
    '    AList.LoadFromStream(mStream);'#10'  end;'#10));
  // Geschrieben vor dem Zweig, gelesen darin.
  Assert.AreEqual(1, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  if AText <> '''' then'#10 +
    '    AList.LoadFromStream(mStream);'#10));
end;

procedure TStreamReadAtEndTests.ForeignCodeAndRememberedPositionAreSilent;
begin
  Assert.AreEqual(0, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  Rewind(mStream);'#10 +
    '  AList.LoadFromStream(mStream);'#10));
  Assert.AreEqual(0, Hits(cMemory + '  mPos: Int64;'#10, '  mPos := mStream.Position;'#10 +
    '  AList.SaveToStream(mStream);'#10'  mStream.Position := mPos;'#10'  AList.LoadFromStream(mStream);'#10));
  Assert.AreEqual(0, Hits(cMemory + '  mPos: Int64;'#10, '  mPos := mStream.Position;'#10 +
    '  AList.SaveToStream(mStream);'#10'  AList.LoadFromStream(mStream);'#10));
end;

procedure TStreamReadAtEndTests.CopyFromWithZeroRewinds;
begin
  // CopyFrom(Quelle, 0) setzt die Quelle selbst auf den Anfang und kopiert alles.
  Assert.AreEqual(0, Hits(cMemory, '  AList.SaveToStream(mStream);'#10'  mOther.CopyFrom(mStream, 0);'#10));
end;

procedure TStreamReadAtEndTests.NonStreamIsSilent;
begin
  Assert.AreEqual(0, Hits('var'#10'  mList: TStringList;'#10, '  AList.SaveToStream(mList);'#10 +
    '  AList.LoadFromStream(mList);'#10));
  Assert.AreEqual(0, Hits(cStream, '  mStream := TStringStream.Create(AText);'#10'  AList.LoadFromStream(mStream);'#10));
end;

procedure TStreamReadAtEndTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cStreamReadAtEndRuleId));
end;

end.
