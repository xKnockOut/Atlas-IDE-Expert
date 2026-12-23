/// <summary>Teil „Versionsverwaltung“ der Seite: Art (vcs.provider) und Links auf Einstellungen anderer
/// Seiten.</summary>
/// <remarks>
/// Bereich „Versionsverwaltung“ (#1285): Art (vcs.provider), Schalter vcs.generatedFiles (#3855) und Links auf die
/// Seiten, die die Anzeige steuern (Editor, Willkommensseite, Issue-Tracker); ein Link erscheint nur, wenn es die
/// Einstellung im Dialog gibt (Host.Shows).</remarks>
unit Atlas.IDE.VersionControl.Shell.SettingsKind;

interface

uses
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Shell.Texts,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.VersionControl.Shell.SettingsPart;

type
  TAtlasSettingsVcsPart = class(TAtlasVcsSettingsPart)
  public const
    /// <summary>Ziele der Links: Rinne im Editor (Base), Einstellungen der Module Willkommensseite und Tracker.
    /// </summary>
    cEditorTarget = 'editor.gitGutter';
    cWelcomeTarget = 'welcomePage.refreshVcs';
    cIssuesTarget = 'issues.branchPattern';
  private
    FVcsProvider: TAtlasChoiceBox;
    FVcsLinkEditor: TButton;
    FVcsLinkWelcome: TButton;
    FVcsLinkIssues: TButton;
    /// <summary>Verweisknopf an ALeft (logische Pixel, 96 dpi).</summary>
    function AddVcsLink(AParent: TWinControl; ALeft: Integer; ACaption: TAtlasVcsShellTextId): TButton;
    /// <summary>Link geklickt (Sender): zeigt die Einstellung im Editor, auf der Willkommensseite bzw. im
    /// Issue-Tracker.</summary>
    procedure VcsLinkClick(Sender: TObject);
  public
    procedure Build; override;
    /// <summary>Links, nachdem die übrigen Teile stehen.</summary>
    procedure Build2;
    procedure WindowReady; override;
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>Name der Art („Automatisch“, „Git“, „SVN“, „Aus“) zu "auto", "git", "svn", "off".</summary>
    class function VcsProviderCaption(const AProvider: string): string; static;
    /// <summary>Auswahl der Art (vcs.provider).</summary>
    property VcsProviderChoice: TAtlasChoiceBox read FVcsProvider;
    /// <summary>Link auf die Einstellung der Rinne im Editor.</summary>
    property VcsLinkEditor: TButton read FVcsLinkEditor;
    /// <summary>Link auf die Einstellung der Willkommensseite.</summary>
    property VcsLinkWelcome: TButton read FVcsLinkWelcome;
    /// <summary>Link auf die Einstellung des Issue-Trackers.</summary>
    property VcsLinkIssues: TButton read FVcsLinkIssues;
  end;

implementation

uses
  System.StrUtils;

const
  /// <summary>Breite der Auswahl der Art.</summary>
  cProviderWidth = 220;
  /// <summary>Breite eines Kästchens der Anzeige und sein Abstand zum nächsten (Breite und Lücke).</summary>
  cLinkWidth = 150;
  cLinkStep = 156;

{ TAtlasSettingsVcsPart }

