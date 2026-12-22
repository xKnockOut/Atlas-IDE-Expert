/// <summary>Setzt zusammen, was die Features der Versionsverwaltung von außen bekommen.</summary>
/// <remarks>
/// Modul Versionsverwaltung (#3093): setzt zusammen, was die Features von außen bekommen. Für den Dienst der IDE
/// (TAtlasIdeVcsCore) den Prozessläufer, die Auswahl der Umsetzung für Git und SVN, den Schalter der Teamdatei und das
/// Beobachten der Anmeldekonsole; für Branch anlegen, Arbeitskopien, Änderungsmarken und die Leiste über erzeugten
/// Dateien die Entscheidungen (Providers) und die Dienste von Base (Versionsverwaltung, Editor-Elemente,
/// Code-Änderungen aus der Registry). Nur die
/// Komposition ruft sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.FeatureServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Repository.Service,
  Atlas.IDE.VersionControl.Repository.Hosting.LoginWatch,
  Atlas.IDE.VersionControl.Branching.Contract,
  Atlas.IDE.VersionControl.WorkingCopies.Hosting.Flow,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Data,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Bar;

type
  TAtlasVcsFeatureServices = class
  private class var
    FLogins: TAtlasVcsLoginWatch;
  public
    /// <summary>Prozessläufer, Auswahl der Umsetzung, Teamdatei und Anmeldekonsole für TAtlasIdeVcsCore.</summary>
    class function Backend: TAtlasIdeVcsBackend; static;
    /// <summary>Beobachtete Anmeldekonsolen loslassen (beim Anhalten des Moduls).</summary>
    class procedure ReleaseLogins; static;
    /// <summary>Branch anlegen; ARebuildIndex schickt den Neuaufbau des Index an den Server.</summary>
    class function Branching(const AVcs: IAtlasVcsService;
      const ARebuildIndex: TFunc<Boolean>): TAtlasVcsBranchingServices; static;
    /// <summary>Arbeitskopien: Dienst AVcs und das Zeitlimit aus den Einstellungen (AtLeast).</summary>
    class function WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices; static;
    /// <summary>Textänderungen in Puffer und Dateien (#397) von Base; nil ohne.</summary>
    class function CodeEdits: IAtlasCodeEdits; static;
    /// <summary>Änderungsmarken gegenüber der Vergleichsbasis AComparison, mit der Ablage „Beiseitegelegt“ (#898),
    /// solange sie läuft; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class function LineChanges(const AVcs: IAtlasVcsService; const AComparison: IAtlasLineComparison;
      const AMessage: TProc<string>): TAtlasLineChangesServices; static;
    /// <summary>Leiste über erzeugten Dateien (#3855).</summary>
    class function GeneratedFiles(const AVcs: IAtlasVcsService): TAtlasGeneratedFilesServices; static;
  end;

implementation

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.Composition,
  Atlas.VersionControl.Repository.Providers.ProcessRunner,
  Atlas.IDE.Base.Platform.TeamFile,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.VersionControl.Branching.Providers.Plan,
  Atlas.IDE.VersionControl.LineChanges.Providers.Plan,
  Atlas.IDE.VersionControl.LineChanges.Providers.Staging,
  Atlas.IDE.VersionControl.Shelf.Hosting.Service;

function AtLeast: TFunc<Cardinal, Cardinal>;
begin
  Result :=
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := TAtlasIdeVcsCore.AtLeast(AMinimumMs);
    end;
end;

/// <summary>Erster Beitrag zu AIID in der Registry (Base stellt Elemente und Code-Änderungen ab der
/// Initialisierung bereit); nil ohne.</summary>
function FirstOf(const AIID: TGUID): IInterface;
var
  mItems: TArray<IInterface>;
begin
  Result := nil;
  mItems := AtlasModuleRegistry.FindAll(AIID);
  if Length(mItems) > 0 then
  begin
    Result := mItems[0];
  end;
