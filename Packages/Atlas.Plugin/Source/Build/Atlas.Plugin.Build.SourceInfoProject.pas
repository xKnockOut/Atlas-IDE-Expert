/// <summary>Angaben zum Quelltextstand (build.sourceInfo) aus der atlas.json des Projekts.</summary>
/// <remarks>
/// Angaben zum Quelltextstand (build.sourceInfo, #2628) aus der atlas.json des Projekts, ohne IDE: Ein gesetzter
/// Schlüssel im Objekt build.sourceInfo (enabled, file, versionKey, incrementBuild) überdeckt die persönliche
/// Einstellung des Plugins für das Projekt; fehlt er, bleibt die persönliche. Der Server prüft die Datei
/// (Atlas.Common.Configuration.Sections.Workflow), das Plugin liest sie hier selbst. Kaputte Datei oder Schlüssel
/// falschen Typs ändern nichts.
/// </remarks>
unit Atlas.Plugin.Build.SourceInfoProject;

interface

type
  TAtlasSourceInfoProject = record
    HasEnabled: Boolean;
    Enabled: Boolean;
    HasFile: Boolean;
    FileName: string;
    HasVersionKey: Boolean;
    VersionKey: string;
    HasIncrement: Boolean;
    Increment: Boolean;
    /// <summary>AValue wird zum Wert des Projekts, wenn es einen setzt.</summary>
    procedure ApplyEnabled(var AValue: Boolean);
    /// <summary>AValue durch den Dateinamen des Projekts ersetzen, wenn atlas.json ihn setzt.</summary>
    procedure ApplyFile(var AValue: string);
    /// <summary>AValue durch den Versionsschlüssel des Projekts ersetzen, wenn atlas.json ihn setzt.</summary>
    procedure ApplyVersionKey(var AValue: string);
    /// <summary>AValue durch incrementBuild des Projekts ersetzen, wenn atlas.json ihn setzt.</summary>
    procedure ApplyIncrement(var AValue: Boolean);
  end;

  /// <summary>Werte aus einer erzeugten Include-Datei (cBuildCommit = '…';).</summary>
  TAtlasSourceInfoInclude = record
    Found: Boolean;
    Vcs: string;
    Commit: string;
    Branch: string;
    Dirty: Boolean;
    Date: string;
    Configuration: string;
    Platform: string;
  end;

  TAtlasSourceInfoProjects = class
  public const
    cDefaultSuffix = '.BuildInfo.inc';
  public
    /// <summary>Pfad der Include-Datei: ASetting (relativ zum Ordner des Projekts oder vollständig), leer =
    /// &lt;Projekt&gt;.BuildInfo.inc neben dem Projekt.</summary>
    class function FileNameFor(const AProject, ASetting: string): string; static;
    /// <summary>Werte aus dem Text einer Include-Datei; Found = False ohne Konstante cBuildCommit oder
    /// cBuildDate.</summary>
    class function ParseInclude(const AText: string): TAtlasSourceInfoInclude; static;
    /// <summary>Die Include-Datei zu AProject lesen: Name aus atlas.json des Projekts (build.sourceInfo.file),
    /// sonst APersonalFile, sonst die Vorgabe; Found = False ohne Datei.</summary>
    class function ReadInclude(const AProject, APersonalFile: string): TAtlasSourceInfoInclude; static;
    /// <summary>Gesetzte Schlüssel aus dem Text von atlas.json; ohne Datei, bei Fehlern und ohne Objekt nichts.
    /// </summary>
    class function FromProjectFile(const AFileText: string): TAtlasSourceInfoProject; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Jsonc;

const
  cSection = 'build';
  cKey = 'sourceInfo';

{ TAtlasSourceInfoProject }

procedure TAtlasSourceInfoProject.ApplyEnabled(var AValue: Boolean);
begin
  if HasEnabled then
  begin
    AValue := Enabled;
  end;
end;

procedure TAtlasSourceInfoProject.ApplyFile(var AValue: string);
begin
  if HasFile then
  begin
    AValue := FileName;
  end;
end;

procedure TAtlasSourceInfoProject.ApplyVersionKey(var AValue: string);
begin
  if HasVersionKey then
  begin
    AValue := VersionKey;
  end;
end;

procedure TAtlasSourceInfoProject.ApplyIncrement(var AValue: Boolean);
begin
  if HasIncrement then
  begin
    AValue := Increment;
  end;
end;

/// <summary>Wahrheitswert des Gliedes AName, wenn es true oder false ist.</summary>
function TryFlag(AObject: TJSONObject; const AName: string; out AValue: Boolean): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJsonRead.Value(AObject, AName);
  Result := mValue is TJSONBool;
  if Result then
  begin
    AValue := (mValue as TJSONBool).AsBoolean;
  end;
end;

/// <summary>Text des Gliedes AName, wenn es ein Text ist.</summary>
function TryString(AObject: TJSONObject; const AName: string; out AValue: string): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJsonRead.Value(AObject, AName);
  Result := mValue is TJSONString;
  if Result then
  begin
    AValue := (mValue as TJSONString).Value;
  end;
end;

{ TAtlasSourceInfoProjects }

class function TAtlasSourceInfoProjects.FileNameFor(const AProject, ASetting: string): string;
var
  mFolder: string;
