unit Rules.Internals.Builtin.ProjectFormComment.Tests;

// Regel project-form-comment (#3480): Formular-Kommentar {frmX} der Projekteinträge in .dpr und .dpk.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TProjectFormCommentTests = class
  public
    [Test]
    procedure MissingComment;
    [Test]
    procedure MissingCommentAlsoFixesProject;
    [Test]
    procedure NameDiffers;
    [Test]
    procedure FrameWithoutClass;
    [Test]
    procedure DataModuleWithoutClass;
    [Test]
    procedure FormWithClass;
    [Test]
    procedure KindFromIndex;
    [Test]
    procedure Superfluous;
    [Test]
    procedure CorrectEntriesSilent;
    [Test]
    procedure UnreadableUnitSilent;
    [Test]
    procedure InactiveEntrySilent;
    [Test]
    procedure CasesOptionLimits;
    [Test]
    procedure PackageContains;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.InactiveRegions,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectFormComment,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

const
  cKunden = 'unit Kunden;'#13#10'interface'#13#10'uses Vcl.Forms;'#13#10'type'#13#10 +
    '  TfrmKunden = class(TForm)'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.';
  cKundenDfm = 'object frmKunden: TfrmKunden'#13#10'  Caption = ''Kunden'''#13#10'end';
  cAdresse = 'unit Adresse;'#13#10'interface'#13#10'uses Vcl.Forms;'#13#10'type'#13#10 +
    '  TfraAdresse = class(TFrame)'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.';
  cAdresseDfm = 'object fraAdresse: TfraAdresse'#13#10'end';
  cLieferung = 'unit Lieferung;'#13#10'interface'#13#10'uses Basis;'#13#10'type'#13#10 +
    '  TfraLieferung = class(TBasisRahmen)'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.';
  cLieferungDfm = 'inherited fraLieferung: TfraLieferung'#13#10'end';
  cDaten = 'unit Daten;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10 +
    '  TdmDaten = class(TDataModule)'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.';
  cDatenDfm = 'object dmDaten: TdmDaten'#13#10'end';
  cTools = 'unit Tools;'#13#10'interface'#13#10'implementation'#13#10'end.';
  cProject =
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10 +
    '        <MainSource>Kasse.dpr</MainSource>'#13#10 +
    '    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '        <DCCReference Include="Forms\Kunden.pas"/>'#13#10 +
    '    </ItemGroup>'#13#10 +
    '</Project>';

function Dpr(const AEntries: string): string;
begin
  Result := 'program Kasse;'#13#10'uses'#13#10'  Vcl.Forms,'#13#10 + AEntries + ';'#13#10'{$R *.res}'#13#10 +
    'begin'#13#10'end.';
end;

/// <summary>Inhalt der Testdatei AName (relativ zur Projektquelle, / und \ gleich); '' ohne.</summary>
function TestFile(const AName: string; AWithProject: Boolean): string;
const
  cNames: array[0..9] of string = ('forms\kunden.pas', 'forms\kunden.dfm', 'adresse.pas', 'adresse.dfm',
    'lieferung.pas', 'lieferung.dfm', 'daten.pas', 'daten.dfm', 'tools.pas', 'kasse.dproj');
  cContents: array[0..9] of string = (cKunden, cKundenDfm, cAdresse, cAdresseDfm, cLieferung, cLieferungDfm, cDaten,
    cDatenDfm, cTools, cProject);
var
  mIndex: Integer;
  mName: string;
