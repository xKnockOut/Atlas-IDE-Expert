/// <summary>Setzt zusammen, was die Commit-Nachricht (#2587) von außen bekommt.</summary>
/// <remarks>
/// Issue des Trackers und KI-Anbieter, solange ihre Module laufen, Commit-Dialog der IDE, Zwischenablage und Dialog zum
/// Verfeinern. Eigene Unit neben Shell.FeatureServices, weil nur dieses Feature Fenster und Zwischenablage braucht. Nur
/// die Komposition ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.CommitMessageServices;

interface

uses
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.Flow;

type
  /// <summary>Dienste für TAtlasIdeCommitMessage.Install.</summary>
  TAtlasCommitMessageParts = class
  public
    /// <summary>Issue des Trackers, KI-Anbieter, Commit-Dialog der IDE und Zwischenablage; AAsk fragt den Server,
    /// gemeldet wird über AVcs.</summary>
    class function Services(const AVcs: IAtlasVcsService;
      const AAsk: TAtlasCommitMessageAsk): TAtlasCommitMessageServices; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Clipbrd,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.ToolsApi.Windows.CommitDialog,
  Atlas.IDE.VersionControl.CommitMessage.Contract,
  Atlas.IDE.VersionControl.CommitMessage.Hosting.RefineDialog,
  Atlas.IDE.VersionControl.CommitMessage.Providers.Plan,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Settings;

/// <summary>Aktives Issue zum Projekt AProject mit Titel und Präfix; leer ohne Tracker oder ohne Issue.</summary>
function CommitIssue(AProject: string): TAtlasCommitIssue;
var
  mSource: IAtlasCommitIssue;
begin
  if not Supports(TAtlasVcsFeatureServices.FirstActive(IAtlasCommitIssue), IAtlasCommitIssue, mSource) or
    not mSource.CommitIssue(AProject, Result) then
  begin
    Result := Default(TAtlasCommitIssue);
  end;
end;

/// <summary>Eingerichteter KI-Anbieter des Moduls KI-Assistenten; nil ohne.</summary>
function AiText: IAtlasAiText;
begin
  if not Supports(TAtlasVcsFeatureServices.FirstActive(IAtlasAiText), IAtlasAiText, Result) or not Result.Ready then
  begin
    Result := nil;
  end;
end;

/// <summary>Commit-Dialog der IDE, Zwischenablage und Dialog zum Verfeinern in AServices eintragen.</summary>
procedure AddCommitWindows(var AServices: TAtlasCommitMessageServices);
var
  mPlan: IAtlasCommitMessagePlan;
begin
  mPlan := AServices.Plan;
  AServices.Front :=
    function: TCustomForm
    begin
      Result := Screen.ActiveForm;
    end;
  AServices.Field :=
    function: TCustomMemo
    begin
      Result := TAtlasCommitDialog.OpenMemo;
    end;
  AServices.Refine :=
    function(const AAi: IAtlasAiText; const ARequest: TAtlasAiTextRequest; out AText: string): Boolean
    begin
      Result := TAtlasCommitRefineDialog.Execute(mPlan, AAi, ARequest, AText);
    end;
  AServices.Copy :=
    procedure(AText: string)
    begin
      Clipboard.AsText := AText;
    end;
end;

{ TAtlasCommitMessageParts }

class function TAtlasCommitMessageParts.Services(const AVcs: IAtlasVcsService;
  const AAsk: TAtlasCommitMessageAsk): TAtlasCommitMessageServices;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  Result := Default(TAtlasCommitMessageServices);
  Result.Plan := TAtlasCommitMessagePlan.Create;
  Result.FillDialog :=
    function: Boolean
    begin
      Result := TAtlasVersionControlShellSettings.Current.VcsCommitMessageFillDialog;
    end;
  Result.ActiveProject :=
    function: string
    begin
      Result := TAtlasVcsFeatureServices.SummaryProject;
    end;
  Result.Issue := CommitIssue;
  Result.Ask := AAsk;
  Result.Ai := AiText;
  Result.Report :=
    procedure(AText: string)
    begin
      mVcs.Report(AText);
    end;
  AddCommitWindows(Result);
end;

end.
