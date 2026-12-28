unit Atlas.IDE.Build.DeprecatedUsages.View.Tests;

// Fenster „Veraltete Aufrufe“ (#568), Kern: Antwort des Servers in die Gruppen, Argumente des Befehls (nur
// Meldungen zu veralteten Symbolen) und die Methodenreferenzen für die IDE-Seite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDeprecatedUsagesViewTests = class
  public
    [Test]
    procedure ReadsGroupsWithUsagesAndEdit;
    [Test]
    procedure GroupWithoutEditIsNotReplaceable;
    [Test]
    procedure ReplaceableNeedsTheEdit;
    [Test]
    procedure ReadsBuildSourceAndCounts;
    [Test]
    procedure NullAndBrokenAreNoAnswer;
    [Test]
    procedure ArgumentsCarryFilesAndOnlyDeprecatedMessages;
    [Test]
    procedure RecognizesTheDeprecatedCodes;
    [Test]
    procedure LogicReadsAndBuildsArguments;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Contract,
  Atlas.IDE.Build.DeprecatedUsages.View;

const
  cAnswer =
    '{"summary":"4 Verwendungen","files":2,"skipped":1,"groups":[' +
    '{"symbol":"OldCall","code":"W1000","message":"OldCall ist deprecated: Use NewCall (wie W1000).",' +
    '"replacement":"NewCall","replaceable":true,"count":3,"usages":[' +
    '{"file":"C:\\P\\A.pas","line":3,"column":5,"source":"index"},' +
    '{"file":"C:\\P\\A.pas","line":9,"column":1,"source":"index"},' +
    '{"file":"C:\\P\\B.pas","line":2,"column":7,"source":"index"}],' +
    '"edit":{"changes":{"file:///C:/P/A.pas":[{"range":{"start":{"line":2,"character":4},' +
    '"end":{"line":2,"character":11}},"newText":"NewCall"}]}}},' +
    '{"symbol":"Gone","code":"W1001","message":"Gone ist library","replacement":"","replaceable":false,' +
    '"count":1,"usages":[{"file":"C:\\P\\C.pas","line":4,"column":2,"source":"build"}]}]}';

procedure TAtlasDeprecatedUsagesViewTests.ReadsGroupsWithUsagesAndEdit;
var
  mAnswer: TAtlasDeprecatedAnswer;
begin
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.FromText(cAnswer, mAnswer));
  Assert.AreEqual(2, Integer(Length(mAnswer.Groups)));
  Assert.AreEqual('OldCall', mAnswer.Groups[0].Symbol);
  Assert.AreEqual('NewCall', mAnswer.Groups[0].Replacement);
  Assert.AreEqual('W1000', mAnswer.Groups[0].Code);
  Assert.AreEqual(3, Integer(Length(mAnswer.Groups[0].Usages)));
  Assert.AreEqual('C:\P\B.pas', mAnswer.Groups[0].Usages[2].FileName);
  Assert.AreEqual(2, mAnswer.Groups[0].Usages[2].Line);
  Assert.AreEqual(7, mAnswer.Groups[0].Usages[2].Column);
  Assert.IsTrue(mAnswer.Groups[0].Replaceable);
  Assert.IsTrue(Pos('"changes"', mAnswer.Groups[0].EditJson) > 0);
  Assert.AreEqual('4 Verwendungen', mAnswer.Summary);
  Assert.AreEqual(2, mAnswer.Files);
  Assert.AreEqual(1, mAnswer.Skipped);
end;

procedure TAtlasDeprecatedUsagesViewTests.GroupWithoutEditIsNotReplaceable;
var
  mAnswer: TAtlasDeprecatedAnswer;
begin
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.FromText(cAnswer, mAnswer));
  Assert.IsFalse(mAnswer.Groups[1].Replaceable);
  Assert.AreEqual('', mAnswer.Groups[1].EditJson);
end;

procedure TAtlasDeprecatedUsagesViewTests.ReplaceableNeedsTheEdit;
var
  mAnswer: TAtlasDeprecatedAnswer;