end;

/// <summary>Einstellung editor.gitStageHunks.</summary>
function StageHunks: Boolean;
begin
  Result := TAtlasIdeSettings.Current.GitStageHunks;
end;

{ TAtlasVcsFeatureServices }

class function TAtlasVcsFeatureServices.Backend: TAtlasIdeVcsBackend;
begin
  Result.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      Result := TAtlasVcsProcessRunner.Create(False, ACancelled);
    end;
  Result.Open :=
    function(const AFolder: string; AProvider: TAtlasVcsProvider; const ARunner: IAtlasVcsRunner;
      ATimeoutMs: Cardinal): IAtlasVersionControl
    begin
      if ATimeoutMs = 0 then
      begin
        Exit(TAtlasVersionControl.Open(AFolder, AProvider, ARunner));
      end;
      Result := TAtlasVersionControl.Open(AFolder, AProvider, ARunner,
        function(AKind: TAtlasVcsKind): string
        begin
          Result := TAtlasVcsTools.Find(AKind);
        end,
        ATimeoutMs);
    end;
  Result.SetToolMissing :=
    procedure(AHandler: TProc<TAtlasVcsKind>)
    begin
      TAtlasVcsNotices.OnToolMissing := AHandler;
    end;
  Result.TeamFileWanted :=
    function: Boolean
    begin
      Result := TAtlasIdeTeamFile.Wanted;
    end;
  Result.WatchLogin :=
    procedure(AProcess: THandle; const AClosed: TProc)
    begin
      if FLogins = nil then
      begin
        FLogins := TAtlasVcsLoginWatch.Create;
      end;
      FLogins.Add(AProcess, AClosed);
    end;
end;

class procedure TAtlasVcsFeatureServices.ReleaseLogins;
begin
  FreeAndNil(FLogins);
end;

class function TAtlasVcsFeatureServices.Branching(const AVcs: IAtlasVcsService;
  const ARebuildIndex: TFunc<Boolean>): TAtlasVcsBranchingServices;
begin
  Result := Default(TAtlasVcsBranchingServices);
  Result.Plan := TAtlasVcsBranchingPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.AtLeast := AtLeast();
  Result.RebuildIndex := ARebuildIndex;
end;

class function TAtlasVcsFeatureServices.WorkingCopies(const AVcs: IAtlasVcsService): TAtlasVcsWorkingCopiesServices;
begin
  Result := Default(TAtlasVcsWorkingCopiesServices);
  Result.Vcs := AVcs;
  Result.AtLeast := AtLeast();
end;

class function TAtlasVcsFeatureServices.CodeEdits: IAtlasCodeEdits;
begin
  Result := FirstOf(IAtlasCodeEdits) as IAtlasCodeEdits;
end;

class function TAtlasVcsFeatureServices.LineChanges(const AVcs: IAtlasVcsService;
  const AComparison: IAtlasLineComparison; const AMessage: TProc<string>): TAtlasLineChangesServices;
begin
  Result := Default(TAtlasLineChangesServices);
  Result.Plan := TAtlasLineChangesPlanProvider.Create;
  Result.Vcs := AVcs;
  Result.Comparison := AComparison;
  Result.Staging := TAtlasLineStagingProvider.Create(StageHunks);
  Result.Elements := FirstOf(IAtlasEditorElements) as IAtlasEditorElements;
  Result.CodeEdits := CodeEdits;
  Result.Shelf.Ready := TAtlasIdeShelf.Installed;
  Result.Shelf.Take := TAtlasIdeShelf.Take;
  Result.Message := AMessage;
end;

class function TAtlasVcsFeatureServices.GeneratedFiles(const AVcs: IAtlasVcsService): TAtlasGeneratedFilesServices;
begin
  Result.Vcs := AVcs;
  Result.CodeEdits := FirstOf(IAtlasCodeEdits) as IAtlasCodeEdits;
end;

end.
