/// <summary>Betrachter „Atlas (Struktur)“ in der IDE: meldet ihn an und setzt seine Dienste aus Serverbefehl, Editor
/// und Versionsverwaltung zusammen.</summary>
/// <remarks>
/// Betrachter „Atlas (Struktur)“ (#3954) in der IDE: meldet ihn beim Verlauf der IDE an
/// (IOTACustomDifferenceManager) und setzt die Dienste des Fensters
/// (Atlas.IDE.VersionControl.StructureView.Hosting.Service) zusammen.
/// - Die Anmeldung gehört dem Scope des Moduls (Regel 4); abgeschaltet mit vcs.structureView oder beim Entladen
///   verschwindet der Betrachter aus der Auswahl der IDE.
/// - Die IDE wartet nicht: Ihr Aufruf übernimmt nur beide Texte, alles Weitere läuft im Hintergrund.
/// - Andere Units derselben Änderung kommen über IAtlasVcsService
///   (Atlas.IDE.VersionControl.StructureView.Providers.Units).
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
    /// <summary>Soll es den Betrachter in der Stufe ALevel geben (normaler Betrieb, vcs.structureView an)?</summary>
    class function Wanted(ALevel: TAtlasSafeLevel): Boolean; static;
    /// <summary>Ist der Betrachter angemeldet?</summary>
    class function Started: Boolean; static;
    /// <summary>Meldet Fenster und Betrachter an; AScope bindet Anmeldung und Antworten an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Meldet den Betrachter ab, nimmt die Dienste zurück und gibt das Fenster frei.</summary>
    class procedure Stop; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Registration.Contract,
  Atlas.ToolsApi.Files.DiffViewer,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.Core.ServerAsk,
  Atlas.IDE.VersionControl.Shell.Ide,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.VersionControl.StructureView.Contract,
  Atlas.IDE.VersionControl.StructureView.Providers.Comparison,
  Atlas.IDE.VersionControl.StructureView.Providers.Units,
  Atlas.IDE.VersionControl.StructureView.Hosting.Texts,
  Atlas.IDE.VersionControl.StructureView.Hosting.Service;

const
  /// <summary>Feste Kennung: Die IDE merkt sich darüber die Wahl des Betrachters.</summary>
  cViewerName = 'Atlas.Structure';

var
  GScope: IAtlasModuleScope;
  GVcs: IAtlasVcsService;
  /// <summary>Fenster; nil, solange der Betrachter nicht angemeldet ist.</summary>
  GStructure: TAtlasIdeStructureView;
  /// <summary>Anmeldung des Betrachters; nil, wenn die IDE keine eigenen kennt.</summary>
  GViewer: IAtlasRegistration;

{ Dienste }

/// <summary>Nebenläufig zu anderen Befehlen; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasVcsServerAsk.Run(GScope, TAtlasFeature.Files, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

function LoadUnits(const AVersions: TAtlasStructureVersions; const ADone: TAtlasStructureUnitsDone): Boolean;
var
  mVersions: TAtlasStructureVersions;
  mDone: TAtlasStructureUnitsDone;
  mVcs: IAtlasVersionControl;
  mReader: IAtlasStructureUnits;
  mUnits: TArray<TAtlasStructureUnit>;
  mText: string;
begin
  mVersions := AVersions;
  mDone := ADone;
  mVcs := GVcs.ForFolder(ExtractFileDir(AVersions.New.FileName), 0);
  mReader := TAtlasStructureUnits.Create;
  mUnits := nil;
  // Der Editor gehört dem Hauptthread: vor dem Hintergrundlauf lesen.
  TAtlasIdeFiles.SourceText(AVersions.New.FileName, mText);
  Result := GVcs.Run(
    procedure
    begin
      mUnits := mReader.Read(mVcs, mVersions, mText);
    end,
    procedure
    begin
      mDone(mUnits);
    end);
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
  if GStructure = nil then
  begin
    Exit;
  end;
  mVersions.Old := SideOf(ALeft);
  mVersions.New := SideOf(ARight);
  GStructure.Show(mVersions);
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

class function TAtlasVcsShellStructureView.Wanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasVersionControlShellSettings.Current.VcsStructureView;
end;

class function TAtlasVcsShellStructureView.Started: Boolean;
begin
  Result := GStructure <> nil;
end;

class procedure TAtlasVcsShellStructureView.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasStructureServices;
begin
  GScope := AScope;
  GVcs := AVcs;
  mServices := Default(TAtlasStructureServices);
  mServices.Comparison := TAtlasStructureComparison.Create;
  mServices.Run := RunCommand;
  mServices.LoadUnits := LoadUnits;
  mServices.ShowPlace := TAtlasVcsShellIde.ShowPlace;
  mServices.CompareText := TAtlasVcsShellIde.CompareText;
  GStructure := TAtlasIdeStructureView.Create(mServices);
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
  FreeAndNil(GStructure);
  GVcs := nil;
  GScope := nil;
end;

class procedure TAtlasVcsShellStructureView.ThemeChanged;
begin
  if GStructure <> nil then
  begin
    GStructure.ApplyTheme;
  end;
end;

end.
