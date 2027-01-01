/// <summary>Index-, Code- und Bearbeitungswerkzeuge und Pfadregeln über dem Arbeitsbereich des Hosts.</summary>
/// <remarks>
/// Verbindet die Werkzeuge mit IMcpWorkspace: Einstellungen, Dateien, Nachladen und Symbole je Datei gelten beim
/// Aufruf. Jeder Rückruf entsteht in eigener Routine, damit die anonymen Methoden nur ihre Parameter
/// einfangen.</remarks>
unit Mcp.Internals.WorkspaceTools;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Host,
  Mcp.Contract.Workspace,
  Mcp.Internals.CodeTools,
  Mcp.Internals.EditTools,
  Mcp.Internals.IndexTools,
  Mcp.Internals.Paths;

type
  /// <summary>Werkzeuge über einem Arbeitsbereich; Free gibt sie frei.</summary>
  TMcpWorkspaceTools = record
    Index: TMcpIndexTools;
    Code: TMcpCodeTools;
    /// <summary>Pfadregeln (#99): Arbeitsordner und Include-Pfade, Verknüpfungen aufgelöst.</summary>
    Guard: TMcpPathGuard;
    Edit: TMcpEditTools;
    /// <summary>Werkzeuge über dem Arbeitsbereich von AHost.</summary>
    class function Create(const AHost: TMcpHost): TMcpWorkspaceTools; static;
    /// <summary>Gibt die Werkzeuge frei.</summary>
    procedure Free;
    /// <summary>Nur die Codewerkzeuge über AWorkspace mit dem Ordner ARoot; gehören dem Aufrufer.</summary>
    class function NewCode(const AWorkspace: IMcpWorkspace; const ARoot: string): TMcpCodeTools; static;
    /// <summary>Einstellungen des Hauptprojekts von AWorkspace, beim Aufruf gelesen.</summary>
    class function SettingsOf(const AWorkspace: IMcpWorkspace): TFunc<TServerSettings>; static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Semantics.Hints.Settings,
  Atlas.Common.Semantics.Rationale,
  Atlas.Common.Semantics.References,
  Atlas.Common.Testing.ImpactOptions,
  Atlas.Common.Semantics.References.Settings,
  Mcp.Internals.SourceFiles,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.IdeConnection,
  Atlas.Common.Documents.Contract;

function AllFilesOf(const AWorkspace: IMcpWorkspace): TReferenceFilesProvider;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function: TArray<string>
    begin
      Result := mWorkspace.AllFiles;
    end;
end;

/// <summary>Treffersicherheit wie im Editor (#1119).</summary>
function ReferenceSettingsOf(const AWorkspace: IMcpWorkspace): TReferenceSettingsProvider;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function(const AUri: string): TReferenceSettings
    begin
      Result := TReferenceSettings.From(mWorkspace.Settings);
    end;
end;

/// <summary>Package einer Unit: .dpk unter ARoot, deren contains sie führt, gelesen über AReadText; '' ohne.
/// </summary>
function PackageOfUnit(const ARoot, AUnitName: string; const AReadText: TDocumentReadText): string;
var
  mDpk, mText: string;
begin
  Result := '';
  for mDpk in TDirectory.GetFiles(ARoot, '*.dpk', TSearchOption.soAllDirectories) do
  begin
    if AReadText(mDpk, mText) and TMcpIndexTools.PackageContains(mText, AUnitName) then
    begin
      Exit(ChangeFileExt(ExtractFileName(mDpk), ''));
    end;
  end;
end;

function NewIndexTools(const AWorkspace: IMcpWorkspace; const ARoot: string): TMcpIndexTools;
var
  mWorkspace: IMcpWorkspace;
  mRoot: string;
begin
  mWorkspace := AWorkspace;
  mRoot := ARoot;
  Result := TMcpIndexTools.Create(AWorkspace.Index, SourceReader(AWorkspace.Encodings));
  // Begründungen (#1123): Einstellungen und ADR-Ordner des Arbeitsbereichs.
  Result.RationaleOptionsFunc :=
    function: TRationaleOptions
    begin
      Result := TRationaleOptions.FromSettings(mWorkspace.Settings, mRoot);
    end;
  // Doku am Rumpf (#2426): hints.xmlDocAtBody des Arbeitsbereichs.
  Result.XmlDocAtBodyFunc :=
    function: Boolean
    begin
      Result := THintSettings.From(mWorkspace.Settings).XmlDocAtBody;
    end;
  // Wirkungen unter Routinen (#3928): hints.effects des Arbeitsbereichs.
  Result.EffectsFunc :=
    function: Boolean
    begin
      Result := THintSettings.From(mWorkspace.Settings).Effects;
    end;
  Result.PackageOf :=
    function(const AUnitName: string): string
    begin
      Result := PackageOfUnit(mRoot, AUnitName, SourceReader(mWorkspace.Encodings));
    end;
