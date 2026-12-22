/// <summary>Betrachter „Atlas (Struktur)“ in der IDE: meldet ihn an und setzt seine Dienste aus Serverbefehl, Editor
/// und Versionsverwaltung zusammen.</summary>
/// <remarks>
/// Betrachter „Atlas (Struktur)“ (#3954) in der IDE: meldet ihn beim Verlauf der IDE an
/// (IOTACustomDifferenceManager) und setzt die Dienste des Fensters
/// (Atlas.IDE.VersionControl.StructureView.Hosting.Service) zusammen.
/// - Die Anmeldung gehört dem Scope des Moduls (Regel 4); abgeschaltet mit vcs.structureView oder beim Entladen
///   verschwindet der Betrachter aus der Auswahl der IDE.
/// - Die IDE wartet nicht: Ihr Aufruf übernimmt nur beide Texte, alles Weitere läuft im Hintergrund.
/// - Andere Units derselben Änderung kommen über IAtlasVcsService (Atlas.IDE.VersionControl.StructureView.Units).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.StructureView;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Meldet den Betrachter „Atlas (Struktur)“ mit den Diensten der IDE an und ab.</summary>
  TAtlasVcsShellStructureView = class
  public
    /// <summary>Meldet Fenster und Betrachter an; AScope bindet Anmeldung und Antworten an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Meldet den Betrachter ab, nimmt die Dienste zurück und gibt das Fenster frei.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextDiff,
  Atlas.Plugin.Registration.Contract,
  Atlas.Vcl.Forms.DiffView,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.DiffViewer,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.VersionControl.StructureView.Contract,
  Atlas.IDE.VersionControl.StructureView.Units,
  Atlas.IDE.VersionControl.StructureView.Hosting.Texts,
  Atlas.IDE.VersionControl.StructureView.Hosting.Service;

const
  /// <summary>Feste Kennung: Die IDE merkt sich darüber die Wahl des Betrachters.</summary>
  cViewerName = 'Atlas.Structure';

var
  GScope: IAtlasModuleScope;
  GVcs: IAtlasVcsService;
  /// <summary>Anmeldung des Betrachters; nil, wenn die IDE keine eigenen kennt.</summary>
  GViewer: IAtlasRegistration;

{ Dienste }

/// <summary>Nebenläufig zu anderen Befehlen; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Files, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

function LoadUnits(const AVersions: TAtlasStructureVersions; const ADone: TAtlasStructureUnitsDone): Boolean;
var
  mVersions: TAtlasStructureVersions;
  mDone: TAtlasStructureUnitsDone;
  mVcs: IAtlasVersionControl;
  mUnits: TArray<TAtlasStructureUnit>;
  mText: string;
begin
  mVersions := AVersions;
  mDone := ADone;
  mVcs := GVcs.ForFolder(ExtractFileDir(AVersions.New.FileName), 0);
  mUnits := nil;
  // Der Editor gehört dem Hauptthread: vor dem Hintergrundlauf lesen.
  TAtlasIdeFiles.SourceText(AVersions.New.FileName, mText);
  Result := GVcs.Run(
    procedure
    begin
      mUnits := TAtlasStructureUnits.Read(mVcs, mVersions, mText);
    end,
    procedure
    begin
      mDone(mUnits);
    end);
end;

function ShowPlace(const AFileName: string; ALine: Integer): Boolean;
begin
  // Der neue Stand kann eine Fassung ohne Datei sein; die IDE legte sonst einen leeren Reiter an.
  Result := FileExists(AFileName) and TAtlasIdeNavigation.ShowFile(AFileName);
  if Result then
  begin
    TAtlasIdeNavigation.GoToPosition(ALine - 1, 0);
  end;
end;

procedure CompareText(const ATitle, AOldText, ANewText: string);
begin
  TAtlasUndoDiffView.Execute(ATitle, TAtlasTextDiff.Blocks(AOldText, ANewText));
end;

{ Betrachter }

/// <summary>Eine Seite der IDE im Vertrag des Fensters.</summary>
function SideOf(const ASide: TAtlasDiffSide): TAtlasStructureSide;
begin
  Result.Caption := ASide.Caption;
  Result.FileName := ASide.FileName;
  Result.Text := ASide.Text;
end;

procedure ShowDifference(const ALeft, ARight: TAtlasDiffSide);
var
  mVersions: TAtlasStructureVersions;
begin
  mVersions.Old := SideOf(ALeft);
  mVersions.New := SideOf(ARight);
  TAtlasIdeStructureView.ShowDifference(mVersions);
end;

procedure RegisterViewer;
var
  mInfo: TAtlasDiffViewerInfo;
begin
  mInfo := Default(TAtlasDiffViewerInfo);
  mInfo.Name := cViewerName;
  mInfo.DisplayName :=
    function: string
    begin
      Result := TAtlasStructureTexts.Text(TAtlasStructureTextId.ViewerName);
    end;
  mInfo.Feature := TAtlasFeature.Files;
  mInfo.Show := ShowDifference;
  GViewer := TAtlasIdeDiffViewer.Register(mInfo);
  if GViewer <> nil then
  begin
    GScope.Own(GViewer);
  end;
end;

{ TAtlasVcsShellStructureView }

class procedure TAtlasVcsShellStructureView.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasStructureServices;
begin
  GScope := AScope;
  GVcs := AVcs;
  mServices := Default(TAtlasStructureServices);
  mServices.Run := RunCommand;
  mServices.LoadUnits := LoadUnits;
  mServices.ShowPlace := ShowPlace;
  mServices.CompareText := CompareText;
  TAtlasIdeStructureView.Install(mServices);
  RegisterViewer;
end;

class procedure TAtlasVcsShellStructureView.Stop;
begin
  // Zuerst den Betrachter: Danach ruft die IDE das Fenster nicht mehr.
  if GViewer <> nil then
  begin
    GViewer.Revoke;
    GViewer := nil;
  end;
  TAtlasIdeStructureView.Uninstall;
  GVcs := nil;
  GScope := nil;
end;

end.
