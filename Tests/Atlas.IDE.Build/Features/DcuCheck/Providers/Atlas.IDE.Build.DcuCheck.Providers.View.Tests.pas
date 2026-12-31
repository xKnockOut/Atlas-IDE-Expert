unit Atlas.IDE.Build.DcuCheck.Providers.View.Tests;

// Prüfung auf veraltete und fremde .dcu (#552), Kern ohne Oberfläche: Auslöser nach Compilerfehlern, Unit einer
// Meldung, Antwort des Servers und Auswahl der abholbaren Dateien.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.DcuCheck.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasDcuCheckReaderTests = class
  private
    FReader: IAtlasDcuCheckLogic;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure TriggerFindsF2051F2063AndF2084;
    [Test]
    procedure TriggerIgnoresOtherMessages;
    [Test]
    procedure UnitOfMessageReadsBothLanguages;
    [Test]
    procedure ReadsFindingsAndCounts;
    [Test]
    procedure AnswerWithoutFindingsIsRefused;
    [Test]
    procedure RemovableFilesSkipInstallFolderAndDuplicates;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DcuCheck.Providers.View;

const
  cAnswer = '{"folders":3,"files":9,"foreignChecked":true,"findings":[{"kind":"stale","unit":"Bar","files":[' +
    '{"file":"C:\\Libs\\Bar.dcu","name":"Bar.dcu","date":"d1","role":"library","removable":true}],' +
    '"source":"C:\\Libs\\Bar.pas","sourceDate":"d2"},{"kind":"foreign","unit":"Baz","files":[' +
    '{"file":"C:\\Libs\\Bar.dcu","name":"Bar.dcu","date":"d1","role":"search","removable":true},' +
    '{"file":"C:\\Delphi\\Baz.dcu","name":"Baz.dcu","date":"d1","role":"install","removable":true}],' +
    '"header":"4F","reference":"4E"}]}';

{ TAtlasDcuCheckReaderTests }

procedure TAtlasDcuCheckReaderTests.SetUp;
begin
  FReader := TAtlasDcuCheckReader.Create;
end;

procedure TAtlasDcuCheckReaderTests.TearDown;
begin
  FReader := nil;
end;

function Msg(const ACode, AText: string): TAtlasCompilerMessage;
begin
  Result := Default(TAtlasCompilerMessage);
  Result.Code := ACode;
  Result.Text := AText;
end;

procedure TAtlasDcuCheckReaderTests.TriggerFindsF2051F2063AndF2084;
var
  mUnits: TArray<string>;
begin
  Assert.IsTrue(FReader.Trigger([Msg('F2051', 'Unit Vcl.Forms was compiled with a different version ' +
    'of System.Classes.TComponent'), Msg('F2051', 'Unit Vcl.Forms was compiled with a different version of X'),
    Msg('F2063', 'Could not compile used unit ''Data.DB''')], mUnits));
  Assert.AreEqual(2, Integer(Length(mUnits)), 'ohne Doppelte');
  Assert.AreEqual('Vcl.Forms', mUnits[0]);
  Assert.AreEqual('Data.DB', mUnits[1]);
  Assert.IsTrue(FReader.Trigger([Msg('F2084', 'Internal Error: AV004')], mUnits));
  Assert.AreEqual(0, Integer(Length(mUnits)), 'F2084 nennt keine Unit: das ganze Projekt');
end;

procedure TAtlasDcuCheckReaderTests.TriggerIgnoresOtherMessages;
var
  mUnits: TArray<string>;
begin
  Assert.IsFalse(FReader.Trigger([Msg('E2003', 'Undeclared identifier'), Msg('W1000', 'x')], mUnits));
  Assert.IsFalse(FReader.Trigger(nil, mUnits));
end;

procedure TAtlasDcuCheckReaderTests.UnitOfMessageReadsBothLanguages;
begin
  Assert.AreEqual('Foo', TAtlasDcuCheckReader.UnitOfMessage('F2051',
    'Unit Foo wurde mit einer anderen Version von Bar kompiliert'));
  Assert.AreEqual('Data.DB', TAtlasDcuCheckReader.UnitOfMessage('F2063',
    'Verwendete Unit ''Data.DB'' kann nicht kompiliert werden'));
  Assert.AreEqual('', TAtlasDcuCheckReader.UnitOfMessage('F2051', 'ohne Namen'));
  Assert.AreEqual('', TAtlasDcuCheckReader.UnitOfMessage('F2063', 'ohne Anführungszeichen'));
  Assert.AreEqual('', TAtlasDcuCheckReader.UnitOfMessage('E2003', 'Unit Foo'));
end;

procedure TAtlasDcuCheckReaderTests.ReadsFindingsAndCounts;
var
  mAnswer: TAtlasDcuAnswer;
begin
  Assert.IsTrue(FReader.Read(cAnswer, mAnswer));
  Assert.AreEqual(3, mAnswer.Folders);
  Assert.AreEqual(9, mAnswer.Files);
  Assert.IsTrue(mAnswer.ForeignChecked);
  Assert.AreEqual(2, Integer(Length(mAnswer.Findings)));
  Assert.AreEqual(Ord(TAtlasDcuKind.Stale), Ord(mAnswer.Findings[0].Kind));
  Assert.AreEqual('C:\Libs\Bar.pas', mAnswer.Findings[0].Source);
  Assert.AreEqual(Ord(TAtlasDcuKind.Foreign), Ord(mAnswer.Findings[1].Kind));
  Assert.IsFalse(mAnswer.Findings[1].Files[1].Removable, 'unter dem Installationsordner nie abholbar');
end;

procedure TAtlasDcuCheckReaderTests.AnswerWithoutFindingsIsRefused;
var
  mAnswer: TAtlasDcuAnswer;
begin
  Assert.IsFalse(FReader.Read('{"folders":3}', mAnswer));
  Assert.IsFalse(FReader.Read('kein Json', mAnswer));
end;

procedure TAtlasDcuCheckReaderTests.RemovableFilesSkipInstallFolderAndDuplicates;
var
  mAnswer: TAtlasDcuAnswer;
  mFiles: TArray<TAtlasDcuFile>;
begin
  Assert.IsTrue(FReader.Read(cAnswer, mAnswer));
  mFiles := FReader.RemovableFiles(mAnswer.Findings);
  Assert.AreEqual(1, Integer(Length(mFiles)));
  Assert.AreEqual('C:\Libs\Bar.dcu', mFiles[0].FileName);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDcuCheckReaderTests);

end.
