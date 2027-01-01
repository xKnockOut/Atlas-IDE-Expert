/// <summary>Seite „Auslieferung“ ohne IDE: Release-Wächter, Bereitstellung, Symbol und Ressourcen als Ampel je
/// Punkt.</summary>
/// <remarks>
/// Seite „Auslieferung“ (#2661) ohne IDE: fasst Release-Wächter (#533, #2301, #2642), Bereitstellung (#2659), Symbol
/// und Ressourcen zu einer Ampel je Punkt zusammen. Was die IDE liefert (Optionen, Befunde), reicht die Shell herein;
/// Symbol und Ressourcenskripte liest die Unit nach der .dproj von der Platte (Atlas.IDE.BuildPipeline.Pipeline.
/// Internals.DeliveryPageProject). Testbar ohne IDE.
/// - Release, Version und Manifest teilen sich die Verstöße des Release-Wächters; die Version prüft versionMatches
///   (Fehlt, Unverändert, Abweichung), das Manifest die DPI-Einstellung.
/// - Symbol: Die .ico soll 16, 32, 48 und 256 Pixel enthalten; fehlt eine Größe, ist der Punkt gelb, ist die Datei
///   keine .ico, rot.
/// - Ressourcen: Namen in .rc-Dateien, die mit gleichem Typ doppelt vorkommen, sind rot. Ob das Skript sich übersetzen
///   lässt (brcc32/cgrc), prüft nur der Compiler.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.DeliveryPage;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage;

type
  TAtlasDeliveryPage = class(TInterfacedObject, IAtlasDeliveryPage)
  public const
    /// <summary>Seitenlängen, die ein Programmsymbol enthalten soll.</summary>
    cIconSizes: array[0..3] of Integer = (16, 32, 48, 256);
  public
    /// <summary>Seitenlängen der Bilder einer .ico (Breite 0 = 256); leer, wenn ABytes keine .ico ist.</summary>
    class function IcoSizes(const ABytes: TBytes): TArray<Integer>; static;
    /// <summary>Soll-Größen (cIconSizes), die ASizes nicht enthält, aufsteigend.</summary>
    class function MissingIconSizes(const ASizes: TArray<Integer>): TArray<Integer>; static;
    /// <summary>Ressourcen eines .rc-Texts, die mit gleichem Typ und Namen mehrfach stehen, als "TYP NAME" (Name in
    /// Großschreibung), jede einmal.</summary>
    class function DuplicateResources(const AText: string): TArray<string>; static;
    /// <inheritdoc/>
    function ParseChecks(const AText: string): TAtlasDeliveryPoints;
    /// <inheritdoc/>
    function CompileProject(const AOptions: TAtlasReleaseOptions): TAtlasCompileProject;
    /// <inheritdoc/>
    procedure ReadResources(const AProjectFile: string; var AInput: TAtlasDeliveryPageInput);
    /// <inheritdoc/>
    function Evaluate(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRows;
    /// <inheritdoc/>
    function Overall(const ARows: TAtlasDeliveryRows): TAtlasDeliveryLight;
  end;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.DeliveryPageProject;

const
  cIcoHeader = 6;
  cIcoEntry = 16;
  cIcoType = 1;
  /// <summary>Lage der Felder im Kopf einer .ico: Reserviert (2 Bytes), Typ (2), Zahl der Bilder (2).</summary>
  cReservedAt = 0;
  cTypeAt = 2;
  cCountAt = 4;
  cByteBits = 8;
  cListSeparator = ', ';
  cDetailSeparator = '; ';
  cFullSize = 256;
  /// <summary>Typen, die eine Ressourcenzeile "Name TYP Datei" einleiten.</summary>
  cResourceTypes: array[0..8] of string = ('ICON', 'BITMAP', 'CURSOR', 'RCDATA', 'FONT', 'WAVE', 'AVI', 'MESSAGETABLE',
    'VERSIONINFO');
  cPointNames: array[TAtlasDeliveryPoint] of string = ('release', 'version', 'manifest', 'icon', 'resources',
    'deployment');
  cOffPrefix = '-';
  cComment = '//';
  cPreprocessor = '#';

class function TAtlasDeliveryPage.IcoSizes(const ABytes: TBytes): TArray<Integer>;
var
  mCount, mIndex, mWidth: Integer;
begin
  Result := nil;
  if (Length(ABytes) < cIcoHeader) or (ABytes[cReservedAt] <> 0) or (ABytes[cReservedAt + 1] <> 0) or
    (ABytes[cTypeAt] <> cIcoType) or (ABytes[cTypeAt + 1] <> 0) then
  begin
    Exit;
  end;
  mCount := ABytes[cCountAt] or (ABytes[cCountAt + 1] shl cByteBits);
  if Length(ABytes) < cIcoHeader + cIcoEntry * mCount then
  begin
    Exit;
  end;
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    mWidth := ABytes[cIcoHeader + cIcoEntry * mIndex];
    if mWidth = 0 then
    begin
      mWidth := cFullSize;
    end;
    Result[mIndex] := mWidth;
  end;
end;

class function TAtlasDeliveryPage.MissingIconSizes(const ASizes: TArray<Integer>): TArray<Integer>;
var
  mWanted, mSize: Integer;
  mFound: Boolean;
begin
  Result := nil;
  for mWanted in cIconSizes do
  begin
    mFound := False;
    for mSize in ASizes do
    begin
      mFound := mFound or (mSize = mWanted);
    end;
    if not mFound then
    begin
      Result := Result + [mWanted];
    end;
  end;
end;

/// <summary>"TYP NAME" der Ressourcenzeile ALine; '' für alles andere.</summary>
function ResourceKey(const ALine: string): string;
var
  mWords: TArray<string>;
begin
  Result := '';
  if StartsStr(cComment, ALine) or StartsStr(cPreprocessor, ALine) then
  begin
    Exit;
  end;
  mWords := ALine.Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
  if (Length(mWords) >= 2) and MatchText(mWords[1], cResourceTypes) then
  begin
    Result := UpperCase(mWords[1]) + ' ' + UpperCase(mWords[0]);
  end;
end;

class function TAtlasDeliveryPage.DuplicateResources(const AText: string): TArray<string>;
var
  mSeen: TDictionary<string, Boolean>;
  mLine, mKey: string;
begin
  Result := nil;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mLine in AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]) do
    begin
      mKey := ResourceKey(Trim(mLine));
      if mKey = '' then
      begin
        Continue;
      end;
      if not mSeen.ContainsKey(mKey) then
      begin
        mSeen.Add(mKey, False);
      end
      else if not mSeen[mKey] then
      begin
        mSeen[mKey] := True;
        Result := Result + [mKey];
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

