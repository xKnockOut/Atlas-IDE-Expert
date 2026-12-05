unit Atlas.IDE.VersionControl.Shell.SettingsBranch;

// Versionsverwaltung: Branches (#1288), SVN (#1290), Externals (#1291, #1292) und Git (#1289).
// Schalter, Texte und Auswahlen sind gebundene Felder der Seite (Werte wie im Schema); die Regeln für Externals
// (vcs.externals.rules) liest und schreibt der Teil selbst.

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.VersionControl.Shell.SettingsPart;

type
  TAtlasSettingsVcsBranchPart = class(TAtlasVcsSettingsPart)
  public const
    cRulesKey = 'vcs.externals.rules';
    /// <summary>Feld für die Externals-Regeln (Pixel bei 96 dpi).</summary>
    cRulesWidth = 466;
    cRulesHeight = 80;
  private
    FVcsBranchSvnSource: TAtlasChoiceBox;
    FVcsBranchSvnAfter: TAtlasChoiceBox;
    FVcsExternalsOnBranch: TAtlasChoiceBox;
    FVcsExternalsSuggest: TAtlasChoiceBox;
    FVcsExternalsRules: TMemo;
    FVcsExternalsRulesError: TLabel;
    FVcsExternalsUpdate: TAtlasChoiceBox;
    FVcsBranchGitBase: TAtlasChoiceBox;
    FVcsBranchGitPush: TAtlasChoiceBox;
    FVcsBranchGitUncommitted: TAtlasChoiceBox;
    procedure AddVcsExternalsSection;
    procedure AddVcsGitSection;
    procedure VcsExternalsRulesChange(Sender: TObject);
  public
    procedure Build; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    property VcsBranchSvnSource: TAtlasChoiceBox read FVcsBranchSvnSource;
    property VcsBranchSvnAfter: TAtlasChoiceBox read FVcsBranchSvnAfter;
    property VcsExternalsOnBranch: TAtlasChoiceBox read FVcsExternalsOnBranch;
    property VcsExternalsSuggest: TAtlasChoiceBox read FVcsExternalsSuggest;
    property VcsExternalsRules: TMemo read FVcsExternalsRules;
    property VcsExternalsRulesError: TLabel read FVcsExternalsRulesError;
    property VcsExternalsUpdate: TAtlasChoiceBox read FVcsExternalsUpdate;
    property VcsBranchGitBase: TAtlasChoiceBox read FVcsBranchGitBase;
    property VcsBranchGitPush: TAtlasChoiceBox read FVcsBranchGitPush;
    property VcsBranchGitUncommitted: TAtlasChoiceBox read FVcsBranchGitUncommitted;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.ExternalRules,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Shell.Texts,
  Atlas.IDE.VersionControl.Branching.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  /// <summary>Breite der Auswahllisten für SVN und Externals bzw. für Git (längere Einträge).</summary>
  cSvnChoiceWidth = 260;
  cGitChoiceWidth = 320;
  /// <summary>Regeln für Externals: Höhe der Überschrift, des Eingabefelds und des Fehlerhinweises darunter.</summary>
  cRulesCaptionHeight = 20;
  cRulesHeight = 84;
  cRulesErrorHeight = 20;

{ TAtlasSettingsVcsBranchPart }

procedure TAtlasSettingsVcsBranchPart.Build;
begin
  // Unterpunkt „Branches“ (#1288, x-node vcs.branches): Dialog „Branch anlegen“ vor „Beginnen“.
  AddTitle(TAtlasVcsShellTextId.SettingsVcsBranchTitle);
  Host.AddSwitch('vcs.branch.confirm', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchConfirm));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchHint));
  // Gruppe „SVN“ (#1290): Vorgaben für Ort, Quelle, Danach und Nachricht im Dialog „Branch anlegen“.
  AddTitle(TAtlasVcsShellTextId.SettingsVcsBranchSvnTitle);
  Host.AddText('vcs.branch.svn.location', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchSvnLocation));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchSvnLocationHint));
  FVcsBranchSvnSource := AddChoice('vcs.branch.svn.source', TAtlasVcsShellTextId.SettingsVcsBranchSvnSource,
    [TAtlasVcsShellTextId.SettingsVcsBranchSvnSourceHead, TAtlasVcsShellTextId.SettingsVcsBranchSvnSourceWorkingCopy],
    TArray<string>.Create('head', 'workingCopy'));
  FVcsBranchSvnSource.Width := FVcsBranchSvnSource.ScaleValue(cSvnChoiceWidth);
  FVcsBranchSvnAfter := Host.AddChoice('vcs.branch.svn.after',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchSvnAfter),
    TArray<string>.Create(TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchAfterSwitch),
      TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchAfterCheckout),
      TAtlasVcsBranchingTexts.Text(TAtlasVcsBranchingTextId.VcsBranchAfterNone)),
    TArray<string>.Create('switch', 'checkout', 'none')) as TAtlasChoiceBox;
  FVcsBranchSvnAfter.Width := FVcsBranchSvnAfter.ScaleValue(cSvnChoiceWidth);
  Host.AddText('vcs.branch.svn.checkoutFolder', TAtlasVcsShellTexts.Text(
    TAtlasVcsShellTextId.SettingsVcsBranchSvnFolder));
  Host.AddText('vcs.branch.svn.message', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchSvnMessage));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchSvnMessageHint));
  AddVcsExternalsSection;
  AddVcsGitSection;