begin
  mFolder := ExtractFilePath(AProject);
  if Trim(ASetting) = '' then
  begin
    Exit(mFolder + ChangeFileExt(ExtractFileName(AProject), '') + cDefaultSuffix);
  end;
  if ((Length(ASetting) > 1) and (ASetting[2] = ':')) or ASetting.StartsWith('\') or ASetting.StartsWith('/') then
  begin
    Exit(ASetting);
  end;
  Result := mFolder + ASetting;
end;

/// <summary>Wert der Konstante AName in AText (Text ohne Anführungszeichen, True/False als Text); '' ohne.</summary>
function ConstantValue(const AText, AName: string; out AFound: Boolean): string;
const
  cQuote = '''';
var
  mLines: TStringList;
  mLine: string;
  mPrefix: string;
  mValue: string;
begin
  Result := '';
  AFound := False;
  mPrefix := AName + ' =';
  mLines := TStringList.Create;
  try
    mLines.Text := AText;
    for mLine in mLines do
    begin
      mValue := Trim(mLine);
      if not mValue.StartsWith(mPrefix) then
      begin
        Continue;
      end;
      mValue := Trim(Copy(mValue, Length(mPrefix) + 1, MaxInt));
      if mValue.EndsWith(';') then
      begin
        mValue := Copy(mValue, 1, Length(mValue) - 1);
      end;
      if (Length(mValue) > 1) and mValue.StartsWith(cQuote) and mValue.EndsWith(cQuote) then
      begin
        mValue := Copy(mValue, 2, Length(mValue) - 2).Replace(cQuote + cQuote, cQuote);
      end;
      AFound := True;
      Exit(mValue);
    end;
  finally
    mLines.Free;
  end;
end;

class function TAtlasSourceInfoProjects.ParseInclude(const AText: string): TAtlasSourceInfoInclude;
var
  mCommit, mDate, mOther: Boolean;
begin
  Result := Default(TAtlasSourceInfoInclude);
  Result.Commit := ConstantValue(AText, 'cBuildCommit', mCommit);
  Result.Date := ConstantValue(AText, 'cBuildDate', mDate);
  Result.Found := mCommit or mDate;
  if not Result.Found then
  begin
    Exit;
  end;
  Result.Vcs := ConstantValue(AText, 'cBuildVcs', mOther);
  Result.Branch := ConstantValue(AText, 'cBuildBranch', mOther);
  Result.Dirty := SameText(ConstantValue(AText, 'cBuildDirty', mOther), 'True');
  Result.Configuration := ConstantValue(AText, 'cBuildConfig', mOther);
  Result.Platform := ConstantValue(AText, 'cBuildPlatform', mOther);
end;

/// <summary>Inhalt von AFileName als UTF-8 (mit oder ohne BOM); '' ohne Datei.</summary>
function LoadText(const AFileName: string): string;
const
  cBom: array[0..2] of Byte = ($EF, $BB, $BF);
var
  mBytes: TBytes;
  mSkip: Integer;
begin
  if not TFile.Exists(AFileName) then
  begin
    Exit('');
  end;
  mBytes := TFile.ReadAllBytes(AFileName);
  mSkip := 0;
  if (Length(mBytes) >= Length(cBom)) and CompareMem(@mBytes[0], @cBom[0], Length(cBom)) then
  begin
    mSkip := Length(cBom);
  end;
  Result := TEncoding.UTF8.GetString(mBytes, mSkip, Length(mBytes) - mSkip);
end;

class function TAtlasSourceInfoProjects.ReadInclude(const AProject, APersonalFile: string): TAtlasSourceInfoInclude;
var
  mFile: string;
  mOverride: TAtlasSourceInfoProject;
begin
  Result := Default(TAtlasSourceInfoInclude);
  mFile := APersonalFile;
  try
    mOverride := FromProjectFile(LoadText(ExtractFilePath(AProject) + 'atlas.json'));
    mOverride.ApplyFile(mFile);
    Result := ParseInclude(LoadText(FileNameFor(AProject, mFile)));
  except
    // Nicht lesbar: kein Stand.
    on EStreamError do
      Result := Default(TAtlasSourceInfoInclude);
    on EInOutError do
      Result := Default(TAtlasSourceInfoInclude);
  end;
end;

class function TAtlasSourceInfoProjects.FromProjectFile(const AFileText: string): TAtlasSourceInfoProject;
var
  mRoot: TJSONObject;
  mInfo: TJSONObject;
begin
  Result := Default(TAtlasSourceInfoProject);
  mRoot := TJsonRead.ParseObject(TJsoncScanner.StripComments(AFileText));
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    mInfo := TJsonRead.AsObject(TJsonRead.Value(TJsonRead.AsObject(TJsonRead.Value(mRoot, cSection)), cKey));
    if mInfo = nil then
    begin
      Exit;
    end;
    Result.HasEnabled := TryFlag(mInfo, 'enabled', Result.Enabled);
    Result.HasFile := TryString(mInfo, 'file', Result.FileName);
    Result.HasVersionKey := TryString(mInfo, 'versionKey', Result.VersionKey);
    Result.HasIncrement := TryFlag(mInfo, 'incrementBuild', Result.Increment);
  finally
    mRoot.Free;
  end;
end;

end.
