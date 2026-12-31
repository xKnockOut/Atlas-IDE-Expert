unit Atlas.IDE.Build.Rebuild.Internals.Advice.Tests;

// Befund des sauberen Neubaus (#569): Argumente und Antwort des Serverbefehls, der Grund in einem Satz und die Auswahl
// der zu löschenden .dcu.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRebuildAdvicesTests = class
  public
    [Test]
    procedure ArgumentsNameProjectAndMode;
    [Test]
    procedure AdviceIsReadFromTheAnswer;
    [Test]
    procedure PendingOrUnknownAnswersGiveNoAdvice;
    [Test]
    procedure ReasonNamesTheFirstChangesAndTheRest;
    [Test]
    procedure SelectTakesOnlyDcusOfTheNamedUnits;
    [Test]
    procedure SelectTakesDcusWithSourceForTheWholeProject;
    [Test]
    procedure SelectTakesNothingForTheWholeProjectWithoutSourceList;
    [Test]
    procedure SelectFindsDottedNamesInLongSourceLists;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Build.Rebuild.Contract,
  Atlas.IDE.Build.Rebuild.Internals.Advice;

const
  cUnits = '{"known":true,"pending":false,"scope":"units","units":["A","B"],"changeCount":1,' +
    '"changes":[{"kind":"fileChanged","name":"C:\\P\\A.pas","before":"1","after":"2"}]}';
  // C hat keinen Quelltext (nur als DCU geliefert): Der Server nennt nur A und B (F-12).
  cAll = '{"known":true,"pending":false,"scope":"all","units":[],"changeCount":1,' +
    '"changes":[{"kind":"defines","name":"TRACE","before":"","after":"TRACE"}],"sourceUnits":["A","B"]}';
  // Älterer Server: scope all ohne sourceUnits.
  cAllOld = '{"known":true,"pending":false,"scope":"all","units":[],"changeCount":1,' +
    '"changes":[{"kind":"defines","name":"TRACE","before":"","after":"TRACE"}]}';

function Project: TAtlasCompileProject;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := 'C:\P\P.dproj';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.Kind := TAtlasCompileKind.Make;
end;

{ TAtlasRebuildAdvicesTests }

procedure TAtlasRebuildAdvicesTests.ArgumentsNameProjectAndMode;
var
  mText: string;
begin
  mText := TAtlasRebuildAdvices.Arguments(Project, '37.0', False);
  Assert.IsTrue(mText.Contains('"project":"C:\\P\\P.dproj"'));
  Assert.IsTrue(mText.Contains('"config":"Debug"'));
  Assert.IsTrue(mText.Contains('"platform":"Win32"'));
  Assert.IsTrue(mText.Contains('"compiler":"37.0"'));
  Assert.IsTrue(mText.Contains('"mode":"check"'));
  Assert.IsTrue(TAtlasRebuildAdvices.Arguments(Project, '', True).Contains('"mode":"store"'));
end;

procedure TAtlasRebuildAdvicesTests.AdviceIsReadFromTheAnswer;
var
  mAdvice: TAtlasRebuildAdvice;
begin
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cUnits, mAdvice));
  Assert.IsTrue(mAdvice.Scope = TAtlasRebuildScope.Units);
  Assert.AreEqual(2, Integer(Length(mAdvice.Units)));
  Assert.AreEqual('fileChanged', mAdvice.Changes[0].Kind);
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cAll, mAdvice));
  Assert.IsTrue(mAdvice.Scope = TAtlasRebuildScope.All);
end;

procedure TAtlasRebuildAdvicesTests.PendingOrUnknownAnswersGiveNoAdvice;
var
  mAdvice: TAtlasRebuildAdvice;
begin
  Assert.IsFalse(TAtlasRebuildAdvices.ReadAdvice('', mAdvice));
  Assert.IsFalse(TAtlasRebuildAdvices.ReadAdvice('{"pending":true,"known":false}', mAdvice));
  Assert.IsFalse(TAtlasRebuildAdvices.ReadAdvice('{"pending":false,"known":false,"scope":"none"}', mAdvice));
