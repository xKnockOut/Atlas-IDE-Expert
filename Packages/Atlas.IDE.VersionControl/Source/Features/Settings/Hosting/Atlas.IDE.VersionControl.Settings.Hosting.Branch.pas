/// <summary>Teil „Branches“ der Seite Versionsverwaltung: Vorgaben für SVN, Externals und Git (#1288, #1290, #1291,
/// #1292, #1289) und Merge-Risiken prüfen (#3637).</summary>
/// <remarks>
/// Schalter, Texte und Auswahlen sind gebundene Felder der Seite (Werte wie im Schema); die Regeln für Externals
/// (vcs.externals.rules) liest und schreibt der Teil selbst.</remarks>
unit Atlas.IDE.VersionControl.Settings.Hosting.Branch;

interface

uses
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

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
    /// <summary>Unterpunkt „Externals“: Behandlung beim Branch, Vorschlag, Regeln mit Fehlerzeile, Anzeige der
    /// Arbeitskopien und Aktualisieren.</summary>
    procedure AddVcsExternalsSection;
    /// <summary>Gruppe „Git“: Basis, Push und nicht committete Änderungen für den Dialog und „Beginnen“ ohne
    /// Dialog.</summary>
    procedure AddVcsGitSection;
    /// <summary>Regeln geändert: zeigt eine ungültige Zeile unter dem Feld an und frischt die Markierungen der Seite
    /// auf.</summary>
    procedure VcsExternalsRulesChange(Sender: TObject);
  public
    procedure Build; override;
    procedure Load(const AValues: IAtlasSettingsValues); override;
    procedure Save(const AValues: IAtlasSettingsValues); override;
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>Auswahl „Quelle“ für SVN-Branches (vcs.branch.svn.source).</summary>
    property VcsBranchSvnSource: TAtlasChoiceBox read FVcsBranchSvnSource;
    /// <summary>Auswahl „Danach“ für SVN-Branches (vcs.branch.svn.after).</summary>
    property VcsBranchSvnAfter: TAtlasChoiceBox read FVcsBranchSvnAfter;
    /// <summary>Auswahl der Behandlung der Externals beim Branch (vcs.externals.onBranch).</summary>
    property VcsExternalsOnBranch: TAtlasChoiceBox read FVcsExternalsOnBranch;
    /// <summary>Auswahl, wann ein eigener Branch für ein External vorgeschlagen wird
    /// (vcs.externals.suggestBranch).</summary>
    property VcsExternalsSuggest: TAtlasChoiceBox read FVcsExternalsSuggest;
    /// <summary>Feld mit den Regeln für Externals („Quelle = Behandlung“ je Zeile, vcs.externals.rules).</summary>
    property VcsExternalsRules: TMemo read FVcsExternalsRules;
    /// <summary>Hinweis auf eine ungültige Zeile der Regeln; leer, wenn alle gelten.</summary>
    property VcsExternalsRulesError: TLabel read FVcsExternalsRulesError;
    /// <summary>Auswahl „Aktualisieren“ mit oder ohne Externals (vcs.externals.update).</summary>
    property VcsExternalsUpdate: TAtlasChoiceBox read FVcsExternalsUpdate;
    /// <summary>Auswahl der Basis für Git-Branches (vcs.branch.git.base).</summary>
    property VcsBranchGitBase: TAtlasChoiceBox read FVcsBranchGitBase;
    /// <summary>Auswahl, wann ein neuer Git-Branch gepusht wird (vcs.branch.git.push).</summary>
    property VcsBranchGitPush: TAtlasChoiceBox read FVcsBranchGitPush;
    /// <summary>Auswahl für nicht committete Änderungen beim Git-Branch (vcs.branch.git.uncommitted).</summary>
    property VcsBranchGitUncommitted: TAtlasChoiceBox read FVcsBranchGitUncommitted;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.Graphics,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.ExternalRules,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Settings.Hosting.Texts,
  Atlas.Vcl.Theme.Scaling;

