/// <summary>Fenster „Atlas-Formularvergleich“ in der IDE: setzt seine Dienste aus Serverbefehl, Editor, Designer und
/// Versionsverwaltung zusammen.</summary>
/// <remarks>
/// Fenster „Atlas-Formularvergleich“ (#2583) in der IDE: setzt die Dienste des Fensters
/// (Atlas.IDE.VersionControl.FormCompare.Hosting.Service) mit allem zusammen, was nur die IDE kann.
/// - Formular: im Designer sichtbar, sonst die Datei im Editor (.dfm/.fmx oder die Unit dazu).
/// - Aktueller Stand: aus dem Designer, sonst aus dem Editor (.dfm als Text geöffnet), sonst von der Platte; so sieht
///   der Vergleich auch, was noch nicht gespeichert ist.
/// - Fassung und Branches kommen im Hintergrund über IAtlasVcsService (Git und SVN, IAtlasVcsComparison).
/// - Auswahl im Designer über das Modul Designer (IAtlasFormLocate); fehlt es, meldet das Fenster das.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.FormCompare;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet den Formularvergleich mit den Diensten der IDE.</summary>
  TAtlasVcsShellFormCompare = class
  public
    /// <summary>Meldet das Fenster an; AScope bindet die Antworten des Servers an das Modul.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Nimmt die Dienste zurück und gibt das Fenster frei.</summary>
    class procedure Stop; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Gibt es das Fenster gerade (der Teil „Vcs“ läuft)?</summary>
    class function Started: Boolean; static;
    /// <summary>Zeigt das Fenster und vergleicht das aktuelle Formular.</summary>
    class procedure ShowWindow; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Files.TextDiff,
  Atlas.Vcl.Forms.DiffView,
  Atlas.ToolsApi.Designer.View,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.ToolsApi.Forms.FormDesigner,
  Atlas.IDE.VersionControl.FormCompare.Contract,
  Atlas.IDE.VersionControl.FormCompare.Providers.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Providers.Versions,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Service,
  Atlas.IDE.VersionControl.Core.Branches,
  Atlas.IDE.VersionControl.Core.ServerAsk;

var
  GScope: IAtlasModuleScope;
  GVcs: IAtlasVcsService;
  /// <summary>Fenster; nil, solange der Teil steht.</summary>
  GFormCompare: TAtlasIdeFormCompare;

{ Formular im Editor }

/// <summary>Formular im Designer oder zur Datei im Editor; '' ohne.</summary>
function CurrentForm: string;
var
  mEditor: IOTAFormEditor;
  mFile: string;
  mExtension: string;
begin
  mEditor := TAtlasIdeDesignerView.CurrentFormEditor;
  if mEditor <> nil then
  begin
    Exit(mEditor.FileName);
  end;
  mFile := TAtlasEditorBuffer.TopFileName;
  if TAtlasIdeFiles.IsFormFile(mFile) then
  begin
    Exit(mFile);
  end;
  Result := '';
  for mExtension in TArray<string>.Create('.fmx', '.dfm') do
  begin
    if (mFile <> '') and FileExists(ChangeFileExt(mFile, mExtension)) then
    begin
      Result := ChangeFileExt(mFile, mExtension);
    end;
  end;
end;

/// <summary>Aktueller Stand von AFormFile: geändertes Formular im Designer (so, wie die IDE es speichern würde),
/// Editor oder Platte; leer, wenn es die Datei nicht gibt.</summary>
function CurrentContent(AFormFile: string): TBytes;
var
  mText: string;
begin
  if TAtlasIdeForms.UnsavedContent(AFormFile, Result) then
  begin
    Exit;
  end;
  if (TAtlasIdeFiles.BufferOf(AFormFile) <> nil) and TAtlasIdeFiles.SourceText(AFormFile, mText) then
  begin
    // Mit BOM, damit der Server Umlaute nicht in der ANSI-Codepage liest.
    Result := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(mText);
  end
  else if not TAtlasTextFile.TryReadAllBytes(AFormFile, Result) then
  begin
    Result := nil;
  end;
end;

{ Versionsverwaltung }

function LoadVersion(const AFormFile: string; const ABase: TAtlasVcsBase; const ADone: TAtlasFormVersionDone): Boolean;
var
  mFormFile: string;
  mBase: TAtlasVcsBase;
  mDone: TAtlasFormVersionDone;
  mVcs: IAtlasVersionControl;
  mVersions: IAtlasFormVersions;
  mVersion: TAtlasFormVersion;
begin
  mVersions := TAtlasFormVersions.Create;
  mFormFile := AFormFile;
  mBase := ABase;
  mDone := ADone;
  mVcs := GVcs.ForFolder(ExtractFileDir(AFormFile), 0);
  mVersion := Default(TAtlasFormVersion);
  Result := GVcs.Run(
    procedure
    begin
      mVersion := mVersions.Read(mVcs, mFormFile, mBase);
    end,
    procedure
    begin
      mDone(mVersion);
    end);
end;

function LoadBranches(const AFormFile: string; const ADone: TProc<TArray<string>>): Boolean;
begin
  Result := TAtlasVcsBranchNames.Load(GVcs, ExtractFileDir(AFormFile), ADone);
end;

{ Server, Designer und Textvergleich }

/// <summary>Nebenläufig zu anderen Befehlen; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasVcsServerAsk.Run(GScope, TAtlasFeature.Files, ACommand, AArgumentsJson, ATimeoutMs, ADone);
end;

/// <summary>Zeigt die Komponente über das Modul Designer; jedes Mal gefragt, Module kommen und gehen (Regel 2).
/// </summary>
function SelectComponent(const AFormFile, AComponent, AProperty: string): Boolean;
var
  mLocate: IAtlasFormLocate;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasFormLocate, mLocate) and
    mLocate.ShowFormHit(AFormFile, AComponent, AProperty);
end;

procedure CompareText(const ATitle, AOldText, ANewText: string);
begin
  TAtlasUndoDiffView.Execute(ATitle, TAtlasTextDiff.Blocks(AOldText, ANewText));
end;

{ TAtlasVcsShellFormCompare }

class procedure TAtlasVcsShellFormCompare.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasFormCompareServices;
begin
  GScope := AScope;
  GVcs := AVcs;
  mServices := Default(TAtlasFormCompareServices);
  mServices.Comparison := TAtlasFormComparison.Create;
  mServices.Run := RunCommand;
  mServices.CurrentForm := CurrentForm;
  mServices.CurrentContent := CurrentContent;
  mServices.LoadVersion := LoadVersion;
  mServices.LoadBranches := LoadBranches;
  mServices.SelectComponent := SelectComponent;
  mServices.CompareText := CompareText;
  GFormCompare := TAtlasIdeFormCompare.Create(mServices);
end;

class procedure TAtlasVcsShellFormCompare.Stop;
begin
  FreeAndNil(GFormCompare);
  GVcs := nil;
  GScope := nil;
end;

class procedure TAtlasVcsShellFormCompare.ThemeChanged;
begin
  if GFormCompare <> nil then
  begin
    GFormCompare.ApplyTheme;
  end;
end;

class function TAtlasVcsShellFormCompare.Started: Boolean;
begin
  Result := GFormCompare <> nil;
end;

class procedure TAtlasVcsShellFormCompare.ShowWindow;
begin
  if GFormCompare <> nil then
  begin
    GFormCompare.Show;
  end;
end;

end.
