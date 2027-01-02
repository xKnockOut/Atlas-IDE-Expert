/// <summary>Pfadhilfen für Projektdateien, die \ und / gleich behandeln und ohne Dateisystem arbeiten.</summary>
/// <remarks>
/// Delphi-Projekte enthalten Windows-Pfade mit "\"; die Funktionen behandeln "\" und "/" gleich und arbeiten rein auf
/// Zeichenketten, ohne Dateisystem. So verhalten sie sich auf jedem System gleich.</remarks>
unit Atlas.Common.Projects.Paths;

interface

uses
  System.SysUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract;

type
  TProjectPaths = class
  public
    /// <summary>True für "C:\...", "\\server\..." und "/...".</summary>
    class function IsAbsolute(const APath: string): Boolean; static;
    /// <summary>Verbindet ABase und APath (wenn APath relativ ist) und löst "." und ".." auf.</summary>
    class function Combine(const ABase, APath: string): string; static;
    /// <summary>Löst "." und ".." auf und vereinheitlicht die Trenner; ohne abschließenden Trenner.</summary>
    class function Normalize(const APath: string): string; static;
    /// <summary>Schlüssel von APath zum Vergleichen (TPathKeys.KeyOf), "." und ".." vorher aufgelöst.</summary>
    class function KeyOf(const APath: string): string; static;
    /// <summary>Nennen ALeft und ARight denselben Pfad (gleiches KeyOf)?</summary>
    class function Same(const ALeft, ARight: string): Boolean; static;
    /// <summary>Ordner der Datei ohne abschließenden Trenner.</summary>
    class function DirectoryOf(const AFileName: string): string; static;
    /// <summary>Tiefster Ordner, der A und B enthält (ganze Ordnernamen, Groß-/Kleinschreibung egal), in der
    /// Schreibweise von A ohne abschließenden Trenner; '' bei verschiedenen Laufwerken, Servern oder Freigaben
    /// oder leerem A bzw. B.</summary>
    class function CommonFolder(const A, B: string): string; static;
    /// <summary>Dateiname ohne Ordner und ohne Endung.</summary>
    class function BaseName(const AFileName: string): string; static;
    /// <summary>AName ohne Ordner und ohne Projektendung (.dproj, .dpr, .dpk, .groupproj). Ein anderer Punkt gehört zum
    /// Namen: Atlas.Tests bleibt Atlas.Tests (#4585).</summary>
    class function ProjectName(const AName: string): string; static;
    /// <summary>Endung mit Punkt in Kleinschreibung, z. B. ".pas".</summary>
    class function Extension(const AFileName: string): string; static;
    /// <summary>Teilt eine durch ";" getrennte Liste, ohne leere Einträge.</summary>
    class function SplitList(const AValue: string): TArray<string>; static;
    /// <summary>
    /// Ersetzt $(Name) durch Werte aus AVariables (ohne Beachtung der
    /// Groß-/Kleinschreibung); unbekannte Namen bleiben stehen.
    /// </summary>
    class function ExpandVariables(const AText: string; const AVariables: TArray<TPair<string,
      string>>): string; static;
    /// <summary>DCU-Ausgabeordner (DCC_DcuOutput) von AProject mit eingesetzter Plattform und Konfiguration,
    /// absolut zum Projektordner; '' ohne.</summary>
    class function DcuOutputOf(const AProject: TProjectInfo): string; static;
    /// <summary>Ausgabeordner AName (etwa DCC_ExeOutput) von AProject mit eingesetzter Plattform und
    /// Konfiguration, absolut zum Projektordner; '' ohne.</summary>
    class function OutputOf(const AProject: TProjectInfo; const AName: string): string; static;
    /// <summary>Programm (.exe), das AProject mit seiner Konfiguration und Plattform baut: im Ordner DCC_ExeOutput,
    /// sonst neben der Projektdatei, mit dem Namen der Hauptdatei. Ob es sie gibt, prüft der Aufrufer.</summary>
    class function ExecutableOf(const AProject: TProjectInfo): string; static;
    /// <summary>Wert der Eigenschaft AName von AProject (ohne Beachtung der Groß-/Kleinschreibung, der letzte
    /// gewinnt); '' ohne.</summary>
    class function PropertyOf(const AProject: TProjectInfo; const AName: string): string; static;
    /// <summary>AFileName normalisiert und relativ zu AFolder, wenn es darunter liegt (beide Trenner, ohne
    /// Beachtung der Groß-/Kleinschreibung); sonst AFileName normalisiert.</summary>
    class function RelativeTo(const AFolder, AFileName: string): string; static;
    /// <summary>APath (Datei oder Ordner) relativ zum Ordner ABaseDir, auch mit „..“, mit \ wie in .dpr und .dproj;
    /// '' für ABaseDir selbst. Auf einem anderen Laufwerk oder einer anderen Freigabe voller Pfad.</summary>
    class function RelativePath(const ABaseDir, APath: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.PathKeys,
  Atlas.Text.PortablePaths;

/// <summary>Trenner für APath: Ein Windows-Anfang (Laufwerk, "\\server", "\") gibt "\", ein POSIX-Anfang ("/")
/// gibt "/" vor (#1109: unter Linux steht der Projektordner mit "/" vor den "\"-Pfaden aus dem .dproj). Ein
/// relativer Pfad behält "\", wenn er einen enthält.</summary>
function SeparatorFor(const APath: string): Char;
begin
  if ((Length(APath) >= 2) and (APath[2] = ':')) or APath.StartsWith('\') then
  begin
    Result := '\';
  end
  else if APath.StartsWith('/') then
  begin
    Result := '/';
  end
  else if Pos('\', APath) > 0 then
  begin
    Result := '\';
  end
  else
  begin
    Result := '/';
  end;
end;

function LastSeparator(const APath: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := Length(APath) downto 1 do
  begin
    if CharInSet(APath[mIndex], ['\', '/']) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := 0;
end;

{ TProjectPaths }

class function TProjectPaths.IsAbsolute(const APath: string): Boolean;
begin
  Result := ((Length(APath) >= 2) and (APath[2] = ':')) or
    ((APath <> '') and CharInSet(APath[1], ['\', '/']));
end;

/// <summary>Trennt Laufwerk, UNC-Server oder Wurzel vom Pfad ab; ARest behält den Rest.</summary>
function PathPrefix(var ARest: string; ASeparator: Char): string;
begin
  if (Length(ARest) >= 2) and (ARest[2] = ':') then
  begin
    Result := Copy(ARest, 1, 2) + ASeparator;
    ARest := Copy(ARest, 3, MaxInt);
  end
  else if (Length(ARest) >= 2) and (ARest[1] = ASeparator) and (ARest[2] = ASeparator) then
  begin
    Result := ASeparator + ASeparator;
    ARest := Copy(ARest, 3, MaxInt);
  end
  else if (ARest <> '') and (ARest[1] = ASeparator) then
  begin
    Result := ASeparator;
  end
  else
  begin
    Result := '';
  end;
end;

/// <summary>Nimmt den Pfadteil APart auf: "." und leere Teile fallen weg, ".." nimmt den letzten Teil zurück.
/// </summary>
procedure AddPart(AParts: TList<string>; const APart: string; AAtRoot: Boolean);
begin
  if (APart = '') or (APart = '.') then
  begin
    Exit;
  end;
  if APart <> '..' then
  begin
    AParts.Add(APart);
  end
  else if (AParts.Count > 0) and (AParts.Last <> '..') then
  begin
    AParts.Delete(AParts.Count - 1);
  end
  else if not AAtRoot then
  begin
    // Relativer Pfad über den Anfang hinaus; an der Wurzel bleibt es bei der Wurzel.
    AParts.Add(APart);
  end;
end;

class function TProjectPaths.Combine(const ABase, APath: string): string;
begin
  if APath = '' then
  begin
    Result := Normalize(ABase);
  end
  else if IsAbsolute(APath) or (ABase = '') then
  begin
    Result := Normalize(APath);
  end
  else
  begin
    Result := Normalize(ABase + SeparatorFor(ABase + APath) + APath);
  end;
end;

class function TProjectPaths.Normalize(const APath: string): string;
var
  mSeparator: Char;
  mPrefix, mRest, mPart: string;
  mParts: TList<string>;
begin
  if APath = '' then
  begin
    Exit('');
  end;
  mSeparator := SeparatorFor(APath);
  mRest := StringReplace(APath, '/', mSeparator, [rfReplaceAll]);
  mRest := StringReplace(mRest, '\', mSeparator, [rfReplaceAll]);
  mPrefix := PathPrefix(mRest, mSeparator);
  mParts := TList<string>.Create;
  try
    for mPart in mRest.Split([mSeparator]) do
    begin
      AddPart(mParts, mPart, mPrefix <> '');
    end;
    Result := mPrefix + string.Join(mSeparator, mParts.ToArray);
  finally
    mParts.Free;
  end;
end;

class function TProjectPaths.KeyOf(const APath: string): string;
begin
  Result := TPathKeys.KeyOf(Normalize(APath));
end;

class function TProjectPaths.Same(const ALeft, ARight: string): Boolean;
begin
  Result := KeyOf(ALeft) = KeyOf(ARight);
end;

class function TProjectPaths.DirectoryOf(const AFileName: string): string;
var
  mIndex: Integer;
begin
  mIndex := LastSeparator(AFileName);
  if mIndex = 0 then
  begin
    Result := '';
  end
  else if (mIndex = 3) and (AFileName[2] = ':') then
  begin
    Result := Copy(AFileName, 1, 3);
  end
  else
  begin
    Result := Copy(AFileName, 1, mIndex - 1);
  end;
end;

/// <summary>Gehören die Teile AParts zu einem Pfad auf einer Freigabe (\\server\freigabe\…)?</summary>
function IsShare(const AParts: TArray<string>): Boolean;
begin
  Result := (Length(AParts) > 2) and (AParts[0] = '') and (AParts[1] = '');
end;

class function TProjectPaths.CommonFolder(const A, B: string): string;
var
  mLeft, mRight: TArray<string>;
  mIndex, mCount: Integer;
  mSeparator: Char;
const
  /// <summary>Zwei leere Teile, Server und Freigabe: So viel müssen Netzwerkpfade gemeinsam haben.</summary>
  cShareParts = 4;
begin
  Result := '';
  if (A = '') or (B = '') then
  begin
    Exit;
  end;
  mSeparator := SeparatorFor(A);
  mLeft := Normalize(A).Split(['\', '/']);
  mRight := Normalize(B).Split(['\', '/']);
  mCount := 0;
  for mIndex := 0 to Min(High(mLeft), High(mRight)) do
  begin
    if not SameText(mLeft[mIndex], mRight[mIndex]) then
    begin
      Break;
    end;
    Inc(mCount);
  end;
  if (mCount = 0) or ((IsShare(mLeft) or IsShare(mRight)) and (mCount < cShareParts)) then
  begin
    Exit;
  end;
  Result := string.Join(mSeparator, Copy(mLeft, 0, mCount));
  // Laufwerk allein ("C:") als Ordner "C:\"; POSIX-Wurzel ("" vor dem ersten "/") als "/".
  if (Length(Result) = 2) and (Result[2] = ':') then
  begin
    Result := Result + mSeparator;
  end
  else if Result = '' then
  begin
    Result := mSeparator;
  end;
end;

class function TProjectPaths.BaseName(const AFileName: string): string;
var
  mDot: Integer;
begin
  Result := Copy(AFileName, LastSeparator(AFileName) + 1, MaxInt);
  mDot := LastDelimiter('.', Result);
  if mDot > 0 then
  begin
    Result := Copy(Result, 1, mDot - 1);
  end;
end;

class function TProjectPaths.ProjectName(const AName: string): string;
begin
  Result := BaseName(AName);
  if not MatchText(Extension(AName), ['.dproj', '.dpr', '.dpk', '.groupproj']) then
  begin
    Result := Result + Copy(AName, Length(AName) - Length(Extension(AName)) + 1, MaxInt);
  end;
end;

class function TProjectPaths.Extension(const AFileName: string): string;
var
  mName: string;
  mDot: Integer;
begin
  mName := Copy(AFileName, LastSeparator(AFileName) + 1, MaxInt);
  mDot := LastDelimiter('.', mName);
  if mDot = 0 then
  begin
    Result := '';
  end
  else
  begin
    Result := LowerCase(Copy(mName, mDot, MaxInt));
  end;
end;

class function TProjectPaths.SplitList(const AValue: string): TArray<string>;
var
  mItems: TList<string>;
  mItem: string;
begin
  mItems := TList<string>.Create;
  try
    for mItem in AValue.Split([';']) do
    begin
      if Trim(mItem) <> '' then
      begin
        mItems.Add(Trim(mItem));
      end;
    end;
    Result := mItems.ToArray;
  finally
    mItems.Free;
  end;
end;

class function TProjectPaths.ExpandVariables(const AText: string;
  const AVariables: TArray<TPair<string, string>>): string;
begin
  // Gemeinsam mit dem Plugin (Lesezeichen, #3337): Atlas.Text.PortablePaths.
  Result := TPortablePaths.Expand(AText, AVariables);
end;

class function TProjectPaths.DcuOutputOf(const AProject: TProjectInfo): string;
begin
  Result := OutputOf(AProject, 'DCC_DcuOutput');
end;

class function TProjectPaths.PropertyOf(const AProject: TProjectInfo; const AName: string): string;
var
  mPair: TPair<string, string>;
begin
  Result := '';
  for mPair in AProject.Properties do
  begin
    if SameText(mPair.Key, AName) then
    begin
      Result := mPair.Value;
    end;
  end;
end;

class function TProjectPaths.RelativeTo(const AFolder, AFileName: string): string;
var
  mFolder: string;
begin
  mFolder := Normalize(AFolder);
  Result := Normalize(AFileName);
  if (Length(Result) > Length(mFolder) + 1) and TPathKeys.IsInside(Result, mFolder) and
    CharInSet(Result[Length(mFolder) + 1], ['\', '/']) then
  begin
    Result := Copy(Result, Length(mFolder) + 2, MaxInt);
  end;
end;

/// <summary>Teile von APath ohne leere und ohne „.“; beide Trenner.</summary>
function PathParts(const APath: string): TArray<string>;
var
  mPart: string;
begin
  Result := nil;
  for mPart in StringReplace(APath, '/', '\', [rfReplaceAll]).Split(['\']) do
  begin
    if (mPart <> '') and (mPart <> '.') then
    begin
      Result := Result + [mPart];
    end;
  end;
end;

class function TProjectPaths.RelativePath(const ABaseDir, APath: string): string;
const
  // Server und Freigabe.
  cShareParts = 2;
var
  mBase, mTarget: TArray<string>;
  mPath: string;
  mCommon, mIndex: Integer;
begin
  mPath := StringReplace(APath, '/', '\', [rfReplaceAll]);
  mBase := PathParts(ABaseDir);
  mTarget := PathParts(mPath);
  mCommon := 0;
  while (mCommon < Length(mBase)) and (mCommon < Length(mTarget)) and
    TPathKeys.Same(mBase[mCommon], mTarget[mCommon]) do
  begin
    Inc(mCommon);
  end;
  // Anderes Laufwerk, anderer Server oder andere Freigabe: Dorthin führt kein relativer Pfad.
  if (Length(mBase) > 0) and (((mCommon = 0) and (Pos(':', mPath) = 2)) or
    ((mCommon < cShareParts) and mPath.StartsWith('\\'))) then
  begin
    Exit(mPath);
  end;
  Result := '';
  for mIndex := mCommon to High(mBase) do
  begin
    Result := Result + '\..';
  end;
  for mIndex := mCommon to High(mTarget) do
  begin
    Result := Result + '\' + mTarget[mIndex];
  end;
  Delete(Result, 1, 1);
end;

class function TProjectPaths.ExecutableOf(const AProject: TProjectInfo): string;
var
  mFolder, mSource: string;
begin
  mFolder := OutputOf(AProject, 'DCC_ExeOutput');
  if mFolder = '' then
  begin
    mFolder := DirectoryOf(AProject.FileName);
  end;
  mSource := AProject.MainSource;
  if mSource = '' then
  begin
    mSource := AProject.FileName;
  end;
  Result := Combine(mFolder, BaseName(mSource) + '.exe');
end;

class function TProjectPaths.OutputOf(const AProject: TProjectInfo; const AName: string): string;
begin
  Result := PropertyOf(AProject, AName);
  if Result = '' then
  begin
    Exit;
  end;
  Result := StringReplace(Result, '$(Platform)', AProject.Platform, [rfReplaceAll, rfIgnoreCase]);
  Result := StringReplace(Result, '$(Config)', AProject.Config, [rfReplaceAll, rfIgnoreCase]);
  if (AProject.FileName <> '') and not IsAbsolute(Result) then
  begin
    Result := Combine(DirectoryOf(AProject.FileName), Result);
  end;
end;

end.
