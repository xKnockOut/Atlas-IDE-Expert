unit Atlas.Plugin.Problems.CompilerFixes.Tests;

// Sichere Korrekturen für Compilermeldungen (#2631): Argumente des Serverbefehls aus den Befunden und die Liste der
// Meldungen mit sicherer Korrektur aus der Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCompilerFixesTests = class
  public
    [Test]
    procedure MessagesKeepOnlyCompilerMessagesWithACode;
    [Test]
    procedure ArgumentsAreOneBasedAndCarryTheScanFlag;
    [Test]
    procedure ArgumentsWithoutLanguageUseTheServerLanguage;
    [Test]
    procedure SafeKeysComeFromTheAnswer;
    [Test]
    procedure UnreadableAnswerHasNoSafeKeys;
    [Test]
    procedure KeyIgnoresCaseAndSeparators;
    [Test]
    procedure SafeCountCountsTheMatchingMessages;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.CompilerFixes;

const
  cSafeAnswer = '{"summary": "2 Korrekturen", "files": [], "safe": [' +
    '{"file": "C:\\Src\\Alt.pas", "line": 12, "column": 5, "code": "H2443"},' +
    '{"file": "c:/src/neu.pas", "line": 7, "column": 1, "code": "W1010"}]}';

function Finding(const ASource, AFile, ACode, AMessage: string; ALine: Integer): TAtlasFinding;
begin
  Result := Default(TAtlasFinding);
  Result.FileName := AFile;
  Result.Problem := Default(TAtlasProblem);
  Result.Problem.Source := ASource;
  Result.Problem.Code := ACode;
  Result.Problem.Message := AMessage;
  Result.Problem.StartLine := ALine;
  Result.Problem.StartCharacter := 4;
end;

function Findings: TArray<TAtlasFinding>;
begin
  Result := TArray<TAtlasFinding>.Create(
    Finding('dcc', 'C:\Src\Alt.pas', 'H2443', 'Inline-Funktion nicht expandiert', 11),
    Finding('dcc', 'C:\Src\Neu.pas', 'W1010', 'Methode verdeckt', 6),
    Finding('dcc', 'C:\Src\Neu.pas', 'E2003', 'Undeklarierter Bezeichner', 20),
    Finding('atlas', 'C:\Src\Neu.pas', 'no-with', 'Kein with', 3));
end;

{ TAtlasCompilerFixesTests }

procedure TAtlasCompilerFixesTests.MessagesKeepOnlyCompilerMessagesWithACode;
var
  mMessages: TArray<TAtlasFinding>;
begin
  mMessages := TAtlasCompilerFixes.Messages(Findings);
  Assert.AreEqual(3, Integer(Length(mMessages)));
  Assert.AreEqual('H2443', mMessages[0].Problem.Code);
  Assert.AreEqual('E2003', mMessages[2].Problem.Code);
end;

procedure TAtlasCompilerFixesTests.ArgumentsAreOneBasedAndCarryTheScanFlag;
var
  mArguments: TJSONValue;
  mOptions: TJSONObject;
  mMessages: TJSONArray;
  mMessage: TJSONObject;
begin
  mArguments := TJSONObject.ParseJSONValue(TAtlasCompilerFixes.ArgumentsJson(Findings, True, 'en'));
  try
    Assert.IsTrue(mArguments is TJSONArray);
    mOptions := TJSONArray(mArguments).Items[0] as TJSONObject;
    Assert.IsTrue((mOptions.GetValue('scan') as TJSONBool).AsBoolean);
    Assert.AreEqual('en', mOptions.GetValue('language').Value);
    mMessages := mOptions.GetValue('messages') as TJSONArray;
    Assert.AreEqual(3, Integer(mMessages.Count));
    mMessage := mMessages.Items[0] as TJSONObject;
    Assert.AreEqual('H2443', mMessage.GetValue('code').Value);
    Assert.AreEqual('C:\Src\Alt.pas', mMessage.GetValue('file').Value);
    Assert.AreEqual('12', mMessage.GetValue('line').Value);
    Assert.AreEqual('5', mMessage.GetValue('column').Value);
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasCompilerFixesTests.ArgumentsWithoutLanguageUseTheServerLanguage;
var
  mArguments: TJSONValue;
begin
  mArguments := TJSONObject.ParseJSONValue(TAtlasCompilerFixes.ArgumentsJson(Findings, False, ''));
  try
    Assert.IsNull(TJSONObject(TJSONArray(mArguments).Items[0]).GetValue('language'));
    Assert.IsFalse((TJSONObject(TJSONArray(mArguments).Items[0]).GetValue('scan') as TJSONBool).AsBoolean);
  finally
    mArguments.Free;
  end;
end;

procedure TAtlasCompilerFixesTests.SafeKeysComeFromTheAnswer;
var
  mKeys: TArray<string>;
begin
  mKeys := TAtlasCompilerFixes.SafeKeys(cSafeAnswer);
  Assert.AreEqual(2, Integer(Length(mKeys)));
  Assert.AreEqual(TAtlasCompilerFixes.KeyOf('C:\Src\Alt.pas', 12, 'H2443'), mKeys[0]);
  Assert.AreEqual(TAtlasCompilerFixes.KeyOf('C:\Src\Neu.pas', 7, 'W1010'), mKeys[1]);
end;

procedure TAtlasCompilerFixesTests.UnreadableAnswerHasNoSafeKeys;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasCompilerFixes.SafeKeys(''))));
  Assert.AreEqual(0, Integer(Length(TAtlasCompilerFixes.SafeKeys('[1, 2]'))));
  Assert.AreEqual(0, Integer(Length(TAtlasCompilerFixes.SafeKeys('{"files": []}'))));
end;

procedure TAtlasCompilerFixesTests.KeyIgnoresCaseAndSeparators;
begin
  Assert.AreEqual(TAtlasCompilerFixes.KeyOf('C:\Src\Alt.pas', 12, 'h2443'),
    TAtlasCompilerFixes.KeyOf('c:/src/alt.pas', 12, 'H2443'));
  Assert.AreNotEqual(TAtlasCompilerFixes.KeyOf('C:\Src\Alt.pas', 12, 'H2443'),
    TAtlasCompilerFixes.KeyOf('C:\Src\Alt.pas', 13, 'H2443'));
end;

procedure TAtlasCompilerFixesTests.SafeCountCountsTheMatchingMessages;
var
  mKeys: TArray<string>;
  mFindings: TArray<TAtlasFinding>;
begin
  mKeys := TAtlasCompilerFixes.SafeKeys(cSafeAnswer);
  mFindings := Findings;
  Assert.AreEqual(2, TAtlasCompilerFixes.SafeCount(mFindings, mKeys));
  Assert.IsTrue(TAtlasCompilerFixes.IsSafe(mFindings[0], mKeys));
  Assert.IsFalse(TAtlasCompilerFixes.IsSafe(mFindings[2], mKeys), 'E2003 hat keine sichere Korrektur');
  Assert.IsFalse(TAtlasCompilerFixes.IsSafe(mFindings[3], mKeys), 'Atlas-Regel ist keine Compilermeldung');
  Assert.AreEqual(0, TAtlasCompilerFixes.SafeCount(mFindings, nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCompilerFixesTests);

end.
