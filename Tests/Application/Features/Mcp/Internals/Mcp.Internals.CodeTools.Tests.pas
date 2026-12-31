unit Mcp.Internals.CodeTools.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpCodeToolsTests = class
  public
    [Test]
    procedure FindsReferencesAcrossFiles;
    /// <summary>find_references gruppiert nach Art (#2994); mit access nur die gewählte.</summary>
    [Test]
    procedure GroupsReferencesByAccess;
    [Test]
    procedure ShowsIncomingAndOutgoingCalls;
    [Test]
    procedure GivesQualifiedName;
    [Test]
    procedure ReportsUnknownSymbol;
    [Test]
    procedure ParsesDirection;
    [Test]
    procedure ReplacesLineRange;
    [Test]
    procedure CheckCodeReportsWithoutWriting;
    /// <summary>check_code und get_diagnostics prüfen mit den Symbolen des Projekts (#860): Für Win64 ist der
    /// {$ELSE}-Zweig für Win32 inaktiv und meldet nichts.</summary>
    [Test]
    procedure CheckCodeUsesProjectDefines;
    /// <summary>Einen Namen, den die Regel unresolved-identifier schon meldet, hängt die Namensprüfung nicht noch
    /// einmal an.</summary>
    [Test]
    procedure CheckCodeReportsUnresolvedNameOnce;
    /// <summary>Overlay ersetzt die Unit derselben Datei und, wenn die Datei neu ist, die gleichen Namens; eine
    /// gleichnamige Unit in einer anderen Datei bleibt, solange die geplante Datei schon im Index steht.</summary>
    [Test]
    procedure OverlayReplacesSavedUnits;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Mcp.Contract.Errors,
  Mcp.Internals.RuleScope,
  Shell.Composition.Mcp,
  Mcp.Internals.CodeTools,
  Mcp.Internals.ReferenceReport,
  Mcp.Internals.CheckTools,
  Atlas.Common.Semantics.References;

const
  cWorkerFile = 'C:\P\Worker.pas';
  cMainFile = 'C:\P\Main.pas';
  cWorkerUnit =
    'unit Worker;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TWorker = class'#10 +
    '    procedure Step;'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TWorker.Step;'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure TWorker.Run;'#10 +
    'begin'#10 +
    '  Step;'#10 +
    'end;'#10 +
    'end.';
  cMainUnit =
    'unit Main;'#10 +
    'interface'#10 +
    'implementation'#10 +
    'uses Worker;'#10 +
    'procedure Start;'#10 +
    'var'#10 +
    '  W: TWorker;'#10 +
    'begin'#10 +
    '  W := TWorker.Create;'#10 +
    '  W.Run;'#10 +
    'end;'#10 +
    // Start wird verwendet, sonst meldet unused-declaration (#64) es bei check_code.
    'initialization'#10 +
    '  Start;'#10 +
    'end.';

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := True;
  if SameText(AFileName, cWorkerFile) then
  begin
    AText := cWorkerUnit;
  end
  else if SameText(AFileName, cMainFile) then
  begin
    AText := cMainUnit;
  end
  else
  begin
    Result := False;
  end;
end;

function NewTools: TMcpCodeTools;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWorkerUnit, cWorkerFile, nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cMainUnit, cMainFile, nil));
  Result := TMcpCodeTools.Create(mIndex, ReadText,
    function: TArray<string>
    begin
      Result := [cWorkerFile, cMainFile];
    end);
end;

{ TMcpCodeToolsTests }

procedure TMcpCodeToolsTests.FindsReferencesAcrossFiles;
var
  mTools: TMcpCodeTools;
  mText: string;
begin
  mTools := NewTools;
  try
    mText := mTools.References('TWorker.Run');
    Assert.Contains(mText, 'Verwendungen von TWorker.Run');
    Assert.Contains(mText, cMainFile + ':10: W.Run;');
  finally
    mTools.Free;
  end;
end;

procedure TMcpCodeToolsTests.GroupsReferencesByAccess;
var
  mTools: TMcpCodeTools;
  mRequest: TMcpReferenceRequest;
  mText: string;
begin
  mTools := NewTools;
  try
    // TWorker: Typangabe der Variablen und TWorker.Create, beides Typverweise.
    mText := mTools.References('TWorker');
    Assert.Contains(mText, 'Typverweise (2):');
    Assert.Contains(mText, cMainFile + ':9: W := TWorker.Create;');
    mRequest := TMcpReferenceRequest.Named('TWorker.Run');
    mRequest.Accesses := [TIndexAccess.Read];
    mText := mTools.References(mRequest);
    Assert.DoesNotContain(mText, 'W.Run;');
    Assert.Contains(mText, 'Weitere: 1 mit access "call"');
  finally
    mTools.Free;
  end;
end;

procedure TMcpCodeToolsTests.ShowsIncomingAndOutgoingCalls;
var
  mTools: TMcpCodeTools;
  mText: string;