procedure TAtlasSettingsVcsPart.Build;
begin
  // Art (#571): Reihenfolge wie die Werte von vcs.provider (auto, git, svn, off).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsKindTitle);
  FVcsProvider := AddChoice('vcs.provider', TAtlasVcsShellTextId.SettingsVcsProvider,
    [TAtlasVcsShellTextId.SettingsVcsProviderAuto, TAtlasVcsShellTextId.SettingsVcsProviderGit,
    TAtlasVcsShellTextId.SettingsVcsProviderSvn, TAtlasVcsShellTextId.SettingsVcsProviderOff],
    TArray<string>.Create('auto', 'git', 'svn', 'off'));
  FVcsProvider.Width := FVcsProvider.ScaleValue(cProviderWidth);
  // Vorschlag der Commit-Nachricht (#2587).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsCommitTitle);
  Host.AddSwitch('vcs.commitMessage.fillDialog',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitFillDialog));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitHint));
  // „Änderungen prüfen“ (#2585).
  AddTitle(TAtlasVcsShellTextId.VcsCheckChangesCommand);
  Host.AddSwitch('vcs.checkChanges.beforeCommit',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCheckChangesBeforeCommit));
  Host.AddSwitch('vcs.checkChanges.changedLinesOnly',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCheckChangesChangedLines));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCheckChangesHint));
  // Fenster „Atlas-Commits aufteilen“ (#2589, experimentell).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsCommitSplitTitle);
  Host.AddSwitch('vcs.commitSplit', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitSplit));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCommitSplitHint));
  // Fenster „Atlas-Vergleich“ (#2055).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsCompareTitle);
  Host.AddSwitch('vcs.structuredDiff', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCompare));
  Host.AddSwitch('vcs.structuredDiff.hideMoved',
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCompareHideMoved));
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsCompareHint));
end;

procedure TAtlasSettingsVcsPart.WindowReady;
begin
  // Erst jetzt stehen die Abschnitte aller Module.
  FVcsLinkEditor.Visible := Host.Shows(cEditorTarget);
  FVcsLinkWelcome.Visible := Host.Shows(cWelcomeTarget);
  FVcsLinkIssues.Visible := Host.Shows(cIssuesTarget);
end;

procedure TAtlasSettingsVcsPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    FVcsProvider := nil;
    FVcsLinkEditor := nil;
    FVcsLinkWelcome := nil;
    FVcsLinkIssues := nil;
  end;
end;

function TAtlasSettingsVcsPart.AddVcsLink(
  AParent: TWinControl; ALeft: Integer; ACaption: TAtlasVcsShellTextId): TButton;
begin
  Result := TButton.Create(FPage);
  Result.Parent := AParent;
  Result.Caption := TAtlasVcsShellTexts.Text(ACaption);
  Result.Left := Result.ScaleValue(ALeft);
  Result.Top := Result.ScaleValue(cCheckTop);
  Result.Width := Result.ScaleValue(cLinkWidth);
  Result.OnClick := VcsLinkClick;
end;

procedure TAtlasSettingsVcsPart.VcsLinkClick(Sender: TObject);
begin
  if FPage = nil then
  begin
    Exit;
  end;
  if Sender = FVcsLinkEditor then
  begin
    Host.Reveal(cEditorTarget);
  end
  else if Sender = FVcsLinkWelcome then
  begin
    Host.Reveal(cWelcomeTarget);
  end
  else if Sender = FVcsLinkIssues then
  begin
    Host.Reveal(cIssuesTarget);
  end;
end;

procedure TAtlasSettingsVcsPart.Build2;
var
  mPanel: TWinControl;
begin
  // Seiten, die die Anzeige steuern: Verhalten unter vcs.*, dort nur, ob etwas erscheint (wie #1280).
  AddTitle(TAtlasVcsShellTextId.SettingsVcsLinksTitle);
  AddNote(cNoteHeight, TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsLinksHint));
  mPanel := AddPanel(cButtonRowHeight);
  FVcsLinkEditor := AddVcsLink(mPanel, 0, TAtlasVcsShellTextId.SettingsVcsLinkEditor);
  FVcsLinkWelcome := AddVcsLink(mPanel, cLinkStep, TAtlasVcsShellTextId.SettingsVcsLinkWelcome);
  FVcsLinkIssues := AddVcsLink(mPanel, 2 * cLinkStep, TAtlasVcsShellTextId.SettingsVcsLinkIssues);
  // Leiste über erzeugten Dateien (#3855).
  Host.AddSwitch('vcs.generatedFiles', TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsGeneratedFiles));
end;

class function TAtlasSettingsVcsPart.VcsProviderCaption(const AProvider: string): string;
begin
  case IndexText(AProvider, ['git', 'svn', 'off']) of
    0:
      Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProviderGit);
    1:
      Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProviderSvn);
    2:
      Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProviderOff);
  else
    Result := TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.SettingsVcsProviderAuto);
  end;
end;

end.
