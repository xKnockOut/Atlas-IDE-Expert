unit Atlas.IDE.BuildPipeline.Pipeline.DeliveryPage;

// Seite „Auslieferung“ (#2661) ohne IDE: fasst Release-Wächter (#533, #2301, #2642), Bereitstellung (#2659), Symbol
// und Ressourcen zu einer Ampel je Punkt zusammen. Was die IDE liefert (Optionen, Dateien), reicht das Hosting
// herein; hier liegen nur die Entscheidungen, testbar ohne IDE.
// - Release, Version und Manifest teilen sich die Verstöße des Release-Wächters; die Version prüft versionMatches
//   (Fehlt, Unverändert, Abweichung), das Manifest die DPI-Einstellung.
// - Symbol: Die .ico soll 16, 32, 48 und 256 Pixel enthalten; fehlt eine Größe, ist der Punkt gelb, ist die Datei
//   keine .ico, rot.
// - Ressourcen: Namen in .rc-Dateien, die mit gleichem Typ doppelt vorkommen, sind rot. Ob das Skript sich
//   übersetzen lässt (brcc32/cgrc), prüft nur der Compiler.

interface

uses
  System.SysUtils,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.DeliveryPage;

type
  TAtlasDeliveryPage = class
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
    /// <summary>Eingeschaltete Punkte aus buildPipeline.delivery.checks: Namen durch Komma schalten ein, "-Name" aus;
    /// leer = alle. Namen: release, version, manifest, icon, resources, deployment (Groß-/Kleinschreibung egal);
    /// nennt die Liste nur Namen, gelten genau diese.</summary>
    class function ParseChecks(const AText: string): TAtlasDeliveryPoints; static;
    /// <summary>Zeilen der Seite, eine je Punkt.</summary>
    class function Evaluate(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRows; static;
    /// <summary>Schlimmste Ampel der Zeilen, ohne abgeschaltete und unbekannte; Off, wenn nichts eingeschaltet ist,
    /// Unknown, wenn alles unbekannt ist.</summary>
    class function Overall(const ARows: TAtlasDeliveryRows): TAtlasDeliveryLight; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

const
  cIcoHeader = 6;
  cIcoEntry = 16;
  cIcoType = 1;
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
  if (Length(ABytes) < cIcoHeader) or (ABytes[0] <> 0) or (ABytes[1] <> 0) or (ABytes[2] <> cIcoType) or
    (ABytes[3] <> 0) then
  begin
    Exit;
  end;
  mCount := ABytes[4] or (ABytes[5] shl 8);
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

class function TAtlasDeliveryPage.ParseChecks(const AText: string): TAtlasDeliveryPoints;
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

/// <summary>Nur ein Hinweis, kein Verstoß: eine unveränderte Version, ein Programm ohne DPI-Unterstützung.</summary>
function IsHint(AIssue: TAtlasReleaseIssue): Boolean;
begin
  Result := AIssue in [TAtlasReleaseIssue.VersionUnchanged, TAtlasReleaseIssue.DpiUnaware];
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
      Inc(mHints, Ord(IsHint(mFinding.Issue)));
    end;
  end;
  Result := Row(APoint, LightOf(mCount, mHints), mCount, '');
end;

function IconRow(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mSizes, mMissing: TArray<Integer>;
  mSize: Integer;
  mText: string;
begin
  mSizes := TAtlasDeliveryPage.IcoSizes(AInput.IconBytes);
  if Length(mSizes) = 0 then
  begin
    Exit(Row(TAtlasDeliveryPoint.Icon, TAtlasDeliveryLight.Red, 1, ''));
  end;
  mMissing := TAtlasDeliveryPage.MissingIconSizes(mSizes);
  mText := '';
  for mSize in mMissing do
  begin
    mText := mText + IfThen(mText = '', '', ', ') + IntToStr(mSize);
  end;
  Result := Row(TAtlasDeliveryPoint.Icon, LightOf(Length(mMissing), Length(mMissing)), Length(mMissing), mText);
  if Length(mMissing) > 0 then
  begin
    Result.Light := TAtlasDeliveryLight.Yellow;
  end;
end;

function ResourcesRow(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mFile: TAtlasResourceFile;
  mKey, mText: string;
  mCount: Integer;
begin
  mCount := 0;
  mText := '';
  for mFile in AInput.Resources do
  begin
    for mKey in TAtlasDeliveryPage.DuplicateResources(mFile.Text) do
    begin
      Inc(mCount);
      mText := mText + IfThen(mText = '', '', '; ') + mFile.FileName + ': ' + mKey;
    end;
  end;
  Result := Row(TAtlasDeliveryPoint.Resources, LightOf(mCount, 0), mCount, mText);
end;

function DeploymentRow(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRow;
var
  mFinding: TAtlasDeliveryFinding;
  mText: string;
begin
  mText := '';
  for mFinding in AInput.Deployment do
  begin
    if mFinding.Value <> '' then
    begin
      mText := mText + IfThen(mText = '', '', ', ') + mFinding.Value;
    end;
  end;
  Result := Row(TAtlasDeliveryPoint.Deployment, LightOf(Length(AInput.Deployment), 0), Length(AInput.Deployment),
    mText);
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

class function TAtlasDeliveryPage.Evaluate(const AInput: TAtlasDeliveryPageInput): TAtlasDeliveryRows;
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

class function TAtlasDeliveryPage.Overall(const ARows: TAtlasDeliveryRows): TAtlasDeliveryLight;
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