begin
  // „replaceable“ ohne Änderung wäre ein Knopf ohne Wirkung: Die Gruppe gilt als nicht ersetzbar.
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.FromText(
    '{"groups":[{"symbol":"A","replacement":"B","replaceable":true,"usages":[]}]}', mAnswer));
  Assert.IsFalse(mAnswer.Groups[0].Replaceable);
end;

procedure TAtlasDeprecatedUsagesViewTests.ReadsBuildSourceAndCounts;
var
  mAnswer: TAtlasDeprecatedAnswer;
begin
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.FromText(cAnswer, mAnswer));
  Assert.IsTrue(mAnswer.Groups[1].Usages[0].FromBuild);
  Assert.IsFalse(mAnswer.Groups[0].Usages[0].FromBuild);
end;

procedure TAtlasDeprecatedUsagesViewTests.NullAndBrokenAreNoAnswer;
var
  mAnswer: TAtlasDeprecatedAnswer;
begin
  Assert.IsFalse(TAtlasDeprecatedUsagesReader.FromText('', mAnswer));
  Assert.IsFalse(TAtlasDeprecatedUsagesReader.FromText('null', mAnswer));
  Assert.IsFalse(TAtlasDeprecatedUsagesReader.FromText('{kaputt', mAnswer));
  Assert.AreEqual(0, Integer(Length(mAnswer.Groups)));
end;

procedure TAtlasDeprecatedUsagesViewTests.ArgumentsCarryFilesAndOnlyDeprecatedMessages;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mRoot: TJSONValue;
  mOptions: TJSONObject;
begin
  mMessages := TArray<TAtlasCompilerMessage>.Create(Default(TAtlasCompilerMessage), Default(TAtlasCompilerMessage));
  mMessages[0].Code := 'W1000';
  mMessages[0].FileName := 'C:\P\A.pas';
  mMessages[0].Line := 3;
  mMessages[0].Column := 5;
  mMessages[0].Text := 'Symbol ''OldCall'' ist veraltet';
  mMessages[1].Code := 'H2443';
  mRoot := TJSONObject.ParseJSONValue(TAtlasDeprecatedUsagesReader.Arguments(
    TArray<string>.Create('C:\P\A.pas', 'C:\P\B.pas'), mMessages));
  try
    mOptions := (mRoot as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual(2, Integer((mOptions.GetValue('files') as TJSONArray).Count));
    Assert.AreEqual(1, Integer((mOptions.GetValue('messages') as TJSONArray).Count));
    Assert.AreEqual('W1000',
      ((mOptions.GetValue('messages') as TJSONArray).Items[0] as TJSONObject).GetValue<string>('code'));
    Assert.AreEqual(5,
      ((mOptions.GetValue('messages') as TJSONArray).Items[0] as TJSONObject).GetValue<Integer>('column'));
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasDeprecatedUsagesViewTests.RecognizesTheDeprecatedCodes;
begin
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.IsDeprecatedCode('W1000'));
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.IsDeprecatedCode('w1001'));
  Assert.IsTrue(TAtlasDeprecatedUsagesReader.IsDeprecatedCode('W1006'));
  Assert.IsFalse(TAtlasDeprecatedUsagesReader.IsDeprecatedCode('W1002'));
  Assert.IsFalse(TAtlasDeprecatedUsagesReader.IsDeprecatedCode(''));
end;

procedure TAtlasDeprecatedUsagesViewTests.LogicReadsAndBuildsArguments;
var
  mLogic: TAtlasDeprecatedLogic;
  mAnswer: TAtlasDeprecatedAnswer;
begin
  mLogic := TAtlasDeprecatedUsagesReader.Logic;
  Assert.IsTrue(Assigned(mLogic.Read));
  Assert.IsTrue(Assigned(mLogic.Arguments));
  Assert.IsTrue(mLogic.Read(cAnswer, mAnswer));
  Assert.AreEqual(2, Integer(Length(mAnswer.Groups)));
  Assert.IsTrue(Pos('"files"', mLogic.Arguments(nil, nil)) > 0);
end;

end.
