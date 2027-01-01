/// <summary>Teil „Zeitlimit und aktuelles Projekt“ der Seite Versionsverwaltung, abgefragt erst beim Zeigen.</summary>
/// <remarks>
/// Versionsverwaltung: Zeitlimit (vcs.timeoutSeconds), Schalter vcs.structureView (#3954) und aktuelles Projekt
/// (#1285). Das Projekt wird erst abgefragt, wenn sein Reiter gewählt und die Zeile sichtbar ist (einmal je
/// Öffnen; ein Zeitgeber fragt CheckShown): Jeder Knoten des Optionsdialogs baut die ganze Seite, ein Prozess soll nur
/// für die gezeigte starten.</remarks>
unit Atlas.IDE.VersionControl.Settings.Hosting.Project;

interface

uses
  System.SysUtils,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Settings.Hosting.Part;

type
  /// <summary>Versionsverwaltung: aktuelles Projekt, beim ersten Zeigen des Reiters einmal im Hintergrund abgefragt
  /// (#1285).</summary>
  TAtlasSettingsVcsProjectPart = class(TAtlasVcsSettingsPart)
  private
    FVcsProjectInfo: TLabel;
    FWatch: TTimer;
    /// <summary>„Aktuelles Projekt“ wurde schon abgefragt (einmal je Öffnen der Seite).</summary>
    FVcsProjectAsked: Boolean;
    FOnVcsProject: TProc;
    /// <summary>Art der Arbeitskopie aus der letzten Abfrage „Aktuelles Projekt“ (für „Aktuelles Projekt
    /// hinzufügen“); None ohne.</summary>
    FVcsDetectedKind: TAtlasVcsKind;
    FVcsDetectedProject: string;
    /// <summary>Takt des Zeitgebers: fragt mit CheckShown und hält an, sobald abgefragt ist.</summary>
    procedure WatchTimer(Sender: TObject);
    /// <summary>Reiter der Zeile gewählt und die Zeile samt Eltern sichtbar?</summary>
    function InfoShown: Boolean;
  public
    procedure Build; override;
    procedure Attached(APage: TAtlasVcsSettingsOwner); override;
    /// <summary>Fragt einmal ab, sobald die Zeile gezeigt wird (sonst nichts); der Zeitgeber ruft es.</summary>
    procedure CheckShown;
    /// <summary>Ergebnis der Abfrage „Aktuelles Projekt“ zeigen.</summary>
    procedure VcsProjectDone(const AState: TAtlasVcsProjectState);
    /// <summary>„Aktuelles Projekt“ jetzt abfragen (sonst beim ersten Zeigen der Seite).</summary>
    procedure RefreshVcsProject;
    /// <summary>Gruppe „Aktuelles Projekt“: Projekt, Art, Wurzel, Branch bzw. SVN-Pfad, Revision, verfolgter
    /// Branch und woher die Art kommt; mehrere Zeilen.</summary>
    class function VcsProjectText(const AState: TAtlasVcsProjectState): string; static;
    /// <summary>„Aktuelles Projekt“ im Hintergrund abfragen; das Ergebnis meldet VcsProjectDone.</summary>
    property OnVcsProject: TProc read FOnVcsProject write FOnVcsProject;
    /// <summary>Mehrzeilige Anzeige „Aktuelles Projekt“.</summary>
    property VcsProjectInfo: TLabel read FVcsProjectInfo;
    /// <summary>Art der Arbeitskopie aus der letzten Abfrage „Aktuelles Projekt“; None ohne.</summary>
    property VcsDetectedKind: TAtlasVcsKind read FVcsDetectedKind;
    /// <summary>Projektdatei aus der letzten Abfrage „Aktuelles Projekt“ ('' ohne), für „Aktuelles Projekt
    /// hinzufügen“.</summary>
    property VcsDetectedProject: string read FVcsDetectedProject;
  end;

implementation

uses
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.VersionControl.Repository.Tools,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.VersionControl.Settings.Hosting.Texts;

const
  /// <summary>Höhe der Angaben zum aktuellen Projekt (bis zu vier Zeilen).</summary>
  cProjectInfoHeight = 70;
  /// <summary>Wie oft (ms) der Teil nachsieht, ob die Zeile „Aktuelles Projekt“ gezeigt wird.</summary>
  cWatchInterval = 250;

/// <summary>Woher die Art der Versionsverwaltung kommt, mit dem Hauptbranch, wenn bekannt.</summary>
function VcsSourceText(const AState: TAtlasVcsProjectState): string;
begin
  case AState.Source of
    TAtlasVcsProviderSource.Project:
      Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsSourceProject, [AState.SourceMatch]);
    TAtlasVcsProviderSource.TeamFile:
      Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsSourceTeamFile);
  else
    Result := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsSourceSetting);
  end;
  if AState.MainBranch <> '' then
  begin
    Result := Result + TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectMainBranch,
      [AState.MainBranch]);
  end;
end;

/// <summary>Zeile zu einem Ergebnis ohne Arbeitskopie (aus, keine, Programm fehlt, Fehler); leer bei Ok.</summary>
function VcsOutcomeText(const AState: TAtlasVcsProjectState; const AName, AKind: string): string;
begin
  case AState.Outcome of
    TAtlasVcsOutcome.Disabled:
      Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectDisabled, [AName]);
    TAtlasVcsOutcome.NoWorkingCopy:
      Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectNoWorkingCopy, [AName]);
    TAtlasVcsOutcome.ToolMissing:
      Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectToolMissing,
        [AName, AKind, TAtlasVcsTools.ProgramName(AState.WorkingCopy.Kind)]);
    TAtlasVcsOutcome.Ok:
      Result := '';
  else
    Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectFailed,
      [AName, AKind, AtlasVcsOutcomeName(AState.Outcome)]);
  end;