/// <summary>Punkt mit dem Namen AName; False, wenn es keinen gibt.</summary>
function PointNamed(const AName: string; out APoint: TAtlasDeliveryPoint): Boolean;
var
  mPoint: TAtlasDeliveryPoint;
begin
  Result := False;
  APoint := Low(TAtlasDeliveryPoint);
  for mPoint := Low(TAtlasDeliveryPoint) to High(TAtlasDeliveryPoint) do
  begin
    if SameText(AName, cPointNames[mPoint]) then
    begin
      APoint := mPoint;
      Exit(True);
    end;
  end;
end;

function TAtlasDeliveryPage.ParseChecks(const AText: string): TAtlasDeliveryPoints;
var
  mItem, mName: string;
  mPoint: TAtlasDeliveryPoint;
  mOnly: TAtlasDeliveryPoints;
  mOff: TAtlasDeliveryPoints;
begin
  mOnly := [];
  mOff := [];
  for mItem in AText.Split([',', ';']) do
  begin
    mName := Trim(mItem);
    if StartsStr(cOffPrefix, mName) then
    begin
      if PointNamed(Trim(Copy(mName, Length(cOffPrefix) + 1, MaxInt)), mPoint) then
      begin
        Include(mOff, mPoint);
      end;
    end
    else if PointNamed(mName, mPoint) then
    begin
      Include(mOnly, mPoint);
    end;
  end;
  Result := mOnly;
  if mOnly = [] then
  begin
    Result := [Low(TAtlasDeliveryPoint)..High(TAtlasDeliveryPoint)];
  end;
  Result := Result - mOff;
end;

/// <summary>Text der Datei AFileName; False, wenn sie sich nicht lesen lässt.</summary>
function ReadText(const AFileName: string; out AText: string): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := TAtlasTextFile.TryReadAllBytes(AFileName, mBytes);
  if Result then
  begin
    AText := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

/// <summary>Pfad einer Datei der .dproj: relativ zum Projektordner, sonst wie angegeben.</summary>
function ProjectPath(const AProjectFile, AName: string): string;
begin
  Result := StringReplace(AName, '/', PathDelim, [rfReplaceAll]);
  if not TPath.IsPathRooted(Result) then
  begin
    Result := ExtractFilePath(AProjectFile) + Result;
  end;
end;

function TAtlasDeliveryPage.CompileProject(const AOptions: TAtlasReleaseOptions): TAtlasCompileProject;
var
  mFolder: string;