const
  /// <summary>Breite der Auswahllisten für SVN und Externals bzw. für Git (längere Einträge).</summary>
  cSvnChoiceWidth = 260;
  cGitChoiceWidth = 320;
  /// <summary>Regeln für Externals: Höhe der Überschrift und des Fehlerhinweises darunter.</summary>
  cRulesCaptionHeight = 20;
  cRulesErrorHeight = 20;

{ TAtlasSettingsVcsBranchPart }

procedure TAtlasSettingsVcsBranchPart.Build;
begin
  // Unterpunkt „Branches“ (#1288, x-node vcs.branches): Dialog „Branch anlegen“ vor „Beginnen“.
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsBranchTitle);
  Host.AddSwitch('vcs.branch.confirm', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchConfirm));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchHint));
  // Branch-Übersicht (#2586): Fenster „Atlas-Branches“.
  Host.AddSwitch('vcs.branches.show', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchesShow));
  // Gruppe „SVN“ (#1290): Vorgaben für Ort, Quelle, Danach und Nachricht im Dialog „Branch anlegen“.
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsBranchSvnTitle);
  Host.AddText('vcs.branch.svn.location',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchSvnLocation));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchSvnLocationHint));
  FVcsBranchSvnSource := AddChoice('vcs.branch.svn.source', TAtlasVcsSettingsTextId.SettingsVcsBranchSvnSource,
    [TAtlasVcsSettingsTextId.SettingsVcsBranchSvnSourceHead,
    TAtlasVcsSettingsTextId.SettingsVcsBranchSvnSourceWorkingCopy],
    TArray<string>.Create('head', 'workingCopy'));
  FVcsBranchSvnSource.Width := FVcsBranchSvnSource.ScaleValue(cSvnChoiceWidth);
  FVcsBranchSvnAfter := Host.AddChoice('vcs.branch.svn.after',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchSvnAfter),
    TArray<string>.Create(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchAfterSwitch),
      TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchAfterCheckout),
      TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchAfterNone)),
    TArray<string>.Create('switch', 'checkout', 'none')) as TAtlasChoiceBox;
  FVcsBranchSvnAfter.Width := FVcsBranchSvnAfter.ScaleValue(cSvnChoiceWidth);
  Host.AddText('vcs.branch.svn.checkoutFolder', TAtlasVcsSettingsTexts.Text(
    TAtlasVcsSettingsTextId.SettingsVcsBranchSvnFolder));
  Host.AddText('vcs.branch.svn.message',
    TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchSvnMessage));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchSvnMessageHint));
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
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsExternalsTitle);
  FVcsExternalsOnBranch := AddChoice('vcs.externals.onBranch', TAtlasVcsSettingsTextId.SettingsVcsExternalsOnBranch,
    [TAtlasVcsSettingsTextId.SettingsVcsExternalsOnBranchPin, TAtlasVcsSettingsTextId.SettingsVcsExternalsOnBranchKeep,
    TAtlasVcsSettingsTextId.SettingsVcsExternalsOnBranchAsk], TArray<string>.Create('pin', 'keep', 'ask'));
  FVcsExternalsOnBranch.Width := FVcsExternalsOnBranch.ScaleValue(cSvnChoiceWidth);
  FVcsExternalsSuggest := AddChoice('vcs.externals.suggestBranch', TAtlasVcsSettingsTextId.SettingsVcsExternalsSuggest,
    [TAtlasVcsSettingsTextId.SettingsVcsExternalsSuggestModified,
    TAtlasVcsSettingsTextId.SettingsVcsExternalsSuggestNever,
    TAtlasVcsSettingsTextId.SettingsVcsExternalsSuggestAlways], TArray<string>.Create('modified', 'never', 'always'));
  FVcsExternalsSuggest.Width := FVcsExternalsSuggest.ScaleValue(cSvnChoiceWidth);
  mPanel := AddPanel(cRulesCaptionHeight, [cRulesKey]);
  mCaption := TLabel.Create(FPage);
  mCaption.Parent := mPanel;
  mCaption.Caption := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsExternalsRules);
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
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsExternalsRulesHint));
  // Arbeitskopien der Gruppe und Aktualisieren (#1292).
  Host.AddSwitch('vcs.externals.show', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsExternalsShow));
  FVcsExternalsUpdate := AddChoice('vcs.externals.update', TAtlasVcsSettingsTextId.SettingsVcsExternalsUpdate,
    [TAtlasVcsSettingsTextId.SettingsVcsExternalsUpdateWith, TAtlasVcsSettingsTextId.SettingsVcsExternalsUpdateWithout,
    TAtlasVcsSettingsTextId.SettingsVcsExternalsUpdateAsk], TArray<string>.Create('with', 'without', 'ask'));
  FVcsExternalsUpdate.Width := FVcsExternalsUpdate.ScaleValue(cSvnChoiceWidth);
