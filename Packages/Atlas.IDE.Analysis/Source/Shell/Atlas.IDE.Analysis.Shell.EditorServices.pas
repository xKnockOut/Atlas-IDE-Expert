/// <summary>Dienste von Base für die Features des Moduls Analyse am Editor, hereingereicht von der
/// Komposition.</summary>
/// <remarks>
/// Dienste von Base für die Features des Moduls Analyse am Editor (#3093): Abruf der Metriken und gezeichnete
/// Elemente für die Code Lens mit Code-Metriken (#66, #1756), Änderungen am Code für die Unit-Beziehungen (#593) und
/// die Dienste des Assistenten „Unit nach Architekturrolle“ (#1821) und des Dialogs „Unit aufteilen“ (#2154). Die
/// Komposition legt die Objekte beim Start an und gibt sie beim Abmelden frei.</remarks>
unit Atlas.IDE.Analysis.Shell.EditorServices;

interface

uses
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Analysis.MetricsLens.Hosting.Lens,
  Atlas.IDE.Analysis.RoleUnit.Hosting.Command,
  Atlas.IDE.Analysis.UnitSplit.Hosting.Service;

/// <summary>Teile der Metrik-Lens: Abruf über Base, Beschriftung aus dem Feature.</summary>
function MetricsLensParts: TAtlasMetricsLensParts;

/// <summary>Änderungen am Code von Base (IAtlasCodeEdits); nil, wenn Base sie nicht anbietet.</summary>
function CodeEdits: IAtlasCodeEdits;

/// <summary>Assistent „Unit nach Architekturrolle“ mit Regeln und Diensten von Base; gehört dem Aufrufer.</summary>
function NewRoleUnit: TAtlasIdeRoleUnit;

/// <summary>Dialog „Unit aufteilen“ (#2154) mit den Diensten von Base; Befehle über AScope. Gehört dem Aufrufer.
/// </summary>
function NewUnitSplit(const AScope: IAtlasModuleScope): TAtlasIdeUnitSplit;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Analysis.UnitSplit.Contract,
  Atlas.IDE.Analysis.UnitSplit.Providers.Protocol,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.ToolsApi.EditorLines.MetricsSource,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Settings.JsonText,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.ToolsApi.Problems.Files,
  Atlas.ToolsApi.Generate.NewFile,
  Atlas.IDE.Analysis.MetricsLens.Providers.Captions,
  Atlas.IDE.Analysis.RoleUnit.Contract,
  Atlas.IDE.Analysis.RoleUnit.Providers.Rules;

const
  /// <summary>Kennung der Metrik-Lens beim Abruf von Base.</summary>
  cMetricsLensClient = 'atlas.analysis.metricsLens';

{ Code Lens mit Code-Metriken (#66, #1756) }

procedure WantMetrics(AShow: Boolean);
begin
  if AShow then
  begin
    TAtlasEditorMetricsSource.Want(cMetricsLensClient, TAtlasMetricsDemand.Paint);
  end
  else
  begin
    TAtlasEditorMetricsSource.Want(cMetricsLensClient, TAtlasMetricsDemand.None);
  end;
end;

function MetricsVersion: Cardinal;
begin
  Result := TAtlasEditorMetricsSource.Version;
end;

function FetchedMetrics(out AFileName: string; out AMetrics: TAtlasFileMetrics): Boolean;
begin
  Result := TAtlasEditorMetricsSource.Fetched(AFileName, AMetrics);
end;

/// <summary>Gezeichnete Elemente von Base (#628); nil, wenn Base sie nicht anbietet.</summary>
function EditorElements: IAtlasEditorElements;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasEditorElements) do
  begin
    Result := mItem as IAtlasEditorElements;
  end;
end;

function MetricsLensParts: TAtlasMetricsLensParts;
begin
  Result := Default(TAtlasMetricsLensParts);
  Result.Want := WantMetrics;
  Result.Version := MetricsVersion;
  Result.Captions := TAtlasMetricsLensCaptions.Create(FetchedMetrics);
  Result.Elements := EditorElements;
end;

{ Unit-Beziehungen (#593) }

function CodeEdits: IAtlasCodeEdits;
var
  mItem: IInterface;
begin
  Result := nil;
  for mItem in AtlasModuleRegistry.FindAll(IAtlasCodeEdits) do
  begin
    Result := mItem as IAtlasCodeEdits;
  end;
end;

{ Unit nach Architekturrolle (#1821) }

/// <summary>JSON-Text von "rules" aus atlas.json des aktiven Projekts; '' ohne.</summary>
function ProjectRules: string;
var
  mRoot: TJSONObject;
  mRules: TJSONValue;
begin
  mRoot := TAtlasJsonText.Parse(TAtlasBaseServices.ProjectSettings.Text);
  try
    mRules := TJsonRead.Value(mRoot, 'rules');
    Result := '';
    if mRules <> nil then
    begin
      Result := mRules.ToJSON;
    end;
  finally
    mRoot.Free;
  end;
end;

function GroupFiles: TArray<string>;
var
  mKey: string;
begin
  Result := TAtlasIdeProblemFiles.GroupFiles(mKey);
end;

procedure HostMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

function CreateUnit(const AFileName, AText: string; out AError: string): Boolean;
begin
  Result := TAtlasIdeNewFile.CreateUnit(AFileName, AText, AError);
end;

function NewRoleUnit: TAtlasIdeRoleUnit;
var
  mRules: IAtlasRoleUnitRules;
  mServices: TAtlasRoleUnitServices;
begin
  mRules := TAtlasRoleUnitRules.Create;
  mServices := Default(TAtlasRoleUnitServices);
  mServices.ProjectRules := ProjectRules;
  mServices.GroupFiles := GroupFiles;
  mServices.Message := HostMessage;
  mServices.CreateUnit := CreateUnit;
  Result := TAtlasIdeRoleUnit.Create(mRules, mServices);
end;

{ Unit aufteilen (#2154) }

/// <summary>Nebenläufig zum einen Hintergrundbefehl, weil der Dialog bei jeder Änderung neu rechnen lässt; startet
/// den Server bei Bedarf.</summary>
function UnitSplitRun(const AScope: IAtlasModuleScope): TAtlasUnitSplitRun;
begin
  Result :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      Result := (TAtlasIdeHost.ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(AScope,
        TAtlasFeature.UnitSplit, ACommand, AArgumentsJson, ATimeoutMs, ADone);
    end;
end;

/// <summary>Datei der Unit im Editor; '' ohne.</summary>
function UnitSplitActiveFile: string;
var
  mView: IOTAEditView;
begin
  Result := '';
  // Nur Units lassen sich aufteilen.
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView <> nil) and (mView.Buffer <> nil) and SameText(ExtractFileExt(mView.Buffer.FileName), '.pas') then
  begin
    Result := mView.Buffer.FileName;
  end;
end;

function NewUnitSplit(const AScope: IAtlasModuleScope): TAtlasIdeUnitSplit;
var
  mServices: TAtlasUnitSplitServices;
begin
  mServices := Default(TAtlasUnitSplitServices);
  mServices.Run := UnitSplitRun(AScope);
  mServices.Protocol := TAtlasUnitSplitProtocol.Create;
  mServices.CodeEdits := CodeEdits;
  mServices.ActiveFile := UnitSplitActiveFile;
  mServices.Message := HostMessage;
  Result := TAtlasIdeUnitSplit.Create(mServices);
end;

end.
