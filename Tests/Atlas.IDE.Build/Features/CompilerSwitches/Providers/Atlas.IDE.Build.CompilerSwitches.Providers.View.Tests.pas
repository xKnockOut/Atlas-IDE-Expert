unit Atlas.IDE.Build.CompilerSwitches.Providers.View.Tests;

// Fenster „Compiler-Schalter“ (#558), Kern: Antwort des Servers in Zeilen je
// Abschnitt mit Herkunft, Sprung nur mit Datei und Zeile, Projektoptionen
// bei Werten aus der .dproj, Minuszeichen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasCompilerSwitchViewTests = class
  public
    [Test]
    procedure ReadsSectionsInOrder;
    [Test]
    procedure DirectiveOriginCanJump;
    [Test]
    procedure ProjectOriginOpensOptions;
    [Test]
    procedure TargetOnlyWithProject;
    [Test]
    procedure NullIsNoView;
    [Test]
    procedure DeviationsOnly;
    /// <summary>Kern für die IDE-Seite: Entprellung und Lesen der Antwort.</summary>
    [Test]
    procedure LogicReadsAndFollows;
    [Test]
    procedure OnlyPascalFiles;
  end;

implementation

uses
  Atlas.Plugin.Editor.SourceFiles,
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.CompilerSwitches.Contract,
  Atlas.IDE.Build.CompilerSwitches.Providers.View;

/// <summary>Die geprüfte Rechnung über ihren Vertrag, wie die Shell sie nutzt.</summary>
function Logic: IAtlasCompilerSwitchesLogic;
begin
  Result := TAtlasCompilerSwitchReader.Create;
end;

const
  cAnswer =
    '{"configuration":"Debug","platform":"Win64","hasProject":true,"summary":"HINTS OFF",' +
    '"switches":[{"name":"R","longName":"RANGECHECKS","value":"-","projectValue":"+","deviates":true,' +
    '"origin":{"kind":"directive","text":"{$R-}","file":"C:\\P\\A.pas","line":9}},' +
    '{"name":"Q","longName":"OVERFLOWCHECKS","value":"+","projectValue":"+","deviates":false,' +
    '"origin":{"kind":"project","text":"DCC_IntegerOverflowCheck"}}],' +
    '"hints":{"name":"HINTS","value":"ON","projectValue":"ON","deviates":false,' +
    '"origin":{"kind":"default","text":""}},' +
    '"warnings":{"name":"WARNINGS","value":"ON","projectValue":"ON","deviates":false,' +
    '"origin":{"kind":"default","text":""}},' +
    '"warns":[{"name":"SYMBOL_PLATFORM","value":"OFF","projectValue":"ON","deviates":true,' +
    '"origin":{"kind":"include","text":"{$WARN SYMBOL_PLATFORM OFF}","file":"C:\\P\\Opt.inc","line":2}}],' +
    '"defines":[{"name":"DEBUG","origin":{"kind":"project","text":"Konfiguration Debug (.dproj)"}}]}';

function Parse(const AText: string; out AView: TAtlasCompilerSwitchView): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    Result := Logic.Read(mValue, AView);
  finally
    mValue.Free;
  end;
end;

{ TAtlasCompilerSwitchViewTests }

procedure TAtlasCompilerSwitchViewTests.ReadsSectionsInOrder;
var
  mView: TAtlasCompilerSwitchView;
  mNames: string;
  mRow: TAtlasSwitchRow;
begin
  Assert.IsTrue(Parse(cAnswer, mView));
  Assert.AreEqual('Debug', mView.Configuration);
  Assert.AreEqual('Win64', mView.Platform);
  Assert.AreEqual('HINTS OFF', mView.Summary);
  mNames := '';
  for mRow in mView.Rows do
  begin
    mNames := mNames + IntToStr(Ord(mRow.Section)) + ':' + mRow.Name + ' ';
  end;
  Assert.AreEqual('0:R 0:Q 1:HINTS 1:WARNINGS 1:SYMBOL_PLATFORM 2:DEBUG 3:platform 3:configuration ', mNames);
  Assert.AreEqual('RANGECHECKS', mView.Rows[0].LongName);
  Assert.AreEqual('Konfiguration Debug (.dproj)', mView.Rows[5].OriginText);
