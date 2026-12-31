/// <summary>Makros und Pfade eines Projekts: $(Name) einsetzen, Pfade absolut machen und verbinden.</summary>
/// <remarks>
/// Gemeinsame Rechnung für Such-, Bibliotheks- und Ausgabepfade (#759), ohne VCL und Open Tools API.
///
/// Pfade: unter Windows mit „\“; ExpandPath setzt $(Name) über eine Funktion
/// des Aufrufers ein (auch verschachtelt, etwa BDSLIB = $(BDS)\lib) und macht
/// relative Pfade absolut. TAtlasPathMacros sammelt die Werte: zuerst die der
/// IDE (Umgebungsvariablen aus den IDE-Optionen, BDS-Ordner, Projekt, Plattform,
/// Konfiguration), danach die Umgebung des Prozesses.
/// </remarks>
unit Atlas.Plugin.Projects.PathMacros;

interface

type
  /// <summary>Wert der Variablen AName ($(AName)); '' = unbekannt.</summary>
  TAtlasPathVariable = reference to function(const AName: string): string;

  /// <summary>Werte für $(Name) in Such- und Bibliothekspfaden: zuerst die gesetzten (IDE), dann die Umgebung
  /// des Prozesses. Namen ohne Unterschied der Groß-/Kleinschreibung.</summary>
  TAtlasPathMacros = record
  private
    FNames: TArray<string>;
    FValues: TArray<string>;
    FEnvironment: TAtlasPathVariable;
    /// <summary>Index des gesetzten Werts AName (getrimmt, ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
  public
    /// <summary>AEnvironment (darf nil sein): Umgebung des Prozesses, gilt nach allen gesetzten Werten.</summary>
    class function Create(const AEnvironment: TAtlasPathVariable): TAtlasPathMacros; static;
    /// <summary>Setzt AName; ein späterer Aufruf überschreibt. Leere Werte zählen nicht.</summary>
    procedure Add(const AName, AValue: string);
    /// <summary>Wie Add, aber nur, wenn AName noch keinen Wert hat.</summary>
    procedure AddDefault(const AName, AValue: string);
    /// <summary>BDS und darunter BDSLIB, BDSBIN und BDSINCLUDE, jeweils nur, wo noch kein Wert steht.</summary>
    procedure AddBds(const ABdsDir: string);
    /// <summary>Platform, Config, ProjectDir, ProjectName, ProjectFilename, ProjectPath und die
    /// MSBuild-Namen (MSBuildProjectDirectory, MSBuildProjectName, MSBuildProjectFullPath,
    /// MSBuildThisFileDirectory, MSBuildProjectDirectoryNoRoot) für die Projektdatei AProject.</summary>
    procedure AddProject(const AProject, APlatform, AConfig: string);
    /// <summary>OUTPUTDIR (mit „\“ am Ende), OUTPUTPATH, OUTPUTFILENAME, OUTPUTNAME und OUTPUTEXT für die
    /// Ausgabedatei ATarget (EXE, DLL, BPL) wie in den Build-Ereignissen der IDE; '' ändert nichts.</summary>
    procedure AddOutput(const ATarget: string);
    /// <summary>Gesetzter Wert, sonst der der Umgebung; '' = unbekannt.</summary>
    function Value(const AName: string): string;
    /// <summary>Value als Funktion für ExpandPath; erst nach dem letzten Add holen, die Werte sind mit dem Record
    /// geteilt.</summary>
    function Variable: TAtlasPathVariable;
  end;

  /// <summary>Setzt Makros in Pfade ein und macht sie absolut.</summary>
  TAtlasPathExpansion = class
  public const
    /// <summary>Höchstens so viele Ersetzungen von $(…) je Pfad.</summary>
    cMaxExpansions = 32;
  public
    /// <summary>Setzt $(Name) über AVariable ein und macht APath relativ zu ABaseDir absolut ("\" als Trenner,
    /// "." und ".." aufgelöst). '' bei leerem Pfad oder unbekannter Variable.</summary>
    class function ExpandPath(const APath, ABaseDir: string; const AVariable: TAtlasPathVariable): string;
      overload; static;
    /// <summary>Wie oben; AUnknown = Name des ersten unbekannten Makros ('' sonst). Werte dürfen selbst $(…)
    /// enthalten; nach cMaxExpansions Ersetzungen gilt das Makro als unbekannt (Schleife).</summary>
    class function ExpandPath(const APath, ABaseDir: string; const AVariable: TAtlasPathVariable;
      out AUnknown: string): string; overload; static;
    /// <summary>Alle Pfade aus ARaw über ExpandPath; Pfade mit unbekanntem Makro fallen weg, ihre Makros kommen
    /// (ohne Doppelte) nach ASkipped.</summary>
    class function ExpandPaths(const ARaw: TArray<string>; const ABaseDir: string;
      const AVariable: TAtlasPathVariable; var ASkipped: TArray<string>): TArray<string>; static;
    /// <summary>Ordner und Name verbunden, "." und ".." aufgelöst; absolute ANames bleiben.</summary>
    class function Combine(const AFolder, AName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

const
  /// <summary>Länge eines Laufwerksstamms („C:\“): Sein Schrägstrich bleibt stehen.</summary>
  cDriveRootLength = 3;

{ TAtlasPathMacros }

function TAtlasPathMacros.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FNames) do
  begin
    if SameText(FNames[mIndex], Trim(AName)) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TAtlasPathMacros.Create(const AEnvironment: TAtlasPathVariable): TAtlasPathMacros;