begin
  mTools := NewTools;
  try
    mText := mTools.CallHierarchy('TWorker.Run', TMcpCallDirection.Both);
    Assert.Contains(mText, 'Aufgerufen von:');
    Assert.Contains(mText, '← Start');
    Assert.Contains(mText, '→ TWorker.Step');
    mText := mTools.CallHierarchy('TWorker.Step', TMcpCallDirection.Incoming);
    Assert.Contains(mText, '← TWorker.Run');
    Assert.DoesNotContain(mText, 'Ruft auf:');
  finally
    mTools.Free;
  end;
end;

procedure TMcpCodeToolsTests.GivesQualifiedName;
var
  mTools: TMcpCodeTools;
begin
  mTools := NewTools;
  try
    // Zeile 10, Spalte 5: "Run" in "W.Run;".
    Assert.AreEqual('Worker.TWorker.Run', mTools.QualifiedName(cMainFile, 10, 5, False));
    Assert.AreEqual('Worker.TWorker.Run()', mTools.QualifiedName(cMainFile, 10, 5, True));
    Assert.AreEqual('Main.Start.W', mTools.QualifiedName(cMainFile, 7, 3, False));
    Assert.WillRaise(
      procedure
      begin
        mTools.QualifiedName(cMainFile, 2, 1, False);
      end, EMcpToolError);
  finally
    mTools.Free;
  end;
end;

procedure TMcpCodeToolsTests.ReportsUnknownSymbol;
var
  mTools: TMcpCodeTools;
begin
  mTools := NewTools;
  try
    Assert.Contains(mTools.References('TNichts'), 'Kein Symbol');
    Assert.Contains(mTools.CallHierarchy('TNichts', TMcpCallDirection.Both), 'Kein Symbol');
  finally
    mTools.Free;
  end;
end;

procedure TMcpCodeToolsTests.ParsesDirection;
begin
  Assert.AreEqual(Ord(TMcpCallDirection.Incoming), Ord(TMcpCodeTools.ParseDirection('Incoming')));
  Assert.AreEqual(Ord(TMcpCallDirection.Outgoing), Ord(TMcpCodeTools.ParseDirection('outgoing')));
  Assert.AreEqual(Ord(TMcpCallDirection.Both), Ord(TMcpCodeTools.ParseDirection('')));
end;

procedure TMcpCodeToolsTests.ReplacesLineRange;
begin
  Assert.AreEqual('a'#13#10'X'#13#10'c', TMcpCodeTools.ReplaceLines('a'#13#10'b'#13#10'c', 'X', 2, 2));
  // Einfügen vor Zeile 2 (endLine = startLine - 1).
  Assert.AreEqual('a'#10'X'#10'b', TMcpCodeTools.ReplaceLines('a'#10'b', 'X', 2, 1));
  Assert.AreEqual('a'#10'b'#10'X', TMcpCodeTools.ReplaceLines('a'#10'b'#10, 'X', 3, 2));
  Assert.WillRaise(
    procedure
    begin
      TMcpCodeTools.ReplaceLines('a', 'X', 3, 3);
    end, EMcpToolError);
end;

procedure TMcpCodeToolsTests.CheckCodeReportsWithoutWriting;
var
  mTools: TMcpCodeTools;
  mText: string;
begin
  mTools := NewTools;
  try
    // Zeile 9 ("begin") bleibt, Zeile 10 "W.Run;" wird durch fehlerhaften Code ersetzt.
    mText := mTools.CheckCode(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, 'C:\P'),
      cMainFile, '  if then', 10, 10);
    Assert.Contains(mText, '10:');
    Assert.Contains(mText, '[syntax]');
    // Ohne System im Index werden Bezeichner nicht geprüft, und das steht dabei.
    Assert.Contains(mText, 'Unit System ist nicht im Index');
    mText := mTools.CheckCode(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, 'C:\P'),
      cMainFile, cMainUnit, 0, 0);
    Assert.Contains(mText, 'Keine Befunde');
  finally
    mTools.Free;
  end;
end;

procedure TMcpCodeToolsTests.CheckCodeUsesProjectDefines;
const
  // Der WIN64-Zweig ist sonst sauber: Datei und Unit heißen gleich, X ruft sich nicht selbst auf und wird im
  // initialization-Teil verwendet (unused-declaration, #64).
  cZielFile = 'C:\P\Ziel.pas';
  cWin64Unit =
    'unit Ziel;'#10'interface'#10'implementation'#10'procedure X;'#10'begin'#10 +
    '{$IFDEF WIN64}'#10'  Exit;'#10'{$ELSE}'#10'  if then'#10'{$ENDIF}'#10'end;'#10 +
    'initialization'#10'  X;'#10'end.';
var
  mTools: TMcpCodeTools;
  mWin64: TPascalSourceFunc;
  mReadWin64: TReferenceReadText;
  mAnswer: string;
begin
  mWin64 :=
    function(const AFileName: string): TPascalSource
    begin
      Result := TPascalSource.Create(AFileName, TPascalPreprocessor.PredefinedSymbols('Win64', 37), nil);
    end;
  mReadWin64 :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cWin64Unit;
      Result := True;
    end;
  mTools := NewTools;
  try
    // Ohne Projekt gelten Win32 und Delphi 13: Der {$ELSE}-Zweig ist aktiv und kaputt.
    Assert.Contains(mTools.CheckCode(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, 'C:\P'),
      cZielFile, cWin64Unit, 0, 0),
      '[syntax]');
    mTools.CheckSource := mWin64;
    // Mit Win64 ist der {$ELSE}-Zweig inaktiv: kein Syntaxfehler, nur der Hinweis der Regel inactive-branch-syntax.
    mAnswer := mTools.CheckCode(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, mWin64),
      TServerSettings.Default, 'C:\P'),
      cZielFile, cWin64Unit, 0, 0);
    Assert.DoesNotContain(mAnswer, '[syntax]');
    Assert.Contains(mAnswer, '[inactive-branch-syntax]');
  finally
    mTools.Free;
  end;
  Assert.Contains(TMcpCheckTools.Diagnostics(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
    TServerSettings.Default, 'C:\P'),
    [cZielFile],
    mReadWin64, nil), '[syntax]');
  mAnswer := TMcpCheckTools.Diagnostics(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, mWin64),
    TServerSettings.Default, 'C:\P'), [cZielFile], mReadWin64, nil);
  Assert.DoesNotContain(mAnswer, '[syntax]');
  Assert.Contains(mAnswer, '[inactive-branch-syntax]');