begin
  Result := Default(TAtlasCompileProject);
  Result.FileName := AOptions.Project;
  Result.Configuration := AOptions.Configuration;
  Result.Platform := AOptions.Platform;
  if AOptions.OutputFolder <> '' then
  begin
    mFolder := TAtlasReleaseGuard.ResolveFolder(AOptions.OutputFolder, AOptions.Configuration, AOptions.Platform);
    Result.OutputFile := ProjectPath(AOptions.Project, mFolder) + PathDelim +
      ChangeFileExt(ExtractFileName(AOptions.Project), '.exe');
  end;
end;

procedure TAtlasDeliveryPage.ReadResources(const AProjectFile: string; var AInput: TAtlasDeliveryPageInput);
var
  mDproj, mIcon, mScript: string;
  mFile: TAtlasResourceFile;
begin
  if not ReadText(AProjectFile, mDproj) then
  begin
    Exit;
  end;
  mIcon := TAtlasDeliveryPageProject.IconFile(mDproj);
  if mIcon <> '' then
  begin
    AInput.IconKnown := TAtlasTextFile.TryReadAllBytes(ProjectPath(AProjectFile, mIcon), AInput.IconBytes);
  end;
  AInput.ResourcesKnown := True;
  for mScript in TAtlasDeliveryPageProject.ResourceScripts(mDproj) do
  begin
    // Erst ProjectPath: ExtractFileName trennt unter Windows nicht an „/“.
    mFile.FileName := ExtractFileName(ProjectPath(AProjectFile, mScript));
    if ReadText(ProjectPath(AProjectFile, mScript), mFile.Text) then
    begin
      AInput.Resources := AInput.Resources + [mFile];
    end;
  end;
end;

function Row(APoint: TAtlasDeliveryPoint; ALight: TAtlasDeliveryLight; ACount: Integer;
  const ADetail: string): TAtlasDeliveryRow;
begin
  Result := Default(TAtlasDeliveryRow);
  Result.Point := APoint;
  Result.Light := ALight;
  Result.Count := ACount;
  Result.Detail := ADetail;
end;

/// <summary>Zu welchem Punkt gehört ein Verstoß des Release-Wächters?</summary>
function PointOf(AIssue: TAtlasReleaseIssue): TAtlasDeliveryPoint;
begin
  case AIssue of
    TAtlasReleaseIssue.VersionMissing, TAtlasReleaseIssue.VersionUnchanged, TAtlasReleaseIssue.VersionMismatch:
      Result := TAtlasDeliveryPoint.Version;
    TAtlasReleaseIssue.DpiUnaware:
      Result := TAtlasDeliveryPoint.Manifest;
  else
    Result := TAtlasDeliveryPoint.Release;
  end;
end;

/// <summary>Nur ein Hinweis, kein Verstoß: eine unveränderte Version, ein Programm ohne DPI-Unterstützung und alles,
/// was der Wächter nie blockiert (keine Antwort zur Stückliste oder zu Schwachstellen, #4569).</summary>
function IsHint(const AFinding: TAtlasReleaseFinding): Boolean;
begin
  Result := (AFinding.Issue in [TAtlasReleaseIssue.VersionUnchanged, TAtlasReleaseIssue.DpiUnaware]) or
    (Length(TAtlasReleaseGuard.Blocking([AFinding])) = 0);
end;

/// <summary>Ampel nach Zahl der Befunde und Zahl der Hinweise darunter: ohne Befund grün, nur Hinweise gelb, sonst
/// rot.</summary>
function LightOf(ACount, AHints: Integer): TAtlasDeliveryLight;
begin
  if ACount = 0 then
  begin
    Result := TAtlasDeliveryLight.Green;
  end
  else if ACount = AHints then
  begin
    Result := TAtlasDeliveryLight.Yellow;
  end
  else
  begin
    Result := TAtlasDeliveryLight.Red;
  end;
end;

