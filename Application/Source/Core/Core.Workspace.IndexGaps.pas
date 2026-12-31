/// <summary>Gründe fehlender Units im Symbolindex aus der Unit-Suche des Projekts.</summary>
/// <remarks>
/// Host-Rolle Core: Gründe fehlender Units im Symbolindex (#2993). Der Index-Builder fragt die Unit-Suche des Projekts
/// nach jeder Unit aus einer uses-Liste; findet sie nichts, ordnet die Probe von ProbeOf der Lücke ihren Grund zu
/// (Atlas.Common.Index.Gaps): nur als .dcu vorhanden, durch index.exclude ausgeschlossen oder auf keinem Pfad.
///
/// index.exclude gilt damit auch für Units, die nur eine uses-Liste erreicht: Eine Datei außerhalb der Projektdateien,
/// die ein Muster trifft, gilt für den Aufbau als nicht gefunden (ResolverOf) und steht als Lücke „ausgeschlossen“ in
/// get_index_coverage. Ohne Muster ändert sich nichts.</remarks>
unit Core.Workspace.IndexGaps;

interface

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Gaps,
  Atlas.Common.Projects.UnitResolver;

type
  TCoreIndexGaps = class
  public
    /// <summary>Das erste Muster aus AExclude, das AFileName trifft; '' ohne.</summary>
    class function ExcludingPattern(const AExclude: TArray<string>; const AFileName: string): string; static;
    /// <summary>Unit-Suche für den Index-Aufbau: AResolver, aber eine Datei, die ein Muster aus AExclude trifft und
    /// keine der Projektdateien AProjectFiles ist, gilt als nicht gefunden.</summary>
    class function ResolverOf(AResolver: TUnitResolver; const AExclude, AProjectFiles: TArray<string>):
      TUnitFileResolver; static;
    /// <summary>Probe für TIndexRequest.GapProbe: Grund einer Unit, die ResolverOf nicht liefert.</summary>
    class function ProbeOf(AResolver: TUnitResolver; const AExclude: TArray<string>): TUnitGapProbe; static;
  end;

implementation

uses
  Atlas.Text.Glob,
  Atlas.Text.PathKeys,
  Atlas.Common.Configuration.Contract;

function IsProjectFile(const AProjectFiles: TArray<string>; const AFileName: string): Boolean;
var
  mFileName: string;
begin
  Result := False;
  for mFileName in AProjectFiles do
  begin
    if TPathKeys.Same(mFileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

{ TCoreIndexGaps }

class function TCoreIndexGaps.ExcludingPattern(const AExclude: TArray<string>; const AFileName: string): string;
var
  mPattern: string;
begin
  Result := '';
  for mPattern in AExclude do
  begin
    if TTextGlob.Matches(mPattern, AFileName) then
    begin
      Exit(mPattern);
    end;
  end;
end;

class function TCoreIndexGaps.ResolverOf(AResolver: TUnitResolver; const AExclude, AProjectFiles: TArray<string>):
  TUnitFileResolver;
var
  mExclude, mProjectFiles: TArray<string>;
begin
  mExclude := AExclude;
  mProjectFiles := AProjectFiles;
  Result :=
    function(const AUnitName: string): string
    begin
      Result := AResolver.Resolve(AUnitName);
      if (Result <> '') and (Length(mExclude) > 0) and (ExcludingPattern(mExclude, Result) <> '') and
        not IsProjectFile(mProjectFiles, Result) then
      begin
        Result := '';
      end;
    end;
end;

class function TCoreIndexGaps.ProbeOf(AResolver: TUnitResolver; const AExclude: TArray<string>): TUnitGapProbe;
var
  mExclude: TArray<string>;
begin
  mExclude := AExclude;
  Result :=
    function(const AUnitName: string): TIndexGap
    var
      mFileName, mPattern, mCompiled: string;
    begin
      mFileName := AResolver.Resolve(AUnitName);
      mPattern := '';
      if mFileName <> '' then
      begin
        mPattern := ExcludingPattern(mExclude, mFileName);
      end;
      if mPattern <> '' then
      begin
        Exit(TIndexGap.Make(AUnitName, TIndexGapReason.Excluded, mPattern));
      end;
      mCompiled := AResolver.CompiledUnit(AUnitName);
      if mCompiled <> '' then
      begin
        Exit(TIndexGap.Make(AUnitName, TIndexGapReason.CompiledOnly, ExtractFileExt(mCompiled)));
      end;
      Result := TIndexGap.Make(AUnitName, TIndexGapReason.NotOnPaths);
    end;
end;

end.