end;

procedure TAtlasSettingsVcsBranchPart.Load(const AValues: IAtlasSettingsValues);
begin
  if FVcsExternalsRules = nil then
  begin
    Exit;
  end;
  FVcsExternalsRules.Text :=
    TAtlasVcsExternalRules.RulesText(TAtlasVcsExternalRules.RulesOf(AValues.ReadString(cRulesKey)));
end;

procedure TAtlasSettingsVcsBranchPart.Save(const AValues: IAtlasSettingsValues);
var
  mRules: TArray<TAtlasVcsExternalRule>;
  mInvalid: string;
begin
  // Mit ungültiger Zeile bleiben die bisherigen Regeln (Hinweis unter dem Feld).
  if (FVcsExternalsRules <> nil) and TAtlasVcsExternalRules.RulesOfText(FVcsExternalsRules.Text, mRules,
    mInvalid) then
  begin
    AValues.WriteString(cRulesKey, TAtlasVcsExternalRules.RulesJson(mRules));
  end;
end;

procedure TAtlasSettingsVcsBranchPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    FVcsBranchSvnSource := nil;
    FVcsBranchSvnAfter := nil;
    FVcsExternalsOnBranch := nil;
    FVcsExternalsSuggest := nil;
    FVcsExternalsRules := nil;
    FVcsExternalsRulesError := nil;
    FVcsExternalsUpdate := nil;
    FVcsBranchGitBase := nil;
    FVcsBranchGitPush := nil;
    FVcsBranchGitUncommitted := nil;
  end;
end;

procedure TAtlasSettingsVcsBranchPart.AddVcsExternalsSection;
var
  mPanel: TWinControl;
  mCaption: TLabel;
begin
  // Unterpunkt „Externals“ (#1291, x-node vcs.externals): Vorgaben je External im Dialog „Branch anlegen“.
  AddTitle(TAtlasVcsShellTextId.SettingsVcsExternalsTitle);
  FVcsExternalsOnBranch := AddChoice('vcs.externals.onBranch', TAtlasVcsShellTextId.SettingsVcsExternalsOnBranch,
    [TAtlasVcsShellTextId.SettingsVcsExternalsOnBranchPin, TAtlasVcsShellTextId.SettingsVcsExternalsOnBranchKeep,
    TAtlasVcsShellTextId.SettingsVcsExternalsOnBranchAsk], TArray<string>.Create('pin', 'keep', 'ask'));
  FVcsExternalsOnBranch.Width := FVcsExternalsOnBranch.ScaleValue(cSvnChoiceWidth);
  FVcsExternalsSuggest := AddChoice('vcs.externals.suggestBranch', TAtlasVcsShellTextId.SettingsVcsExternalsSuggest,
    [TAtlasVcsShellTextId.SettingsVcsExternalsSuggestModified, TAtlasVcsShellTextId.SettingsVcsExternalsSuggestNever,
    TAtlasVcsShellTextId.SettingsVcsExternalsSuggestAlways], TArray<string>.Create('modified', 'never', 'always'));
  FVcsExternalsSuggest.Width := FVcsExternalsSuggest.ScaleValue(cSvnChoiceWidth);
  mPanel := AddPanel(cRulesCaptionHeight, [cRulesKey]);
  mCaption := TLabel.Create(FPage);
  mCaption.Parent := mPanel;
  mCaption.Caption := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsExternalsRules);
  mCaption.Left := 0;
  mCaption.Top := mCaption.ScaleValue(cCheckTop);
  mPanel := AddPanel(cRulesHeight, [cRulesKey]);
  FVcsExternalsRules := TMemo.Create(FPage);
  FVcsExternalsRules.Parent := mPanel;
  TAtlasControlScaling.Place(FVcsExternalsRules, 0, 1, cRulesWidth, cRulesHeight);
  FVcsExternalsRules.Anchors := [akLeft, akTop, akRight];
  FVcsExternalsRules.ScrollBars := ssVertical;
  FVcsExternalsRules.WordWrap := False;
  FVcsExternalsRules.OnChange := VcsExternalsRulesChange;
  FVcsExternalsRulesError := AddWrappedLabel(cRulesErrorHeight, '');
  FVcsExternalsRulesError.Font.Color := clRed;
  Attach(FVcsExternalsRulesError.Parent, mPanel);
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsExternalsRulesHint));
  // Arbeitskopien der Gruppe und Aktualisieren (#1292).
  Host.AddSwitch('vcs.externals.show', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsExternalsShow));
  FVcsExternalsUpdate := AddChoice('vcs.externals.update', TAtlasVcsShellTextId.SettingsVcsExternalsUpdate,
    [TAtlasVcsShellTextId.SettingsVcsExternalsUpdateWith, TAtlasVcsShellTextId.SettingsVcsExternalsUpdateWithout,
    TAtlasVcsShellTextId.SettingsVcsExternalsUpdateAsk], TArray<string>.Create('with', 'without', 'ask'));
  FVcsExternalsUpdate.Width := FVcsExternalsUpdate.ScaleValue(cSvnChoiceWidth);
