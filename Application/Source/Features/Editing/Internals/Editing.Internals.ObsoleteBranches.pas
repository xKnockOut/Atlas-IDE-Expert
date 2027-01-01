/// <summary>Sammelt veraltete Versionszweige über alle Quelldateien eines Projekts (#574) samt WorkspaceEdit zum
/// Entfernen.</summary>
/// <remarks>
/// Veraltete Versionszweige eines ganzen Projekts (#574), gesammelt über die Quelldateien der .dproj (Hauptdatei und
/// Units mit Pfad). Je Datei die äußersten veralteten Zweige (TVersionBranches.Find ohne die verschachtelten, deren
/// Auflösung der äußere mitmacht) für die Delphi-Versionen ab der ältesten unterstützten (versions.minimum). Gelesen
/// wird über AReadText (offene Puffer des Servers oder die Platte); die Änderungen daraus bilden einen WorkspaceEdit
/// (Editing.Adapters.ObsoleteBranches).</remarks>
unit Editing.Internals.ObsoleteBranches;

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.IncludeFiles,
  Atlas.Common.Pascal.VersionBranches;

type
  /// <summary>Eine Datei mit veralteten Zweigen.</summary>
  TObsoleteFile = record
    FileName: string;
    /// <summary>Äußerste veraltete Zweige in der Reihenfolge ihres Beginns.</summary>
    Branches: TArray<TObsoleteBranch>;
  end;

  /// <summary>Ergebnis über ein Projekt.</summary>
  TObsoleteScan = record
    Project: string;
    /// <summary>Name der ältesten unterstützten Version, z. B. "Delphi 12".</summary>
    Minimum: string;
    /// <summary>Nur Dateien mit mindestens einem veralteten Zweig.</summary>
    Files: TArray<TObsoleteFile>;
    /// <summary>Zahl aller Zweige in Files.</summary>
    function BranchCount: Integer;
  end;

  TObsoleteBranchScan = class
  public
    /// <summary>Durchsucht die Quelldateien der Projektdatei AProjectFile; AMinimum ist versions.minimum ('' =
    /// Delphi 12). AFileExists nil: Dateisystem; AReadText ist Pflicht. EProjectError, wenn die
    /// Projektdatei nicht lesbar oder kein gültiges XML ist.</summary>
    class function Collect(const AProjectFile, AMinimum: string; const AFileExists: TIncludeFileExists;
      const AReadText: TIncludeReadText): TObsoleteScan; static;
  end;

implementation

uses
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.DelphiVersions.Supported,
  Atlas.Common.Projects.ConditionalOverview;

/// <summary>Die äußersten veralteten Zweige in AText; nil ohne.</summary>
function OuterBranches(const AText: string; const AVersions: TArray<Double>): TArray<TObsoleteBranch>;
var
  mBranch: TObsoleteBranch;
begin
  Result := nil;
  if TPascalPreprocessor.HasConditionals(AText) then
  begin
    for mBranch in TVersionBranches.Find(AText, AVersions) do
    begin
      if not mBranch.Nested then
      begin
        Result := Result + [mBranch];
      end;
    end;
  end;
end;

{ TObsoleteScan }

function TObsoleteScan.BranchCount: Integer;
var
  mFile: TObsoleteFile;
begin
  Result := 0;
  for mFile in Files do
  begin
    Inc(Result, Length(mFile.Branches));
  end;
end;

{ TObsoleteBranchScan }

class function TObsoleteBranchScan.Collect(const AProjectFile, AMinimum: string;
  const AFileExists: TIncludeFileExists; const AReadText: TIncludeReadText): TObsoleteScan;
var
  mText, mFileName: string;
  mExists: TIncludeFileExists;
  mRead: TIncludeReadText;
  mMinimum: Double;
  mVersions: TArray<Double>;
  mFile: TObsoleteFile;
begin
  mExists := AFileExists;
  mRead := AReadText;
  mText := TConditionalCollector.ReadProject(AProjectFile, mExists, mRead);
  mMinimum := TSupportedVersions.CompilerVersionOf(AMinimum);
  mVersions := TSupportedVersions.Samples(mMinimum);
  Result := Default(TObsoleteScan);
  Result.Project := AProjectFile;
  Result.Minimum := TSupportedVersions.DisplayName(mMinimum);
  for mFileName in TConditionalCollector.SourceFiles(AProjectFile, mText, mExists) do
  begin
    if mRead(mFileName, mText) then
    begin
      mFile.FileName := mFileName;
      mFile.Branches := OuterBranches(mText, mVersions);
      if mFile.Branches <> nil then
      begin
        Result.Files := Result.Files + [mFile];
      end;
    end;
  end;
end;

end.