begin
  mName := LowerCase(AName.Replace('/', '\'));
  Result := '';
  for mIndex := 0 to High(cNames) do
  begin
    if cNames[mIndex] = mName then
    begin
      Result := cContents[mIndex];
    end;
  end;
  if (mName = 'kasse.dproj') and not AWithProject then
  begin
    Result := '';
  end;
end;

function Run(const AText, AConfig: string; AWithProject: Boolean; const AIndex: ISymbolIndex;
  const AFileName: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := Default(TRuleContext);
  mContext.FileName := 'C:\P\' + AFileName;
  mContext.RelativePath := AFileName;
  mContext.Text := AText;
  mContext.Index := AIndex;
  mContext.InactiveRanges := TInactiveRegions.Ranges(AText, nil);
  mContext.ReadFile :=
    function(const AName: string; out AData: TBytes): Boolean
    var
      mText: string;
    begin
      mText := TestFile(AName, AWithProject);
      Result := mText <> '';
      AData := TEncoding.UTF8.GetBytes(mText);
    end;
  Result := TRuleAssert.ContextFindings(TProjectFormCommentRule.Create, mContext, AConfig);
  mContext := Default(TRuleContext);
end;

function Check(const AEntries: string): TArray<TRuleFinding>;
begin
  Result := Run(Dpr(AEntries), '', False, nil, 'Kasse.dpr');
end;

{ TProjectFormCommentTests }

procedure TProjectFormCommentTests.MissingComment;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Check('  Kunden in ''Forms\Kunden.pas''');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(cProjectFormCommentRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('Kunden hat eine Formulardatei (Forms\Kunden.dfm, frmKunden), aber keinen Formular-Kommentar; ' +
    'die IDE behandelt die Unit wie reinen Code.', mFindings[0].Message);
  Assert.AreEqual(3, mFindings[0].Range.StartPos.Line);
  Assert.AreEqual(2, mFindings[0].Range.StartPos.Character);
  Assert.AreEqual(30, mFindings[0].Range.EndPos.Character);
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('Formular-Kommentar {frmKunden} ergänzen', mFix.Title);
  Assert.AreEqual(' {frmKunden}', mFix.Edits[0].NewText);
  Assert.AreEqual(30, mFix.Edits[0].Range.StartPos.Character);
  Assert.AreEqual(30, mFix.Edits[0].Range.EndPos.Character);
  Assert.AreEqual(0, Integer(Length(mFix.OtherFiles)), 'ohne .dproj');
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.MissingCommentAlsoFixesProject;
var
  mFindings: TArray<TRuleFinding>;
  mFix: TRuleFix;
begin
  mFindings := Run(Dpr('  Kunden in ''Forms\Kunden.pas'''), '', True, nil, 'Kasse.dpr');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFix := mFindings[0].Fixes[0];
  Assert.AreEqual('Formular-Kommentar {frmKunden} ergänzen (auch in Kasse.dproj)', mFix.Title);
  Assert.AreEqual(1, Integer(Length(mFix.OtherFiles)));
  Assert.AreEqual('C:\P\Kasse.dproj', mFix.OtherFiles[0].FileName);
  Assert.IsTrue(mFix.OtherFiles[0].Edits[0].NewText.Contains('<Form>frmKunden</Form>'),
    mFix.OtherFiles[0].Edits[0].NewText);
  Assert.IsTrue(mFix.Safe, 'Art bekannt: nur Kommentar und .dproj');
  mFix := Default(TRuleFix);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.NameDiffers;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Kunden in ''Forms\Kunden.pas'' {frmKunde}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Formular-Kommentar {frmKunde} passt nicht zu Forms\Kunden.dfm (frmKunden).', mFindings[0].Message);
  Assert.AreEqual(31, mFindings[0].Range.StartPos.Character, 'am Kommentar');
  Assert.AreEqual('{frmKunden}', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual('Formular-Kommentar in {frmKunden} umbenennen', mFindings[0].Fixes[0].Title);
  mFindings := Check('  Kunden in ''Forms\Kunden.pas'' {FRMKUNDEN}');
  Assert.AreEqual(0, Integer(Length(mFindings)), 'ohne Groß-/Kleinschreibung: ' + TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectFormCommentTests.FrameWithoutClass;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Adresse in ''Adresse.pas'' {fraAdresse}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('fraAdresse ist ein Rahmen: Der Formular-Kommentar braucht ": TFrame".', mFindings[0].Message);
  Assert.AreEqual('{fraAdresse: TFrame}', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := Check('  Adresse in ''Adresse.pas''');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(' {fraAdresse: TFrame}', mFindings[0].Fixes[0].Edits[0].NewText, 'fehlender Kommentar mit Klasse');
  mFindings := nil;
end;

procedure TProjectFormCommentTests.DataModuleWithoutClass;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Daten in ''Daten.pas'' {dmDaten}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('dmDaten ist ein Datenmodul: Der Formular-Kommentar braucht die Klasse (": TDataModule").',
    mFindings[0].Message);
  Assert.AreEqual('{dmDaten: TDataModule}', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.FormWithClass;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Kunden in ''Forms\Kunden.pas'' {frmKunden: TFrame}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('frmKunden ist ein Formular: Der Formular-Kommentar hat keine Klasse.', mFindings[0].Message);
  Assert.AreEqual('{frmKunden}', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.KindFromIndex;
const
  cBasis = 'unit Basis;'#10'interface'#10'uses Vcl.Forms;'#10'type'#10'  TBasisRahmen = class(TFrame)'#10 +
    '  end;'#10'implementation'#10'end.';
var
  mIndex: ISymbolIndex;
  mFindings: TArray<TRuleFinding>;
  mText: string;
begin
  mText := Dpr('  Lieferung in ''Lieferung.pas'' {fraLieferung}');
  mFindings := Run(mText, '', False, nil, 'Kasse.dpr');
  Assert.AreEqual(0, Integer(Length(mFindings)), 'ohne Index unbekannt: ' + TRuleAssert.LineMessages(mFindings));
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cBasis, 'C:\P\Basis.pas', nil));
  mFindings := Run(mText, '', False, mIndex, 'Kasse.dpr');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('{fraLieferung: TFrame}', mFindings[0].Fixes[0].Edits[0].NewText);
  mFindings := nil;
  mIndex := nil;
end;

procedure TProjectFormCommentTests.Superfluous;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Tools in ''Tools.pas'' {frmTools}');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual('Formular-Kommentar {frmTools}, aber Tools.pas hat keine Formulardatei.', mFindings[0].Message);
  Assert.AreEqual('', mFindings[0].Fixes[0].Edits[0].NewText);
  Assert.AreEqual(22, mFindings[0].Fixes[0].Edits[0].Range.StartPos.Character, 'ab dem Ende des Pfads');
  Assert.AreEqual(33, mFindings[0].Fixes[0].Edits[0].Range.EndPos.Character);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.CorrectEntriesSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Kunden in ''Forms\Kunden.pas'' {frmKunden},'#13#10 +
    '  Adresse in ''Adresse.pas'' {fraAdresse: TFrame},'#13#10 +
    '  Daten in ''Daten.pas'' {dmDaten: TDataModule},'#13#10 +
    '  Tools in ''Tools.pas'','#13#10 +
    '  System.SysUtils');
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectFormCommentTests.UnreadableUnitSilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  Fehlt in ''Fehlt.pas'' {frmFehlt}');
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectFormCommentTests.InactiveEntrySilent;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Check('  {$IFDEF NIE_GESETZT}'#13#10'  Kunden in ''Forms\Kunden.pas'','#13#10'  {$ENDIF}'#13#10 +
    '  Tools in ''Tools.pas''');
  Assert.AreEqual(0, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TProjectFormCommentTests.CasesOptionLimits;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run(Dpr('  Kunden in ''Forms\Kunden.pas'','#13#10'  Tools in ''Tools.pas'' {frmTools}'),
    '{"rules":{"project-form-comment":{"cases":["superfluous"]}}}', False, nil, 'Kasse.dpr');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(mFindings[0].Message.StartsWith('Formular-Kommentar {frmTools}'), mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.PackageContains;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run('package Kasse;'#13#10'requires rtl, vcl;'#13#10'contains'#13#10 +
    '  Kunden in ''Forms\Kunden.pas'';'#13#10'end.', '', False, nil, 'Kasse.dpk');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(mFindings[0].Message.StartsWith('Kunden hat eine Formulardatei'), mFindings[0].Message);
  mFindings := nil;
end;

procedure TProjectFormCommentTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cProjectFormCommentRuleId));
end;

end.