end;

procedure TAtlasSettingsVcsBranchPart.AddVcsGitSection;
begin
  // Gruppe „Git“ (#1289): Vorgaben im Dialog und für „Beginnen“ ohne Dialog; Reihenfolge wie die Werte.
  AddTitle(TAtlasVcsShellTextId.SettingsVcsBranchGitTitle);
  FVcsBranchGitBase := AddChoice('vcs.branch.git.base', TAtlasVcsShellTextId.SettingsVcsBranchGitBase,
    [TAtlasVcsShellTextId.SettingsVcsBranchGitBaseRemote, TAtlasVcsShellTextId.SettingsVcsBranchGitBaseLocal,
    TAtlasVcsShellTextId.SettingsVcsBranchGitBaseCurrent], TArray<string>.Create('remote', 'local', 'current'));
  FVcsBranchGitBase.Width := FVcsBranchGitBase.ScaleValue(cGitChoiceWidth);
  FVcsBranchGitPush := AddChoice('vcs.branch.git.push', TAtlasVcsShellTextId.SettingsVcsBranchGitPush,
    [TAtlasVcsShellTextId.SettingsVcsBranchGitPushLater, TAtlasVcsShellTextId.SettingsVcsBranchGitPushNow],
    TArray<string>.Create('later', 'now'));
  FVcsBranchGitPush.Width := FVcsBranchGitPush.ScaleValue(cGitChoiceWidth);
  FVcsBranchGitUncommitted := AddChoice('vcs.branch.git.uncommitted',
    TAtlasVcsShellTextId.SettingsVcsBranchGitUncommitted,
    [TAtlasVcsShellTextId.SettingsVcsBranchGitCarry, TAtlasVcsShellTextId.SettingsVcsBranchGitStash,
    TAtlasVcsShellTextId.SettingsVcsBranchGitAsk], TArray<string>.Create('carry', 'stash', 'ask'));
  FVcsBranchGitUncommitted.Width := FVcsBranchGitUncommitted.ScaleValue(cGitChoiceWidth);
  Host.AddSwitch('vcs.branch.git.worktree', TAtlasVcsShellTexts.Text(
    TAtlasVcsShellTextId.SettingsVcsBranchGitWorktree));
  Host.AddText('vcs.branch.git.worktreeFolder', TAtlasVcsShellTexts.Text(
    TAtlasVcsShellTextId.SettingsVcsBranchGitWorktreeFolder));
  AddNote(cLongNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsBranchGitHint));
end;

procedure TAtlasSettingsVcsBranchPart.VcsExternalsRulesChange(Sender: TObject);
var
  mRules: TArray<TAtlasVcsExternalRule>;
  mInvalid: string;
begin
  if FVcsExternalsRulesError = nil then
  begin
    Exit;
  end;
  // Ungültige Zeile: Hinweis; gespeichert bleiben dann die bisherigen Regeln (Save).
  if TAtlasVcsExternalRules.RulesOfText(FVcsExternalsRules.Text, mRules, mInvalid) then
  begin
    FVcsExternalsRulesError.Caption := '';
  end
  else
  begin
    FVcsExternalsRulesError.Caption :=
      TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.SettingsVcsExternalsRulesInvalid, [mInvalid]);
  end;
  FPage.RefreshMarks;
end;

end.
