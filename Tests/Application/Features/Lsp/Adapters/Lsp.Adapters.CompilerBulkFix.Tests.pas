unit Lsp.Adapters.CompilerBulkFix.Tests;

// Tests für den Befehl atlas.server.fixCompilerMessages (#2631): Antwort im Format der Sammelkorrektur (Dateien mit
// Diff und WorkspaceEdit), Liste der Meldungen mit sicherer Korrektur, Übersprungenes mit Grund, nur Suche mit
// "scan" und der Fehler ohne Meldung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspCompilerBulkFixTests = class
  public
    [Test]
    procedure AnswerHasTheShapeOfTheBulkFix;
    [Test]
    procedure SafeAndSkippedAreListedWithPlaceAndReason;
    [Test]
    procedure ScanOnlyGivesTheSafeListWithoutFiles;
    [Test]
    procedure WithoutMessageTheCommandFails;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443).
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Compiler.Explain,
  Lsp.Adapters.CompilerExplain,
  Lsp.Adapters.CompilerBulkFix;

const
  cFile = 'Source/Eins.pas';
  cUnit = 'unit A;'#10'interface'#10'uses'#10'  System.SysUtils;'#10'implementation'#10'end.'#10;
  cArguments =
    '{"messages": [{"code": "H2443", "message": "Inline function ''TCollection.Count'' not expanded, unit ' +
    '''System.Classes'' missing", "file": "Source/Eins.pas", "line": 4}, {"code": "E2003", "message": ' +
    '"Undeclared identifier: ''Multi''", "file": "Source/Eins.pas", "line": 4}], "language": "en"';

function Services: TLspCompilerExplainServices;
begin
  Result := Default(TLspCompilerExplainServices);
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := AFileName = cFile;
    end;
  Result.Fixes :=
    function(const AText: string; const AQuery: TCompilerFixQuery): TArray<TCompilerSafeFix>
    var
      mFix: TCompilerSafeFix;
    begin
      Result := nil;
      mFix := Default(TCompilerSafeFix);
      mFix.Preferred := True;
      mFix.Title := 'uses';
      if AQuery.Code = 'H2443' then
      begin
        mFix.Edits := [TTextEdit.Create(TTextRange.Create(3, 17, 3, 17), ', System.Classes')];
        Result := [mFix];
      end
      else if AQuery.Code = 'E2003' then
      begin
        mFix.Edits := [TTextEdit.Create(TTextRange.Create(3, 17, 3, 17), ', A')];
        Result := [mFix, mFix];
      end;
    end;
end;

function Run(const AJson: string): TJSONObject;
var
  mCommand: TLspCompilerBulkFix;
  mArguments: TJSONArray;
begin
  mCommand := TLspCompilerBulkFix.Create(Services);
  mArguments := TJSONObject.ParseJSONValue('[' + AJson + ']') as TJSONArray;
  try
    Result := mCommand.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

procedure TLspCompilerBulkFixTests.AnswerHasTheShapeOfTheBulkFix;
var
  mAnswer, mFile: TJSONObject;
begin
  mAnswer := Run(cArguments + '}');
  try
    mFile := (mAnswer.GetValue('files') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual(cFile, mFile.GetValue<string>('file'));
    Assert.AreEqual(1, mFile.GetValue<Integer>('fixes'));
    Assert.IsFalse(mFile.GetValue<Boolean>('rejected'));
    Assert.AreEqual('H2443', ((mFile.GetValue('rules') as TJSONArray).Items[0] as TJSONObject).GetValue<string>('rule'));
    Assert.IsTrue(mFile.GetValue<string>('diff').Contains('+  System.SysUtils, System.Classes;'),
      mFile.GetValue<string>('diff'));
    Assert.IsNotNull(mFile.GetValue('edit'));
    Assert.IsTrue(mAnswer.GetValue<string>('summary').StartsWith('1 fixes in 1 files'), mAnswer.GetValue<string>('summary'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerBulkFixTests.SafeAndSkippedAreListedWithPlaceAndReason;
var
  mAnswer, mSafe, mSkipped: TJSONObject;
begin
  mAnswer := Run(cArguments + '}');
  try
    mSafe := (mAnswer.GetValue('safe') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('H2443', mSafe.GetValue<string>('code'));
    Assert.AreEqual(4, mSafe.GetValue<Integer>('line'));
    mSkipped := (mAnswer.GetValue('skipped') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('E2003', mSkipped.GetValue<string>('code'));
    Assert.AreEqual('choice', mSkipped.GetValue<string>('reason'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerBulkFixTests.ScanOnlyGivesTheSafeListWithoutFiles;
var
  mAnswer: TJSONObject;
begin
  mAnswer := Run(cArguments + ', "scan": true}');
  try
    Assert.IsNull(mAnswer.GetValue('files'));
    Assert.AreEqual(1, (mAnswer.GetValue('safe') as TJSONArray).Count);
    // #4601: Die Zusammenfassung zählt auch ohne Änderungen die betroffenen Dateien.
    Assert.IsTrue(mAnswer.GetValue<string>('summary').StartsWith('1 fixes in 1 files'),
      mAnswer.GetValue<string>('summary'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspCompilerBulkFixTests.WithoutMessageTheCommandFails;
var
  mCommand: TLspCompilerBulkFix;
  mArguments: TJSONArray;
begin
  mCommand := TLspCompilerBulkFix.Create(Services);
  mArguments := TJSONObject.ParseJSONValue('[{"file": "x.pas"}]') as TJSONArray;
  try
    Assert.WillRaise(
      procedure
      begin
        mCommand.Execute(nil).Free;
      end, EJsonRpcError);
    Assert.WillRaise(
      procedure
      begin
        mCommand.Execute(mArguments).Free;
      end, EJsonRpcError);
  finally
    mArguments.Free;
    mCommand.Free;
  end;
end;

end.
