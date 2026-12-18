/// <summary>Version, die das Programm führt: Quelle der Prüfung versionMatches des Release-Wächters.</summary>
/// <remarks>
/// Version, die das Programm führt (#2642): Quelle der Prüfung versionMatches des Release-Wächters.
/// - build.releaseVersionSource nennt eine Konstante (Unit.Typ.Name, Unit.Name) oder "tag" (den Tag am HEAD).
/// - Resolve fragt die eingesetzten Abfragen (Konstante vom Server, Tag der Versionsverwaltung) und liefert die Version
///   aus den Ziffern des Werts ("Version 2.4.0-beta" ergibt 2.4.0; ein Wert ohne Punkt zwischen Ziffern hat keine) samt
///   Herkunft. Was schiefgeht, steht als Problem im Ergebnis; Texte dazu liefert das Hosting.
/// - Der Tag kommt aus dem Stand der Versionsverwaltung in der Projekt-Zusammenfassung (Git: Tags am HEAD beim letzten
///   Abfragen, SVN: Pfad tags/&lt;Name&gt; der Arbeitskopie), nicht aus einem neuen Prozess: Der Wächter läuft im
///   Hauptthread, und Aufrufe der Versionsverwaltung sind dort nicht erlaubt.
/// - Die Abfrage der Konstanten (Serverbefehl) gehört dem Hosting; hier ist nur die Entscheidung, damit sie ohne IDE
///   prüfbar bleibt.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.ReleaseVersion;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  TAtlasReleaseVersion = class
  public
    /// <summary>Löst ASource (build.releaseVersionSource) mit ALookups auf; leer = NoSource.</summary>
    class function Resolve(const ASource: string; const ALookups: TAtlasVersionLookups): TAtlasResolvedVersion; static;
    /// <summary>Tag am Stand AVcs der Versionsverwaltung: bei Git der beste der Tags am HEAD (PickTag), bei SVN der Tag
    /// im Pfad der Arbeitskopie (SvnTag); '' ohne Arbeitskopie oder Tag.</summary>
    class function TagOf(const AVcs: TAtlasProjectVcs): string; static;
    /// <summary>Tag eines SVN-Pfads wie "tags/2.2.1"; '' bei trunk, Branch und allem anderen.</summary>
    class function SvnTag(const ABranch: string): string; static;
    /// <summary>Der erste der ATags mit einer Versionsnummer, sonst der erste; '' ohne Tags.</summary>
    class function PickTag(const ATags: TArray<string>): string; static;
  end;

implementation

uses
  Atlas.Plugin.Build.PipelineSettings,
  Atlas.Plugin.Projects.Version;

const
  cTagsFolder = 'tags';
  cSvnKind = 'svn';
  /// <summary>Trenner der Tags in TAtlasProjectVcs.Tags.</summary>
  cTagSeparator = ',';

function Failed(AProblem: TAtlasVersionProblem; const AName, ADetail: string; AIsTag: Boolean): TAtlasResolvedVersion;
begin
  Result := Default(TAtlasResolvedVersion);
  Result.Problem := AProblem;
  Result.Name := AName;
  Result.Detail := ADetail;
  Result.IsTag := AIsTag;
end;

/// <summary>Version aus dem Wert AValue der Quelle AName, sonst NoNumber.</summary>
function FromValue(const AName, AValue: string; AIsTag: Boolean): TAtlasResolvedVersion;
var
  mVersion: string;
begin
  mVersion := TAtlasProjectVersion.Extract(AValue);
  if mVersion = '' then
  begin
    Exit(Failed(TAtlasVersionProblem.NoNumber, AName, AValue, AIsTag));
  end;
  Result := Default(TAtlasResolvedVersion);
  Result.Version := mVersion;
  Result.Name := AName;
  Result.IsTag := AIsTag;
end;

/// <summary>Version aus dem Tag der Arbeitskopie; ohne Tag NoTag.</summary>
function FromTag(const ALookups: TAtlasVersionLookups): TAtlasResolvedVersion;
var
  mValue: string;
begin
  if Assigned(ALookups.Tag) and ALookups.Tag(mValue) then
  begin
    Result := FromValue(mValue, mValue, True);
  end
  else
  begin
    Result := Failed(TAtlasVersionProblem.NoTag, '', '', True);
  end;
end;

/// <summary>Version aus der Konstanten ASource, die der Server auflöst; sonst ServerMissing oder
/// ConstantFailed.</summary>
function FromConstant(const ASource: string; const ALookups: TAtlasVersionLookups): TAtlasResolvedVersion;
var
  mValue, mError: string;
begin
  if not Assigned(ALookups.Constant) then
  begin
    Exit(Failed(TAtlasVersionProblem.ServerMissing, ASource, '', False));
  end;
  if not ALookups.Constant(ASource, mValue, mError) then
  begin
    Exit(Failed(TAtlasVersionProblem.ConstantFailed, ASource, mError, False));
  end;
  Result := FromValue(ASource, mValue, False);
end;

class function TAtlasReleaseVersion.Resolve(const ASource: string;
  const ALookups: TAtlasVersionLookups): TAtlasResolvedVersion;
var
  mSource: string;
begin
  mSource := Trim(ASource);
  if mSource = '' then
  begin
    Result := Failed(TAtlasVersionProblem.NoSource, '', '', False);
  end
  else if TAtlasBuildPipelineSettings.VersionSourceIsTag(mSource) then
  begin
    Result := FromTag(ALookups);
  end
  else
  begin
    Result := FromConstant(mSource, ALookups);
  end;
end;

class function TAtlasReleaseVersion.TagOf(const AVcs: TAtlasProjectVcs): string;
begin
  Result := '';
  if not AVcs.InWorkingCopy then
  begin
    Exit;
  end;
  if SameText(AVcs.Kind, cSvnKind) then
  begin
    Result := SvnTag(AVcs.Branch);
  end
  else
  begin
    Result := PickTag(AVcs.Tags.Split([cTagSeparator]));
  end;
end;

class function TAtlasReleaseVersion.SvnTag(const ABranch: string): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  mParts := ABranch.Trim(['/']).Split(['/']);
  for mIndex := 0 to High(mParts) - 1 do
  begin
    if SameText(mParts[mIndex], cTagsFolder) then
    begin
      Exit(mParts[High(mParts)]);
    end;
  end;
end;

class function TAtlasReleaseVersion.PickTag(const ATags: TArray<string>): string;
var
  mTag: string;
begin
  Result := '';
  if Length(ATags) > 0 then
  begin
    Result := ATags[0];
  end;
  for mTag in ATags do
  begin
    if TAtlasProjectVersion.Extract(mTag) <> '' then
    begin
      Exit(mTag);
    end;
  end;
end;

end.