end;

procedure TAtlasRebuildAdvicesTests.ReasonNamesTheFirstChangesAndTheRest;
var
  mAdvice: TAtlasRebuildAdvice;
  mReason: string;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cUnits, mAdvice));
  mReason := TAtlasRebuildAdvices.Reason(mAdvice);
  Assert.IsTrue(mReason.Contains('A.pas'), 'nur der Dateiname, ohne Ordner');
  Assert.IsFalse(mReason.Contains('C:'));
  mAdvice.ChangeCount := 5;
  Assert.IsTrue(TAtlasRebuildAdvices.Reason(mAdvice).Contains('4'), 'und 4 weitere');
end;

procedure TAtlasRebuildAdvicesTests.SelectTakesOnlyDcusOfTheNamedUnits;
var
  mAdvice: TAtlasRebuildAdvice;
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cUnits, mAdvice));
  mFiles := TAtlasRebuildAdvices.Select(['C:\D\a.dcu', 'C:\D\B.dcu', 'C:\D\C.dcu', 'C:\D\A.txt'], mAdvice);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\D\a.dcu', mFiles[0]);
  Assert.AreEqual('C:\D\B.dcu', mFiles[1]);
end;

procedure TAtlasRebuildAdvicesTests.SelectTakesDcusWithSourceForTheWholeProject;
var
  mAdvice: TAtlasRebuildAdvice;
  mFiles: TArray<string>;
begin
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cAll, mAdvice));
  // Zwei .dcu mit Quelltext, eine ohne (C), dazu keine andere Datei als .dcu (F-12).
  mFiles := TAtlasRebuildAdvices.Select(['C:\D\A.dcu', 'C:\D\B.DCU', 'C:\D\C.dcu', 'C:\D\x.exe'], mAdvice);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\D\A.dcu', mFiles[0]);
  Assert.AreEqual('C:\D\B.DCU', mFiles[1]);
end;

procedure TAtlasRebuildAdvicesTests.SelectTakesNothingForTheWholeProjectWithoutSourceList;
var
  mAdvice: TAtlasRebuildAdvice;
begin
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cAllOld, mAdvice));
  Assert.IsFalse(mAdvice.HasSourceUnits);
  Assert.AreEqual(0, Integer(Length(TAtlasRebuildAdvices.Select(['C:\D\A.dcu', 'C:\D\B.dcu'], mAdvice))));
end;

procedure TAtlasRebuildAdvicesTests.SelectFindsDottedNamesInLongSourceLists;
var
  mAdvice: TAtlasRebuildAdvice;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  // P-05: sourceUnits umfasst alle Units des Uses-Graphen, also schnell Tausende.
  Assert.IsTrue(TAtlasRebuildAdvices.ReadAdvice(cAll, mAdvice));
  SetLength(mAdvice.SourceUnits, 5000);
  for mIndex := 0 to High(mAdvice.SourceUnits) do
  begin
    mAdvice.SourceUnits[mIndex] := 'Lib.Unit' + IntToStr(mIndex);
  end;
  mAdvice.SourceUnits[4999] := 'Vcl.Forms.Extra';
  mFiles := TAtlasRebuildAdvices.Select(['C:\D\lib.unit17.dcu', 'C:\D\Vcl.Forms.dcu', 'C:\D\VCL.FORMS.EXTRA.dcu',
    'C:\D\Lib.Unit5000.dcu'], mAdvice);
  Assert.AreEqual(2, Integer(Length(mFiles)));
  Assert.AreEqual('C:\D\lib.unit17.dcu', mFiles[0]);
  Assert.AreEqual('C:\D\VCL.FORMS.EXTRA.dcu', mFiles[1]);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRebuildAdvicesTests);

end.
