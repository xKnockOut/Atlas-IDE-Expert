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
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Änderungsmarken mit ihrer Vergleichsbasis.</summary>
  TAtlasVcsShellLineComparison = class
  public
    /// <summary>Startet Marken und Befehl über den Dienst AVcs, mit den Haken, die der Tracker schon abgelegt hat,
    /// und meldet die Marken über AScope an; AMessage schreibt eine Zeile in die Meldungsansicht.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService;
      const AMessage: TProc<string>); static;
    /// <summary>Meldet die Marken bei Base ab und hält beides an.</summary>
    class procedure Stop; static;
    /// <summary>Die Einstellungen der Marken haben sich geändert.</summary>
    class procedure ApplySettings; static;
    /// <summary>Das Thema der IDE hat gewechselt.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Core.LineChanges,
  Atlas.IDE.Base.Core.Settings,
  Atlas.IDE.VersionControl.LineChanges.Contract,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Providers.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BaseCommand,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Services,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Markers,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Marks,
  Atlas.IDE.VersionControl.Core.Branches,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Ide,
  Atlas.IDE.VersionControl.Adapters.LineChanges,
  Atlas.IDE.VersionControl.Shell.UnitCompare;

var
  /// <summary>Anmeldung der Marken bei Base.</summary>
  GMarks: IAtlasRegistration;

function StoreFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'compare-base.json');
end;

function DefaultBase: string;
begin
  Result := TAtlasIdeSettings.Current.GitGutterBase;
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
  mSources.GroupKey := TAtlasVcsShellIde.GroupKey;
  mSources.DefaultBase := DefaultBase;
  mSources.MainBranch :=
    function: string
    begin
      Result := TAtlasVcsShellIde.MainBranch(mVcs);
    end;
  mSources.FileName := StoreFile;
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
      Result := TAtlasVcsBranchNames.Load(mVcs, CurrentFolder, ADone);
    end;
  Result.Changed :=
    procedure
    begin
      TAtlasIdeLineChanges.BaseChanged;
    end;
end;

{ TAtlasVcsShellLineComparison }

class procedure TAtlasVcsShellLineComparison.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService;
  const AMessage: TProc<string>);
var
  mComparison: IAtlasLineComparison;
  mServices: TAtlasLineChangesServices;
begin
  mComparison := NewComparison(AVcs);
  mServices := TAtlasVcsFeatureServices.LineChanges(AVcs, mComparison, AMessage);
  mServices.UnitCompare := TAtlasVcsShellUnitCompare.ForLines;
  TAtlasIdeLineChanges.Install(mServices);
  TAtlasIdeLineChanges.SetBlameHooks(TAtlasLineChangeMarks.BlameHooks);
  GMarks := TAtlasLineChangeMarks.Provide(AScope,
    TAtlasLineChangesAdapter.Create(TAtlasLineMarks.Create as IAtlasLineMarks) as IAtlasLineChanges);
  TAtlasIdeLineBase.Install(BaseServices(AVcs, mComparison));
end;

class procedure TAtlasVcsShellLineComparison.Stop;
begin
  if GMarks <> nil then
  begin
    GMarks.Revoke;
    GMarks := nil;
  end;
  TAtlasIdeLineBase.Uninstall;
  TAtlasIdeLineChanges.Uninstall;
end;

class procedure TAtlasVcsShellLineComparison.ApplySettings;
begin
  TAtlasIdeLineChanges.ApplySettings;
end;

class procedure TAtlasVcsShellLineComparison.ThemeChanged;
begin
  TAtlasIdeLineChanges.ThemeChanged;
end;

end.
