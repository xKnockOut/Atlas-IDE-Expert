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
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Actions;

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
    /// <summary>Gibt es Marken und Vergleichsbasis, und sind sie eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>System der Datei im oberen Editor; None ohne Arbeitskopie oder ohne Marken.</summary>
    class function VcsKind: TAtlasVcsKind; static;
    /// <summary>Hat AFileName Änderungsmarken?</summary>
    class function HasChanges(const AFileName: string): Boolean; static;
    /// <summary>Steht der Cursor in einem geänderten Block?</summary>
    class function CursorOnChange: Boolean; static;
    /// <summary>Klappt den Block an der Cursorzeile auf oder zu.</summary>
    class procedure ToggleInlineDiff; static;
    /// <summary>Führt AAction für den Block an der Cursorzeile aus.</summary>
    class procedure RunAtCursor(AAction: TAtlasLineAction); static;
    /// <summary>Fragt nach einer anderen Vergleichsbasis.</summary>
    class procedure ChooseBase; static;
    /// <summary>Jetzige Vergleichsbasis in Worten; '' ohne Marken.</summary>
    class function BaseText: string; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Plugin.Editor.LineChanges,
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
  Atlas.IDE.VersionControl.Shell.Shelf,
  Atlas.IDE.VersionControl.Adapters.LineChanges,
  Atlas.IDE.VersionControl.Shell.UnitCompare;

var
  /// <summary>Anmeldung der Marken bei Base.</summary>
  GMarks: IAtlasRegistration;
  /// <summary>Marken und Zeilenhistorie; nil, solange der Teil steht.</summary>
  GLineChanges: TAtlasIdeLineChanges;
  /// <summary>Befehl zur Vergleichsbasis; nil, solange der Teil steht.</summary>
  GLineBase: TAtlasIdeLineBase;

function StoreFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'compare-base.json');
end;

function DefaultBase: string;
begin
  Result := TAtlasIdeSettings.Current.GitGutterBase;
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
  Result.Kind := TAtlasVcsShellLineComparison.VcsKind;
  Result.LoadBranches :=
    function(ADone: TProc<TArray<string>>): Boolean
    begin
      Result := TAtlasVcsBranchNames.Load(mVcs, CurrentFolder, ADone);
    end;
  Result.Changed :=
    procedure
    begin
      if GLineChanges <> nil then
      begin
        GLineChanges.BaseChanged;
      end;
    end;
end;

/// <summary>Laufende Marken für die Anmeldung bei Base; nil ohne.</summary>
function Running: TAtlasIdeLineChanges;
begin
  Result := GLineChanges;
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
  mServices.Shelf.Ready := TAtlasVcsShellShelf.Started;
  mServices.Shelf.Take := TAtlasVcsShellShelf.Take;
  mServices.ChooseBase := ChooseBase;
  GLineChanges := TAtlasIdeLineChanges.Create(mServices);
  GLineChanges.SetBlameHooks(TAtlasLineChangeMarks.BlameHooks);
  GMarks := TAtlasLineChangeMarks.Provide(AScope,
    TAtlasLineChangesAdapter.Create(TAtlasLineMarks.Create(Running) as IAtlasLineMarks) as IAtlasLineChanges);
  GLineBase := TAtlasIdeLineBase.Create(BaseServices(AVcs, mComparison));
end;

class procedure TAtlasVcsShellLineComparison.Stop;
begin
  if GMarks <> nil then
  begin
    GMarks.Revoke;
    GMarks := nil;
  end;
  FreeAndNil(GLineBase);
  FreeAndNil(GLineChanges);
end;

class procedure TAtlasVcsShellLineComparison.ApplySettings;
begin
  if GLineChanges <> nil then
  begin
    GLineChanges.ApplySettings;
  end;
end;

class procedure TAtlasVcsShellLineComparison.ThemeChanged;
begin
  if GLineChanges <> nil then
  begin
    GLineChanges.ThemeChanged;
  end;
end;

class function TAtlasVcsShellLineComparison.Enabled: Boolean;
begin
  Result := (GLineBase <> nil) and TAtlasIdeLineChanges.Enabled;
end;

class function TAtlasVcsShellLineComparison.VcsKind: TAtlasVcsKind;
begin
  Result := TAtlasVcsKind.None;
  if GLineChanges <> nil then
  begin
    Result := GLineChanges.VcsKind;
  end;
end;

class function TAtlasVcsShellLineComparison.HasChanges(const AFileName: string): Boolean;
var
  mChanges: TAtlasLineChangeList;
  mLineCount: Integer;
begin
  Result := Enabled and (GLineChanges <> nil) and GLineChanges.Snapshot(AFileName, mChanges, mLineCount) and
    (Length(mChanges) > 0);
end;

class function TAtlasVcsShellLineComparison.CursorOnChange: Boolean;
begin
  Result := (GLineChanges <> nil) and GLineChanges.CursorOnChange;
end;

class procedure TAtlasVcsShellLineComparison.ToggleInlineDiff;
begin
  if GLineChanges <> nil then
  begin
    GLineChanges.InlineDiffAtCursor;
  end;
end;

class procedure TAtlasVcsShellLineComparison.RunAtCursor(AAction: TAtlasLineAction);
begin
  if GLineChanges <> nil then
  begin
    GLineChanges.RunAtCursor(AAction);
  end;
end;

class procedure TAtlasVcsShellLineComparison.ChooseBase;
begin
  if GLineBase <> nil then
  begin
    GLineBase.Choose;
  end;
end;

class function TAtlasVcsShellLineComparison.BaseText: string;
begin
  Result := '';
  if GLineBase <> nil then
  begin
    Result := GLineBase.CurrentText;
  end;
end;

end.