begin
  Result := Default(TAtlasPathMacros);
  Result.FEnvironment := AEnvironment;
end;

procedure TAtlasPathMacros.Add(const AName, AValue: string);
var
  mIndex: Integer;
begin
  if (Trim(AName) = '') or (Trim(AValue) = '') then
  begin
    Exit;
  end;
  mIndex := IndexOf(AName);
  if mIndex >= 0 then
  begin
    FValues[mIndex] := AValue;
  end
  else
  begin
    FNames := FNames + [Trim(AName)];
    FValues := FValues + [AValue];
  end;
end;

procedure TAtlasPathMacros.AddDefault(const AName, AValue: string);
begin
  if IndexOf(AName) < 0 then
  begin
    Add(AName, AValue);
  end;
end;

function WithoutSlash(const AFolder: string): string;
begin
  Result := Trim(AFolder);
  while (Length(Result) > cDriveRootLength) and CharInSet(Result[Length(Result)], ['\', '/']) do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

procedure TAtlasPathMacros.AddBds(const ABdsDir: string);
var
  mBds: string;
begin
  mBds := WithoutSlash(ABdsDir);
  if mBds = '' then
  begin
    Exit;
  end;
  AddDefault('BDS', mBds);
  AddDefault('BDSLIB', mBds + '\lib');
  AddDefault('BDSBIN', mBds + '\bin');
  AddDefault('BDSINCLUDE', mBds + '\include');
end;

/// <summary>Zerlegt AFileName an „\“ bzw. „/“ in Ordner (ohne Trenner am Ende) und Dateiname und nennt den Namen
/// ohne Endung.</summary>
procedure SplitFileName(const AFileName: string; out AFolder, AName, ABaseName: string);
var
  mIndex: Integer;
begin
  AFolder := '';
  AName := Trim(AFileName);
  for mIndex := Length(AName) downto 1 do
  begin
    if CharInSet(AName[mIndex], ['\', '/']) then
    begin
      AFolder := Copy(AName, 1, mIndex - 1);
      AName := Copy(AName, mIndex + 1, MaxInt);
      Break;
    end;
  end;
  ABaseName := AName;
  for mIndex := Length(ABaseName) downto 1 do
  begin
    if ABaseName[mIndex] = '.' then
    begin
      ABaseName := Copy(ABaseName, 1, mIndex - 1);
      Break;
    end;
  end;
end;

procedure TAtlasPathMacros.AddOutput(const ATarget: string);
var
  mFolder, mFileName, mName: string;
begin
  if Trim(ATarget) = '' then
  begin
    Exit;
  end;
  SplitFileName(ATarget, mFolder, mFileName, mName);
  Add('OUTPUTDIR', mFolder + '\');
  Add('OUTPUTPATH', Trim(ATarget));
  Add('OUTPUTFILENAME', mFileName);
  Add('OUTPUTNAME', mName);
  Add('OUTPUTEXT', Copy(mFileName, Length(mName) + 1, MaxInt));
end;

procedure TAtlasPathMacros.AddProject(const AProject, APlatform, AConfig: string);
var
  mFolder, mFileName, mName, mNoRoot: string;
begin
  Add('Platform', APlatform);
  Add('Config', AConfig);
  if Trim(AProject) = '' then
  begin
    Exit;
  end;
  SplitFileName(AProject, mFolder, mFileName, mName);
  // ProjectDir wie bei MSBuild ohne abschließenden Trenner; Combine verträgt doppelte „\“.
  Add('ProjectDir', mFolder);
  Add('ProjectPath', mFolder);
  Add('ProjectName', mName);
  Add('ProjectFilename', mFileName);
  Add('MSBuildProjectDirectory', mFolder);
  Add('MSBuildProjectName', mName);
  Add('MSBuildProjectFile', mFileName);
  Add('MSBuildProjectFullPath', Trim(AProject));
  Add('MSBuildThisFileDirectory', mFolder + '\');
  mNoRoot := mFolder;
  if (Length(mNoRoot) >= 2) and (mNoRoot[2] = ':') then
  begin
    Delete(mNoRoot, 1, 2);
  end;
  while (mNoRoot <> '') and CharInSet(mNoRoot[1], ['\', '/']) do
  begin
    Delete(mNoRoot, 1, 1);
  end;
  Add('MSBuildProjectDirectoryNoRoot', mNoRoot);
end;

function TAtlasPathMacros.Value(const AName: string): string;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AName);
  if mIndex >= 0 then
  begin
    Exit(FValues[mIndex]);
  end;
  Result := '';
  if Assigned(FEnvironment) and (Trim(AName) <> '') then
  begin
    Result := FEnvironment(Trim(AName));
  end;
end;

function TAtlasPathMacros.Variable: TAtlasPathVariable;
var
  mMacros: TAtlasPathMacros;
begin
  mMacros := Self;
  Result :=
    function(const AName: string): string
    begin
      Result := mMacros.Value(AName);
    end;
end;

{ TAtlasPathExpansion }

function IsAbsolute(const APath: string): Boolean;
begin
  Result := ((Length(APath) >= 2) and (APath[2] = ':')) or APath.StartsWith('\') or APath.StartsWith('/');
end;

/// <summary>APath ohne „.“ und leere Teile, „..“ nimmt den Teil davor weg; Trenner „\“, ohne Rand.</summary>
function WithoutDots(const APath: string): string;
var
  mPart: string;
  mParts: TList<string>;
begin
  mParts := TList<string>.Create;
  try
    for mPart in APath.Split(['\']) do
    begin
      if (mPart = '..') and (mParts.Count > 0) then
      begin
        mParts.Delete(mParts.Count - 1);
      end
      else if (mPart <> '') and (mPart <> '.') and (mPart <> '..') then
      begin
        mParts.Add(mPart);
      end;
    end;
    Result := string.Join('\', mParts.ToArray);
  finally
    mParts.Free;
  end;
end;

class function TAtlasPathExpansion.ExpandPath(const APath, ABaseDir: string;
  const AVariable: TAtlasPathVariable): string;
var
  mUnknown: string;
begin
  Result := ExpandPath(APath, ABaseDir, AVariable, mUnknown);
end;

class function TAtlasPathExpansion.ExpandPath(const APath, ABaseDir: string; const AVariable: TAtlasPathVariable;
  out AUnknown: string): string;
var
  mText, mName, mValue: string;
  mOpen, mClose, mCount: Integer;
begin
  Result := '';
  AUnknown := '';
  mText := Trim(APath);
  if mText = '' then
  begin
    Exit;
  end;
  mCount := 0;
  mOpen := Pos('$(', mText);
  while mOpen > 0 do
  begin
    mClose := Pos(')', mText, mOpen + 2);
    if mClose = 0 then
    begin
      AUnknown := Copy(mText, mOpen + 2, MaxInt);
      Exit;
    end;
    mName := Trim(Copy(mText, mOpen + 2, mClose - mOpen - 2));
    mValue := '';
    Inc(mCount);
    if Assigned(AVariable) and (mCount <= cMaxExpansions) then
    begin
      mValue := AVariable(mName);
    end;
    if mValue = '' then
    begin
      AUnknown := mName;
      Exit;
    end;
    // Ab derselben Stelle weiter: Der Wert kann selbst $(…) enthalten.
    mText := Copy(mText, 1, mOpen - 1) + mValue + Copy(mText, mClose + 1, MaxInt);
    mOpen := Pos('$(', mText, mOpen);
  end;
  Result := Combine(ABaseDir, mText);
  if Result.EndsWith('\') and (Length(Result) > cDriveRootLength) then
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

class function TAtlasPathExpansion.ExpandPaths(const ARaw: TArray<string>; const ABaseDir: string;
  const AVariable: TAtlasPathVariable; var ASkipped: TArray<string>): TArray<string>;
var
  mRaw, mPath, mUnknown, mKnown: string;
  mSeen: Boolean;
begin
  Result := nil;
  for mRaw in ARaw do
  begin
    mPath := ExpandPath(mRaw, ABaseDir, AVariable, mUnknown);
    if mPath <> '' then
    begin
      Result := Result + [mPath];
      Continue;
    end;
    if mUnknown = '' then
    begin
      Continue;
    end;
    mSeen := False;
    for mKnown in ASkipped do
    begin
      if SameText(mKnown, mUnknown) then
      begin
        mSeen := True;
      end;
    end;
    if not mSeen then
    begin
      ASkipped := ASkipped + [mUnknown];
    end;
  end;
end;

class function TAtlasPathExpansion.Combine(const AFolder, AName: string): string;
var
  mPath, mPrefix: string;
begin
  mPath := StringReplace(Trim(AName), '/', '\', [rfReplaceAll]);
  if not IsAbsolute(mPath) then
  begin
    mPrefix := StringReplace(Trim(AFolder), '/', '\', [rfReplaceAll]);
    if (mPrefix <> '') and not mPrefix.EndsWith('\') then
    begin
      mPrefix := mPrefix + '\';
    end;
    mPath := mPrefix + mPath;
  end;
  // Laufwerk bzw. \\Server bleibt vorn, der Rest wird aufgelöst.
  mPrefix := '';
  if (Length(mPath) >= 2) and (mPath[2] = ':') then
  begin
    mPrefix := Copy(mPath, 1, 2);
    Delete(mPath, 1, 2);
  end
  else if mPath.StartsWith('\\') then
  begin
    mPrefix := '\';
    Delete(mPath, 1, 1);
  end;
  Result := mPrefix + '\' + WithoutDots(mPath);
end;

end.