end;

/// <summary>Projekt der Regeln mit dem Index AIndex, wie im MCP-Server.</summary>
function ProjectOver(const AIndex: ISymbolIndex): TCheckProjectFunc;
begin
  Result :=
    function(const AFileName: string): TCheckProject
    begin
      Result := Default(TCheckProject);
      Result.FileName := AFileName;
      Result.Services.Index := AIndex;
    end;
end;

procedure TMcpCodeToolsTests.CheckCodeReportsUnresolvedNameOnce;
const
  cSystem = 'unit System;'#10'interface'#10'type'#10'  TObject = class'#10'    constructor Create;'#10'  end;'#10 +
    'implementation'#10'constructor TObject.Create;'#10'begin'#10'end;'#10'end.';
var
  mIndex: ISymbolIndex;
  mTools: TMcpCodeTools;
  mText: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cSystem, 'C:\Lib\System.pas', nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWorkerUnit, cWorkerFile, nil));
  mTools := TMcpCodeTools.Create(mIndex, ReadText, nil);
  try
    mText := mTools.CheckCode(TMcpRuleScope.Checking(TMcpComposition.TextChecks(ProjectOver(mIndex), nil),
      TServerSettings.Default, 'C:\P'), cMainFile, cMainUnit.Replace('  W.Run;', '  W.Run;'#10'  Fehlt(1);'), 0, 0);
  finally
    mTools.Free;
  end;
  Assert.Contains(mText, '11:3: warning [unresolved-identifier]');
  Assert.AreEqual(mText.IndexOf('"Fehlt"'), mText.LastIndexOf('"Fehlt"'), mText);
  Assert.Contains(mText, '1 Befunde in Main.pas');
end;

procedure TMcpCodeToolsTests.OverlayReplacesSavedUnits;
const
  cOther = 'C:\Q\Worker.pas';
  cMoved = 'C:\P\Neu\Main.pas';
var
  mIndex, mOverlay: ISymbolIndex;
  mUnit: TUnitIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWorkerUnit, cOther, nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cWorkerUnit, cWorkerFile, nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cMainUnit, cMainFile, nil));
  mOverlay := TMcpCodeTools.Overlay(mIndex, [TIndexExtractor.ExtractText(cWorkerUnit, cWorkerFile, nil),
    TIndexExtractor.ExtractText(cMainUnit, cMoved, nil)]);
  Assert.AreEqual(3, Integer(Length(mOverlay.Units)));
  Assert.IsTrue(mOverlay.FindFile(cOther, mUnit), 'gleicher Name, andere Datei');
  Assert.IsFalse(mOverlay.FindFile(cMainFile, mUnit), 'alter Ort');
  Assert.IsTrue(mOverlay.FindUnit('Main', mUnit));
  Assert.AreEqual(cMoved, mUnit.FileName);
  Assert.IsTrue(mOverlay.FindUnit('Worker', mUnit));
  Assert.AreEqual(cWorkerFile, mUnit.FileName, 'die geplante geht vor');
  Assert.AreEqual(3, Integer(Length(mIndex.Units)), 'der Index bleibt');
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCodeToolsTests);

end.