end;

/// <summary>Branch oder Pfad mit Revision, dazu der Upstream, wenn bekannt.</summary>
function VcsHeadText(const AState: TAtlasVcsProjectState): string;
begin
  if AState.WorkingCopy.Kind = TAtlasVcsKind.Svn then
  begin
    Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectSvnPath,
      [AState.Head.Branch, AState.Head.ShortRevision(AState.WorkingCopy.Kind)]);
  end
  else if AState.Head.Detached then
  begin
    Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectDetached,
      [AState.Head.ShortRevision(AState.WorkingCopy.Kind)]);
  end
  else
  begin
    Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectBranch,
      [AState.Head.Branch, AState.Head.ShortRevision(AState.WorkingCopy.Kind)]);
  end;
  if AState.Head.Upstream <> '' then
  begin
    Result := Result + TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectUpstream,
      [AState.Head.Upstream]);
  end;
end;

{ TAtlasSettingsVcsProjectPart }

procedure TAtlasSettingsVcsProjectPart.Build;
begin
  Host.AddNumber('vcs.timeoutSeconds', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsTimeout));
  Host.AddSwitch('vcs.structureView', TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsStructureView));
  // Aktuelles Projekt: nur Anzeige, beim ersten Zeigen einmal im Hintergrund abgefragt.
  AddTitle(TAtlasVcsSettingsTextId.SettingsVcsProjectTitle);
  FVcsProjectInfo := AddWrappedLabel(cProjectInfoHeight, TAtlasVcsSettingsTexts.Text(
    TAtlasVcsSettingsTextId.SettingsVcsProjectNone));
  FWatch := TTimer.Create(FPage);
  FWatch.Interval := cWatchInterval;
  FWatch.OnTimer := WatchTimer;
end;

procedure TAtlasSettingsVcsProjectPart.Attached(APage: TAtlasVcsSettingsOwner);
begin
  inherited Attached(APage);
  if APage = nil then
  begin
    // Der Zeitgeber gehört dem Besitzer und geht mit ihm.
    FWatch := nil;
    FVcsProjectInfo := nil;
  end
  else
  begin
    FVcsProjectAsked := False;
  end;
end;

procedure TAtlasSettingsVcsProjectPart.WatchTimer(Sender: TObject);
begin
  CheckShown;
  if FVcsProjectAsked then
  begin
    FWatch.Enabled := False;
  end;
end;

function TAtlasSettingsVcsProjectPart.InfoShown: Boolean;
var
  mControl: TControl;
begin
  Result := False;
  mControl := FVcsProjectInfo;
  while (mControl <> nil) and not (mControl is TTabSheet) do
  begin
    if not mControl.Visible then
    begin
      Exit;
    end;
    mControl := mControl.Parent;
  end;
  Result := (mControl <> nil) and (TTabSheet(mControl).PageControl <> nil) and
    (TTabSheet(mControl).PageControl.ActivePage = mControl);
end;

procedure TAtlasSettingsVcsProjectPart.CheckShown;
begin
  if FVcsProjectAsked or (FVcsProjectInfo = nil) then
  begin
    Exit;
  end;
  if InfoShown then
  begin
    RefreshVcsProject;
  end;
end;

procedure TAtlasSettingsVcsProjectPart.VcsProjectDone(const AState: TAtlasVcsProjectState);
begin
  if FVcsProjectInfo <> nil then
  begin
    FVcsProjectInfo.Caption := VcsProjectText(AState);
  end;
  // Für „Aktuelles Projekt hinzufügen“: die erkannte Art vorbelegen.
  FVcsDetectedProject := AState.ProjectFile;
  FVcsDetectedKind := AState.WorkingCopy.Kind;
end;

procedure TAtlasSettingsVcsProjectPart.RefreshVcsProject;
begin
  FVcsProjectAsked := True;
  if not Assigned(FOnVcsProject) or (FVcsProjectInfo = nil) then
  begin
    Exit;
  end;
  FVcsProjectInfo.Caption := TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectQuerying);
  FOnVcsProject();
end;

class function TAtlasSettingsVcsProjectPart.VcsProjectText(const AState: TAtlasVcsProjectState): string;
var
  mName, mKind, mSource, mProblem: string;
begin
  if AState.ProjectFile = '' then
  begin
    Exit(TAtlasVcsSettingsTexts.Text(TAtlasVcsSettingsTextId.SettingsVcsProjectNone));
  end;
  mName := ExtractFileName(AState.ProjectFile);
  mSource := VcsSourceText(AState);
  mKind := AtlasVcsKindName(AState.WorkingCopy.Kind);
  mProblem := VcsOutcomeText(AState, mName, mKind);
  if mProblem <> '' then
  begin
    Exit(mProblem + sLineBreak + mSource);
  end;
  Result := TAtlasVcsSettingsTexts.Fmt(TAtlasVcsSettingsTextId.SettingsVcsProjectLine, [mName, mKind,
    AState.WorkingCopy.Root]) +
    sLineBreak + VcsHeadText(AState) + sLineBreak + mSource;
end;

end.