end;

procedure TAtlasSettingsVcsBranchPart.AddVcsGitSection;
begin
  // Gruppe „Git“ (#1289): Vorgaben im Dialog und für „Beginnen“ ohne Dialog; Reihenfolge wie die Werte.
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsBranchGitTitle);
  FVcsBranchGitBase := AddChoice('vcs.branch.git.base', TAtlasVcsSettingsTextId.SettingsVcsBranchGitBase,
    [TAtlasVcsSettingsTextId.SettingsVcsBranchGitBaseRemote, TAtlasVcsSettingsTextId.SettingsVcsBranchGitBaseLocal,
    TAtlasVcsSettingsTextId.SettingsVcsBranchGitBaseCurrent], TArray<string>.Create('remote', 'local', 'current'));
  FVcsBranchGitBase.Width := FVcsBranchGitBase.ScaleValue(cGitChoiceWidth);
  FVcsBranchGitPush := AddChoice('vcs.branch.git.push', TAtlasVcsSettingsTextId.SettingsVcsBranchGitPush,
    [TAtlasVcsSettingsTextId.SettingsVcsBranchGitPushLater, TAtlasVcsSettingsTextId.SettingsVcsBranchGitPushNow],
    TArray<string>.Create('later', 'now'));
  FVcsBranchGitPush.Width := FVcsBranchGitPush.ScaleValue(cGitChoiceWidth);
  FVcsBranchGitUncommitted := AddChoice('vcs.branch.git.uncommitted',
    TAtlasVcsSettingsTextId.SettingsVcsBranchGitUncommitted,
    [TAtlasVcsSettingsTextId.SettingsVcsBranchGitCarry, TAtlasVcsSettingsTextId.SettingsVcsBranchGitStash,
    TAtlasVcsSettingsTextId.SettingsVcsBranchGitAsk], TArray<string>.Create('carry', 'stash', 'ask'));
  FVcsBranchGitUncommitted.Width := FVcsBranchGitUncommitted.ScaleValue(cGitChoiceWidth);
  Host.AddSwitch('vcs.branch.git.worktree', TAtlasVcsSettingsTexts.Text(
    TAtlasVcsSettingsTextId.SettingsVcsBranchGitWorktree));
  Host.AddText('vcs.branch.git.worktreeFolder', TAtlasVcsSettingsTexts.Text(
    TAtlasVcsSettingsTextId.SettingsVcsBranchGitWorktreeFolder));
  AddNote(cLongNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsBranchGitHint));
  // Prüfung vor dem Zusammenführen (#3637).
  Host.AddSwitch('vcs.mergeRisks', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsMergeRisks));
  AddNote(cNoteHeight, TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsMergeRisksHint));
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
      TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsExternalsRulesInvalid, [mInvalid]);
  end;
  FPage.RefreshMarks;
end;

end.
