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
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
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
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Base.Platform.FormDesigner,
  Atlas.IDE.VersionControl.FormCompare.Contract,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Service;

var
  GScope: IAtlasModuleScope;
  GVcs: IAtlasVcsService;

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

/// <summary>Inhalt von AFormFile im Stand ABase; läuft im Hintergrund.</summary>
function ReadVersion(const AVcs: IAtlasVersionControl; const AFormFile: string;
  const ABase: TAtlasVcsBase): TAtlasFormVersion;
var
  mComparison: IAtlasVcsComparison;
  mStand: TAtlasVcsBaseStand;
begin
  Result := Default(TAtlasFormVersion);
  Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  if Supports(AVcs, IAtlasVcsComparison, mComparison) then
  begin
    Result.Outcome := mComparison.ResolveBase(ABase, '', mStand);
    if Result.Outcome = TAtlasVcsOutcome.Ok then
    begin
      Result.Outcome := mComparison.ContentAt(AFormFile, mStand, Result.Content);
    end;
  end;
end;

function LoadVersion(const AFormFile: string; const ABase: TAtlasVcsBase; const ADone: TAtlasFormVersionDone): Boolean;
var
  mFormFile: string;
  mBase: TAtlasVcsBase;
  mDone: TAtlasFormVersionDone;
  mVcs: IAtlasVersionControl;
  mVersion: TAtlasFormVersion;
begin
  mFormFile := AFormFile;
  mBase := ABase;
  mDone := ADone;
  mVcs := GVcs.ForFolder(ExtractFileDir(AFormFile), 0);
  mVersion := Default(TAtlasFormVersion);
  Result := GVcs.Run(
    procedure
    begin
      mVersion := ReadVersion(mVcs, mFormFile, mBase);
    end,
    procedure
    begin
      mDone(mVersion);
    end);
end;

/// <summary>Namen aller Branches von AVcs; läuft im Hintergrund.</summary>
function ReadBranches(const AVcs: IAtlasVersionControl): TArray<string>;
var
  mHistory: IAtlasVcsHistory;
  mBranches: TArray<TAtlasVcsRef>;
  mIndex: Integer;
begin
  Result := nil;
  if Supports(AVcs, IAtlasVcsHistory, mHistory) and (mHistory.AllBranches(mBranches) = TAtlasVcsOutcome.Ok) then
  begin
    SetLength(Result, Length(mBranches));
    for mIndex := 0 to High(mBranches) do
    begin
      Result[mIndex] := mBranches[mIndex].Name;
    end;
  end;
end;

function LoadBranches(const AFormFile: string; const ADone: TProc<TArray<string>>): Boolean;
var
  mDone: TProc<TArray<string>>;
  mVcs: IAtlasVersionControl;
  mBranches: TArray<string>;
begin
  mDone := ADone;
  mVcs := GVcs.ForFolder(ExtractFileDir(AFormFile), 0);
  mBranches := nil;
  Result := GVcs.Run(
    procedure
    begin
      mBranches := ReadBranches(mVcs);
    end,
    procedure
    begin
      mDone(mBranches);
    end);
end;

{ Server, Designer und Textvergleich }

/// <summary>Nebenläufig zu anderen Befehlen; startet den Server bei Bedarf.</summary>
function RunCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasIdeHost.ActiveSession <> nil) and
    TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Files, ACommand, AArgumentsJson, ATimeoutMs, ADone);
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

/// <summary>Fassung eines Formulars als Text; binäre Formulare werden umgewandelt.</summary>
function FormText(const AContent: TBytes): string;
const
  /// <summary>Erstes Byte des Ressourcenkopfs, den die IDE vor binäre Formulare schreibt.</summary>
  cResourceMark = $FF;
var
  mInput: TBytesStream;
  mOutput: TStringStream;
begin
  if not TAtlasTextFile.IsBinaryForm(AContent) then
  begin
    Exit(TAtlasTextFile.Decode(AContent).Text);
  end;
  mOutput := nil;
  mInput := TBytesStream.Create(AContent);
  try
    mOutput := TStringStream.Create('', TEncoding.UTF8);
    if AContent[0] = cResourceMark then
    begin
      ObjectResourceToText(mInput, mOutput);
    end
    else
    begin
      ObjectBinaryToText(mInput, mOutput);
    end;
    Result := mOutput.DataString;
  finally
    mOutput.Free;
    mInput.Free;
  end;
end;

procedure CompareText(const ATitle: string; const AOld, ANew: TBytes);
begin
  TAtlasUndoDiffView.Execute(ATitle, TAtlasTextDiff.Blocks(FormText(AOld), FormText(ANew)));
end;

{ TAtlasVcsShellFormCompare }

class procedure TAtlasVcsShellFormCompare.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasFormCompareServices;
begin
  GScope := AScope;
  GVcs := AVcs;
  mServices := Default(TAtlasFormCompareServices);
  mServices.Run := RunCommand;
  mServices.CurrentForm := CurrentForm;
  mServices.CurrentContent := CurrentContent;
  mServices.LoadVersion := LoadVersion;
  mServices.LoadBranches := LoadBranches;
  mServices.SelectComponent := SelectComponent;
  mServices.CompareText := CompareText;
  TAtlasIdeFormCompare.Install(mServices);
end;

class procedure TAtlasVcsShellFormCompare.Stop;
begin
  TAtlasIdeFormCompare.Uninstall;
  GVcs := nil;
  GScope := nil;
end;

end.