end;

procedure TAtlasCompilerSwitchViewTests.DirectiveOriginCanJump;
var
  mView: TAtlasCompilerSwitchView;
begin
  Assert.IsTrue(Parse(cAnswer, mView));
  Assert.IsTrue(mView.Rows[0].CanJump);
  Assert.AreEqual('C:\P\A.pas', mView.Rows[0].FileName);
  Assert.AreEqual(9, mView.Rows[0].Line);
  Assert.AreEqual<TAtlasSwitchOriginKind>(TAtlasSwitchOriginKind.Include, mView.Rows[4].Kind);
  Assert.IsTrue(mView.Rows[4].CanJump);
  Assert.AreEqual('C:\P\Opt.inc', mView.Rows[4].FileName);
  Assert.IsFalse(mView.Rows[1].CanJump);
  Assert.IsFalse(mView.Rows[2].CanJump);
end;

procedure TAtlasCompilerSwitchViewTests.ProjectOriginOpensOptions;
var
  mView: TAtlasCompilerSwitchView;
begin
  Assert.IsTrue(Parse(cAnswer, mView));
  Assert.IsTrue(mView.Rows[1].FromProject);
  Assert.AreEqual('DCC_IntegerOverflowCheck', mView.Rows[1].OriginText);
  Assert.IsFalse(mView.Rows[0].FromProject);
  Assert.IsFalse(mView.Rows[2].FromProject);
  Assert.IsTrue(mView.Rows[6].FromProject);
end;

procedure TAtlasCompilerSwitchViewTests.TargetOnlyWithProject;
var
  mView: TAtlasCompilerSwitchView;
begin
  Assert.IsTrue(Parse('{"configuration":"","platform":"","hasProject":false,"summary":"","switches":[]}', mView));
  Assert.AreEqual(0, Integer(Length(mView.Rows)));
end;

procedure TAtlasCompilerSwitchViewTests.NullIsNoView;
var
  mView: TAtlasCompilerSwitchView;
begin
  Assert.IsFalse(Parse('null', mView));
  Assert.IsFalse(Logic.Read(nil, mView));
  Assert.AreEqual(0, Integer(Length(mView.Rows)));
end;

procedure TAtlasCompilerSwitchViewTests.DeviationsOnly;
var
  mView: TAtlasCompilerSwitchView;
  mRows: TAtlasSwitchRows;
begin
  Assert.IsTrue(Parse(cAnswer, mView));
  mRows := mView.Deviations;
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('R', mRows[0].Name);
  Assert.AreEqual('SYMBOL_PLATFORM', mRows[1].Name);
end;

procedure TAtlasCompilerSwitchViewTests.LogicReadsAndFollows;
var
  mFollow: IAtlasSwitchFollow;
  mView: TAtlasCompilerSwitchView;
begin
  mFollow := Logic.NewFollow;
  Assert.IsTrue(mFollow.Moved('C:\P\A.pas', 2, 5, 1000));
  Assert.AreEqual('C:\P\A.pas', mFollow.FileName);
  Assert.AreEqual(5, mFollow.Character);
  Assert.IsFalse(Logic.Read(nil, mView), 'null ist keine Antwort');
end;

procedure TAtlasCompilerSwitchViewTests.OnlyPascalFiles;
begin
  Assert.IsTrue(TAtlasSourceFiles.IsPascal('C:\P\A.pas'));
  Assert.IsTrue(TAtlasSourceFiles.IsPascal('C:\P\Projekt.DPR'));
  Assert.IsTrue(TAtlasSourceFiles.IsPascal('C:\P\Optionen.inc'));
  Assert.IsFalse(TAtlasSourceFiles.IsPascal('C:\P\Form.dfm'));
  Assert.IsFalse(TAtlasSourceFiles.IsPascal(''));
end;

end.