/// <summary>Zeile eines Punkts der Optionen des Release-Wächters.</summary>
function ReleaseRow(APoint: TAtlasDeliveryPoint; const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mFinding: TAtlasReleaseFinding;
  mCount, mHints: Integer;
begin
  mCount := 0;
  mHints := 0;
  for mFinding in AInput.Release do
  begin
    if PointOf(mFinding.Issue) = APoint then
    begin
      Inc(mCount);
      Inc(mHints, Ord(IsHint(mFinding)));
    end;
  end;
  Result := Row(APoint, LightOf(mCount, mHints), mCount, '');
end;

function IconRow(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mSizes, mMissing: TArray<Integer>;
  mSize: Integer;
  mTexts: TArray<string>;
begin
  mSizes := TAtlasDeliveryPage.IcoSizes(AInput.IconBytes);
  if Length(mSizes) = 0 then
  begin
    Exit(Row(TAtlasDeliveryPoint.Icon, TAtlasDeliveryLight.Red, 1, ''));
  end;
  mMissing := TAtlasDeliveryPage.MissingIconSizes(mSizes);
  mTexts := nil;
  for mSize in mMissing do
  begin
    mTexts := mTexts + [IntToStr(mSize)];
  end;
  Result := Row(TAtlasDeliveryPoint.Icon, LightOf(Length(mMissing), Length(mMissing)), Length(mMissing),
    string.Join(cListSeparator, mTexts));
  if Length(mMissing) > 0 then
  begin
    Result.Light := TAtlasDeliveryLight.Yellow;
  end;
end;

function ResourcesRow(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mFile: TAtlasResourceFile;
  mKey: string;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mFile in AInput.Resources do
  begin
    for mKey in TAtlasDeliveryPage.DuplicateResources(mFile.Text) do
    begin
      mTexts := mTexts + [mFile.FileName + ': ' + mKey];
    end;
  end;
  Result := Row(TAtlasDeliveryPoint.Resources, LightOf(Length(mTexts), 0), Length(mTexts),
    string.Join(cDetailSeparator, mTexts));
end;

function DeploymentRow(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mFinding: TAtlasDeliveryFinding;
  mTexts: TArray<string>;
begin
  mTexts := nil;
  for mFinding in AInput.Deployment do
  begin
    if mFinding.Value <> '' then
    begin
      mTexts := mTexts + [mFinding.Value];
    end;
  end;
  Result := Row(TAtlasDeliveryPoint.Deployment, LightOf(Length(AInput.Deployment), 0), Length(AInput.Deployment),
    string.Join(cListSeparator, mTexts));
end;

function KnownOf(APoint: TAtlasDeliveryPoint; const AInput: TAtlasDeliveryPageInput): Boolean;
begin
  case APoint of
    TAtlasDeliveryPoint.Icon:
      Result := AInput.IconKnown;
    TAtlasDeliveryPoint.Resources:
      Result := AInput.ResourcesKnown;
    TAtlasDeliveryPoint.Deployment:
      Result := AInput.DeploymentKnown;
  else
    Result := AInput.ReleaseKnown;
  end;
end;

function TAtlasDeliveryPage.Evaluate(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRows;
var
  mPoint: TAtlasDeliveryPoint;
begin
  SetLength(Result, Ord(High(TAtlasDeliveryPoint)) + 1);
  for mPoint := Low(TAtlasDeliveryPoint) to High(TAtlasDeliveryPoint) do
  begin
    if not (mPoint in AInput.Checks) then
    begin
      Result[Ord(mPoint)] := Row(mPoint, TAtlasDeliveryLight.Off, 0, '');
    end
    else if not KnownOf(mPoint, AInput) then
    begin
      Result[Ord(mPoint)] := Row(mPoint, TAtlasDeliveryLight.Unknown, 0, '');
    end
    else
    begin
      case mPoint of
        TAtlasDeliveryPoint.Icon:
          Result[Ord(mPoint)] := IconRow(AInput);
        TAtlasDeliveryPoint.Resources:
          Result[Ord(mPoint)] := ResourcesRow(AInput);
        TAtlasDeliveryPoint.Deployment:
          Result[Ord(mPoint)] := DeploymentRow(AInput);
      else
        Result[Ord(mPoint)] := ReleaseRow(mPoint, AInput);
      end;
    end;
  end;
end;

function TAtlasDeliveryPage.Overall(const ARows: TAtlasDeliveryRows): TAtlasDeliveryLight;
var
  mRow: TAtlasDeliveryRow;
  mAny: Boolean;
begin
  mAny := False;
  Result := TAtlasDeliveryLight.Green;
  for mRow in ARows do
  begin
    if mRow.Light = TAtlasDeliveryLight.Off then
    begin
      Continue;
    end;
    mAny := mAny or (mRow.Light <> TAtlasDeliveryLight.Unknown);
    if (mRow.Light <> TAtlasDeliveryLight.Unknown) and (Ord(mRow.Light) > Ord(Result)) then
    begin
      Result := mRow.Light;
    end;
  end;
  if not mAny then
  begin
    Result := TAtlasDeliveryLight.Off;
    for mRow in ARows do
    begin
      if mRow.Light = TAtlasDeliveryLight.Unknown then
      begin
        Result := TAtlasDeliveryLight.Unknown;
      end;
    end;
  end;
end;

end.
