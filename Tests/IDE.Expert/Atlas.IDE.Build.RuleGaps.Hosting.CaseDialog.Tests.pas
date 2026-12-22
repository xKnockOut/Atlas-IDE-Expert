unit Atlas.IDE.Build.RuleGaps.Hosting.CaseDialog.Tests;

// Dialog „Minimalfall“ zu einer Regellücke (#3933): entsteht mit Fenster, zeigt Hinweis, Größe und Fall und kopiert den
// Issue-Entwurf mit dem Fall, wie er im Feld steht.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.RuleGaps.Contract,
  Atlas.IDE.Build.RuleGaps.Hosting.CaseDialog;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasRuleGapCaseDialogTests = class
  private
    FDialog: TAtlasRuleGapCaseDialog;
    FCopied: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsNoteSizeAndCase;
    [Test]
    procedure CopiesDraftWithEditedCase;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.RuleGaps.View,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts,
  Atlas.Tests.DialogSmoke;

{ TAtlasRuleGapCaseDialogTests }

procedure TAtlasRuleGapCaseDialogTests.Setup;
var
  mGroup: TAtlasRuleGapGroup;
  mCase: TAtlasRuleGapCase;
  mServices: TAtlasRuleGapServices;
begin
  mGroup := Default(TAtlasRuleGapGroup);
  mGroup.Code := 'W1036';
  mGroup.Draft := 'Entwurf';
  mCase := Default(TAtlasRuleGapCase);
  mCase.Text := 'unit U;';
  mCase.Holds := True;
  mCase.Lines := 9;
  mCase.OriginalLines := 120;
  mServices := Default(TAtlasRuleGapServices);
  mServices.Logic := TAtlasRuleGapView.Logic;
  mServices.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  FDialog := TAtlasRuleGapCaseDialog.CreateDialog(nil, mGroup, mCase, mServices);
end;

procedure TAtlasRuleGapCaseDialogTests.TearDown;
begin
  FreeAndNil(FDialog);
  FCopied := '';
end;

procedure TAtlasRuleGapCaseDialogTests.ShowsNoteSizeAndCase;
begin
  Assert.IsTrue(TAtlasDialogSmoke.Realize(FDialog) > 1);
  Assert.Contains(string(FDialog.Note.Caption), 'W1036');
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseLines, [9, 120]), string(FDialog.Status.Caption));
  Assert.AreEqual('unit U;', FDialog.CaseMemo.Lines[0]);
end;

procedure TAtlasRuleGapCaseDialogTests.CopiesDraftWithEditedCase;
begin
  TAtlasDialogSmoke.Realize(FDialog);
  FDialog.CaseMemo.Lines.Text := 'unit Kurz;';
  FDialog.CopyButton.Click;
  Assert.IsTrue(FCopied.StartsWith('Entwurf'), FCopied);
  Assert.IsTrue(FCopied.Contains('```pascal' + sLineBreak + 'unit Kurz;' + sLineBreak + '```'), FCopied);
  Assert.IsTrue(FCopied.Contains(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseUnchecked)), 'Hinweis dabei');
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Copied, ['W1036']), string(FDialog.Status.Caption));
end;

end.
