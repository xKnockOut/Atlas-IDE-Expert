/// <summary>Änderungsmarken in der IDE starten und anhalten, mit ihrer Vergleichsbasis (Projektgruppe, Einstellung,
/// Hauptbranch, Ablage, Branches).</summary>
/// <remarks>
/// Änderungsmarken und Zeilenhistorie (#507, #1905) mit wählbarer Vergleichsbasis (#898) in der IDE: startet die Marken
/// und den Befehl „Änderungsmarken vergleichen mit …“, meldet die Marken bei Base an und setzt die Vergleichsbasis
/// (TAtlasLineComparisonProvider) mit allem zusammen, was nur die IDE kann.
/// - Schlüssel der Wahl ist die gespeicherte Projektgruppe, sonst das aktive Projekt.
/// - Die Vorgabe kommt aus editor.gitGutter.base, der Hauptbranch aus .atlas bzw. vcs.projects (#1286).
/// - Die Wahl je Gruppe liegt in %LOCALAPPDATA%\Atlas\compare-base.json. Lässt sich die Datei nicht lesen (gesperrt),
///   gilt die Vorgabe, und Atlas überschreibt sie nicht.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.LineComparison;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Änderungsmarken mit ihrer Vergleichsbasis.</summary>
  TAtlasVcsShellLineComparison = class
  public
    /// <summary>Startet Marken und Befehl über den Dienst AVcs, mit den Haken, die der Tracker schon abgelegt hat;
    /// AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Start(const AVcs: IAtlasVcsService; const AMessage: TProc<string>); static;
    /// <summary>Meldet die Marken bei Base ab und hält beides an.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Files.DataFile,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Providers.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseCommand,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers,
  Atlas.IDE.VersionControl.Shell.Branches,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.LineChanges;

const
  /// <summary>Name der Ablage im Protokoll.</summary>
  cProtocolName = 'Vergleichsbasis'; // german-ok Protokoll

var
  /// <summary>Datei, die sich nicht lesen ließ und deshalb nicht überschrieben wird; '' ohne.</summary>
  GKept: string;

function StoreFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'compare-base.json');
end;

/// <summary>Gespeicherte Projektgruppe des aktiven Projekts, sonst das Projekt; '' ohne.</summary>
function GroupKey: string;
var
  mProject: string;
begin
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  Result := TAtlasIdeFiles.GroupOfProject(mProject);
  if Result = '' then
  begin
    Result := mProject;
  end;
end;

function DefaultBase: string;
begin
  Result := TAtlasIdeSettings.Current.GitGutterBase;
end;

procedure LoadStore(AParse: TAtlasDataParse);
begin
  TAtlasDataFile.LoadInto(StoreFile, cProtocolName, AParse, nil, GKept);
end;

procedure SaveStore(AText: string);
begin
  try
    TAtlasDataFile.WriteUnlessKept(StoreFile, GKept, AText);
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
  end;
end;

function VcsKind: TAtlasVcsKind;
begin
  Result := TAtlasIdeLineChanges.VcsKind;
end;

/// <summary>Ordner der Datei im Editor, ohne Datei der des aktiven Projekts.</summary>
function CurrentFolder: string;
begin
  Result := ExtractFileDir(TAtlasEditorBuffer.TopFileName);
  if Result = '' then
  begin
    Result := ExtractFileDir(TAtlasIdeFiles.ActiveProjectFile);
  end;
end;

/// <summary>Vergleichsbasis der geöffneten Projektgruppe über den Dienst AVcs.</summary>
function NewComparison(const AVcs: IAtlasVcsService): IAtlasLineComparison;
var
  mSources: TAtlasLineComparisonSources;
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  mSources.GroupKey := GroupKey;
  mSources.DefaultBase := DefaultBase;
  mSources.MainBranch :=
    function: string
    var
      mProject: string;
    begin
      mProject := TAtlasIdeFiles.ActiveProjectFile;
      Result := mVcs.MainBranchOf(mProject, TAtlasIdeFiles.GroupOfProject(mProject));
    end;
  mSources.Load := LoadStore;
  mSources.Save := SaveStore;
  Result := TAtlasLineComparisonProvider.Create(mSources);
end;

/// <summary>Dienste des Befehls „Änderungsmarken vergleichen mit …“ zur Basis AComparison.</summary>
function BaseServices(const AVcs: IAtlasVcsService;
  const AComparison: IAtlasLineComparison): TAtlasLineBaseServices;
var
  mVcs: IAtlasVcsService;
begin
  mVcs := AVcs;
  Result := Default(TAtlasLineBaseServices);
  Result.Comparison := AComparison;
  Result.Kind := VcsKind;
  Result.LoadBranches :=
    function(ADone: TProc<TArray<string>>): Boolean
    begin
      Result := TAtlasVcsShellBranches.Load(mVcs, CurrentFolder, ADone);
    end;
  Result.Changed :=
    procedure
    begin
      TAtlasIdeLineChanges.BaseChanged;
    end;
end;

{ TAtlasVcsShellLineComparison }

class procedure TAtlasVcsShellLineComparison.Start(const AVcs: IAtlasVcsService; const AMessage: TProc<string>);
var
  mComparison: IAtlasLineComparison;
begin
  mComparison := NewComparison(AVcs);
  TAtlasIdeLineChanges.Install(TAtlasVcsFeatureServices.LineChanges(AVcs, mComparison, AMessage));
  TAtlasIdeLineChanges.SetBlameHooks(TAtlasLineChangeMarks.BlameHooks);
  TAtlasLineChangeMarks.Bind(TAtlasLineChangesAdapter.Create);
  TAtlasIdeLineBase.Install(BaseServices(AVcs, mComparison));
end;

class procedure TAtlasVcsShellLineComparison.Stop;
begin
  TAtlasLineChangeMarks.Bind(nil);
  TAtlasIdeLineBase.Uninstall;
  TAtlasIdeLineChanges.Uninstall;
end;

end.
