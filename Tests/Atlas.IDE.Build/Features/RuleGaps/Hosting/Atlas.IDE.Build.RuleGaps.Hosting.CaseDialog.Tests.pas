unit Atlas.IDE.Build.RuleGaps.Hosting.CaseDialog.Tests;

// Dialog „Minimalfall“ zu einer Regellücke (#3933): entsteht mit Fenster, zeigt Hinweis, Größe und Fall, warnt vor nicht
// ersetzten Teilen des Projekts und kopiert den Issue-Entwurf ohne Angaben aus dem Projekt mit dem Fall, wie er im Feld
// steht.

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
    /// <summary>Dialog zu einem Fall, in dem AKept im Original steht; ersetzt FDialog.</summary>
    procedure Open(AKept: TAtlasRuleGapCaseParts);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsNoteSizeAndCase;
    [Test]
    procedure CopiesDraftWithEditedCase;
    /// <summary>Alles ersetzt: Hinweis ohne Warnung. Sonst nennt eine Warnung genau die nicht ersetzten Teile.
    /// </summary>
    [Test]
    procedure WarnsOfKeptParts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Style.Signal,
  Atlas.IDE.Build.RuleGaps.Providers.View,
  Atlas.IDE.Build.RuleGaps.Hosting.Texts,
  Atlas.Tests.DialogSmoke;

{ TAtlasRuleGapCaseDialogTests }

procedure TAtlasRuleGapCaseDialogTests.Setup;
begin
  Open([]);
end;

procedure TAtlasRuleGapCaseDialogTests.Open(AKept: TAtlasRuleGapCaseParts);
var
  mGroup: TAtlasRuleGapGroup;
  mCase: TAtlasRuleGapCase;
  mServices: TAtlasRuleGapServices;
begin
  mGroup := Default(TAtlasRuleGapGroup);
  mGroup.Code := 'W1036';
  mGroup.Draft := 'Entwurf mit Meier.pas';
  mGroup.CaseDraft := 'Neutral';
  mCase := Default(TAtlasRuleGapCase);
  mCase.Text := 'unit U;';
  mCase.Holds := True;
  mCase.Kept := AKept;
  mCase.Lines := 9;
  mCase.OriginalLines := 120;
  mServices := Default(TAtlasRuleGapServices);
  mServices.Logic := TAtlasRuleGapView.Create;
  mServices.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  FreeAndNil(FDialog);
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
  Assert.IsTrue(FCopied.StartsWith('Neutral'), FCopied);
  Assert.IsFalse(FCopied.Contains('Meier'), 'nichts aus dem Projekt: ' + FCopied);
  Assert.IsTrue(FCopied.Contains('```pascal' + sLineBreak + 'unit Kurz;' + sLineBreak + '```'), FCopied);
  Assert.IsTrue(FCopied.Contains(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseUnchecked)), 'Hinweis dabei');
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.Copied, ['W1036']), string(FDialog.Status.Caption));
end;

procedure TAtlasRuleGapCaseDialogTests.WarnsOfKeptParts;
begin
  TAtlasDialogSmoke.Realize(FDialog);
  Assert.AreEqual(TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseReplaced), string(FDialog.Privacy.Caption));
  Assert.AreEqual(Ord(TAtlasSignalKind.Info), Ord(FDialog.Privacy.Kind));
  Open([TAtlasRuleGapCasePart.Strings, TAtlasRuleGapCasePart.Names]);
  TAtlasDialogSmoke.Realize(FDialog);
  Assert.AreEqual(TAtlasRuleGapStrings.Fmt(TAtlasRuleGapTextId.CaseKept,
    [TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseKeptStrings) + ', ' +
    TAtlasRuleGapStrings.Text(TAtlasRuleGapTextId.CaseKeptNames)]), string(FDialog.Privacy.Caption));
  Assert.AreEqual(Ord(TAtlasSignalKind.Warn), Ord(FDialog.Privacy.Kind));
end;

end.
