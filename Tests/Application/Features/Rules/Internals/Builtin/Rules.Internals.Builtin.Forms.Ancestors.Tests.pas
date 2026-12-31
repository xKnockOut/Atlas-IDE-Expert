unit Rules.Internals.Builtin.Forms.Ancestors.Tests;

// Tests der Vorfahren-Formulardateien (#3401; vorher Teil von inherited-form-handler-without-inherited): Kette über
// inherited-Wurzeln bis zur object-Wurzel, ohne ReadFile oder ohne Datei leer, Vorfahr aus einem anderen Ordner über
// den Index.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFormAncestorsTests = class
  public
    [Test]
    procedure WithoutReadFileThereAreNoAncestors;
    [Test]
    procedure UnknownFormFileGivesNone;
    [Test]
    procedure ChainFollowsInheritedRootsUpToTheObjectRoot;
    [Test]
    procedure ObjectRootEndsTheChain;
    [Test]
    procedure AncestorInOtherFolderComesFromTheIndex;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Rules.Contract,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Builtin.Forms.Ancestors;

const
  cBaseDfm = 'object frmBasis: TfrmBasis'#10'  object btnOK: TButton'#10'    OnClick = btnOKClick'#10'  end'#10'end'#10;
  cMiddleDfm = 'inherited frmMitte: TfrmMitte'#10'  Caption = ''Mitte'''#10'end'#10;
  cMiddlePas = 'unit Mitte;'#10'interface'#10'uses Basis;'#10'type'#10'  TfrmMitte = class(TfrmBasis)'#10'  end;'#10 +
    'implementation'#10'end.';

/// <summary>Kontext mit den Dateien ANames (Inhalt ATexts); ohne Namen gibt es keinen Leser.</summary>
function ContextOf(const ANames, ATexts: TArray<string>): TRuleContext;
begin
  Result := Default(TRuleContext);
  if Length(ANames) > 0 then
  begin
    Result.ReadFile := TRuleAssert.FileReader(ANames, ATexts);
  end;
end;

{ TFormAncestorsTests }

procedure TFormAncestorsTests.WithoutReadFileThereAreNoAncestors;
begin
  Assert.AreEqual(0, Integer(Length(TFormAncestors.Collect(ContextOf(nil, nil), 'TfrmMitte',
    TArray<string>.Create('Mitte')))));
end;

procedure TFormAncestorsTests.UnknownFormFileGivesNone;
begin
  Assert.AreEqual(0, Integer(Length(TFormAncestors.Collect(ContextOf(TArray<string>.Create('Anders.dfm'),
    TArray<string>.Create(cBaseDfm)), 'TfrmMitte', TArray<string>.Create('Mitte')))));
end;

procedure TFormAncestorsTests.ChainFollowsInheritedRootsUpToTheObjectRoot;
var
  mForms: TArray<TAncestorForm>;
begin
  mForms := TFormAncestors.Collect(ContextOf(TArray<string>.Create('Mitte.dfm', 'Mitte.pas', 'Basis.dfm'),
    TArray<string>.Create(cMiddleDfm, cMiddlePas, cBaseDfm)), 'TfrmMitte', TArray<string>.Create('Mitte'));
  Assert.AreEqual(2, Integer(Length(mForms)));
  Assert.AreEqual('TfrmMitte', mForms[0].FormClass);
  Assert.IsTrue(mForms[0].IsInherited);
  Assert.AreEqual('Mitte.dfm', mForms[0].FileName);
  Assert.AreEqual('TfrmBasis', mForms[1].FormClass);
  Assert.IsFalse(mForms[1].IsInherited);
  mForms := nil;
end;

procedure TFormAncestorsTests.ObjectRootEndsTheChain;
var
  mForms: TArray<TAncestorForm>;
begin
  mForms := TFormAncestors.Collect(ContextOf(TArray<string>.Create('Basis.dfm'), TArray<string>.Create(cBaseDfm)),
    'TfrmBasis', TArray<string>.Create('Basis'));
  Assert.AreEqual(1, Integer(Length(mForms)));
  Assert.AreEqual(cBaseDfm, mForms[0].Text);
  mForms := nil;
end;

procedure TFormAncestorsTests.AncestorInOtherFolderComesFromTheIndex;
var
  mContext: TRuleContext;
  mIndex: ISymbolIndex;
  mForms: TArray<TAncestorForm>;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit Basis;'#10'interface'#10'uses Vcl.Forms;'#10'type'#10 +
    '  TfrmBasis = class(TForm)'#10'  end;'#10'implementation'#10'end.', 'C:\Basis\Basis.pas', nil));
  mContext := ContextOf(TArray<string>.Create('C:\Basis\Basis.dfm'), TArray<string>.Create(cBaseDfm));
  mContext.Index := mIndex;
  mForms := TFormAncestors.Collect(mContext, 'TfrmBasis', nil);
  Assert.AreEqual(1, Integer(Length(mForms)));
  Assert.AreEqual('C:\Basis\Basis.dfm', mForms[0].FileName);
  mForms := nil;
  mContext.ReadFile := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TFormAncestorsTests);

end.