end;

function NewGuard(const AHost: TMcpHost): TMcpPathGuard;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AHost.Workspace;
  Result := TMcpPathGuard.Create(AHost.Root,
    function: TArray<string>
    begin
      Result := mWorkspace.IncludePaths;
    end, AHost.Canonicalize);
end;

/// <summary>Schreiben über die IDE, wenn die Datei dort offen ist (#397), sonst auf die Platte.</summary>
function WriteTextOf(const AIde: TMcpIde): TMcpWriteText;
begin
  Result :=
    procedure(const AFileName, AText: string)
    begin
      AIde.WriteSourceText(AFileName, AText);
    end;
end;

/// <summary>Im Editor der IDE ungespeichert geänderte Dateien.</summary>
function DirtyFilesOf(const AIde: TMcpIde): TMcpDirtyFiles;
begin
  Result :=
    function: TArray<string>
    begin
      Result := AIde.EditorDirtyFiles;
    end;
end;

/// <summary>Änderung an einer ungespeicherten Datei in der IDE zurückhalten (#2605).</summary>
function HoldTextOf(const AIde: TMcpIde): TMcpHoldText;
begin
  Result :=
    function(const AFileName, AExpected, AText: string; out AReason: string): TMcpHoldResult
    begin
      Result := AIde.HoldSourceText(AFileName, AExpected, AText, AReason);
    end;
end;

/// <summary>AAudit als Protokoll der Bearbeitungswerkzeuge; nil ohne.</summary>
function AuditOf(const AAudit: TProc<string>): TMcpAudit;
var
  mAudit: TProc<string>;
begin
  Result := nil;
  if not Assigned(AAudit) then
  begin
    Exit;
  end;
  mAudit := AAudit;
  Result :=
    procedure(const AText: string)
    begin
      mAudit(AText);
    end;
end;

function NewEditTools(const AHost: TMcpHost; ACode: TMcpCodeTools): TMcpEditTools;
var
  mIde: TMcpIde;
begin
  mIde := TMcpIde.ForWorkspace(AHost.Adapters.Process, AHost.Workspace);
  Result := TMcpEditTools.Create(AHost.Workspace.Index, SourceReader(AHost.Workspace.Encodings), WriteTextOf(mIde),
    AllFilesOf(AHost.Workspace), AHost.Workspace.UnitLoader());
  Result.DirtyFiles := DirtyFilesOf(mIde);
  // Ungespeicherte Dateien hält die IDE zurück, statt abzulehnen (#2605).
  Result.HoldText := HoldTextOf(mIde);
  Result.Files := TMcpSourceFiles.Operations;
  Result.CheckSource := ACode.CheckSource;
  Result.SettingsFor := ACode.SettingsFor;
  Result.Extract := AHost.Adapters.Extract;
  Result.Formatting := AHost.Adapters.Formatting;
  Result.BulkFix := AHost.Adapters.BulkFix;
  Result.Audit := AuditOf(AHost.Audit);
end;

{ TMcpWorkspaceTools }

class function TMcpWorkspaceTools.Create(const AHost: TMcpHost): TMcpWorkspaceTools;
begin
  Result.Index := NewIndexTools(AHost.Workspace, AHost.Root);
  Result.Code := NewCode(AHost.Workspace, AHost.Root);
  Result.Guard := NewGuard(AHost);
  Result.Edit := NewEditTools(AHost, Result.Code);
end;

procedure TMcpWorkspaceTools.Free;
begin
  Guard.Free;
  Edit.Free;
  Code.Free;
  Index.Free;
end;

class function TMcpWorkspaceTools.SettingsOf(const AWorkspace: IMcpWorkspace): TFunc<TServerSettings>;
var
  mWorkspace: IMcpWorkspace;
begin
  mWorkspace := AWorkspace;
  Result :=
    function: TServerSettings
    begin
      Result := mWorkspace.Settings;
    end;
end;

class function TMcpWorkspaceTools.NewCode(const AWorkspace: IMcpWorkspace; const ARoot: string): TMcpCodeTools;
begin
  Result := TMcpCodeTools.Create(AWorkspace.Index, SourceReader(AWorkspace.Encodings), AllFilesOf(AWorkspace),
    AWorkspace.UnitLoader());
  // Nicht auflösbare Bezeichner mit den Symbolen und Include-Dateien des Projekts (#860).
  Result.CheckSource := CheckSourceOf(AWorkspace);
  Result.SettingsFor := ReferenceSettingsOf(AWorkspace);
  Result.ImpactOptionsFor := TTestImpactOptions.Provider(SettingsOf(AWorkspace), ARoot, AWorkspace.Encodings);
end;

end.
