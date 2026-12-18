/// <summary>Schreiben einzelner Felder der Projekt-Zusammenfassung: Zeiten in UTC, unbekannte Felder bleiben
/// erhalten.</summary>
/// <remarks>
/// Schreiben einzelner Felder der Projekt-Zusammenfassung (#592), ohne VCL und
/// Open Tools API: Zeiten in UTC ("2026-10-15T09:30:00Z") und unbekannte
/// Felder, die beim Schreiben erhalten bleiben. Gelesen wird mit TJsonRead
/// (Atlas.Text.Json). Genutzt von Atlas.Plugin.Projects.Summary und ihren
/// Abschnitten (Atlas.Plugin.Projects.Summary.Sections); ReplaceSection setzt die
/// Abschnitte ein, die Module selbst führen.
/// </remarks>
unit Atlas.Plugin.Projects.Summary.Json;

interface

uses
  System.JSON,
  Atlas.Plugin.Projects.Contract.Summary;

const
  /// <summary>Reihen mit einer Nachkommastelle in der Datei; die übrigen sind ganze Zahlen.</summary>
  cSummaryTrendDecimals: array[TAtlasTrendSeries] of Boolean = (False, False, False, True, True);

/// <summary>Unbekannte Felder aus AOriginal (darf nil sein) an ATarget anhängen.</summary>
procedure KeepUnknown(ATarget, AOriginal: TJSONObject; const AKeys: array of string);
/// <summary>Text der Zusammenfassung ARaw mit ASection als Abschnitt AName; ein vorhandener Abschnitt AName
/// fällt weg, alle übrigen Felder bleiben in ihrer Reihenfolge. ASection gehört danach der Funktion; nil
/// entfernt den Abschnitt. Ungültiges ARaw gilt als leeres Objekt.</summary>
function ReplaceSection(const ARaw, AName: string; ASection: TJSONObject): string;
/// <summary>Zeit AUtc als Feld AName; nichts bei 0.</summary>
procedure AddTime(AObject: TJSONObject; const AName: string; AUtc: TDateTime);
/// <summary>UTC als "2026-10-15T09:30:00Z"; '' bei 0.</summary>
function SummaryTimeText(AUtc: TDateTime): string;
/// <summary>Umkehrung von SummaryTimeText; Bruchteile und Zeitzone "Z" erlaubt; 0 bei ungültigem Text.</summary>
function SummaryTimeOf(const AText: string): TDateTime;
/// <summary>Schlüssel eines Projektpfads: getrimmt, „/“ als „\“, a–z groß (Pfade unter Windows ohne Rücksicht
/// auf Groß- und Kleinschreibung).</summary>
function SummaryNormalizedPath(const AProject: string): string;
/// <summary>16 Hexziffern (FNV-1a 64 über den normierten Pfad).</summary>
function SummaryKeyOf(const AProject: string): string;
/// <summary>AFolder\&lt;schlüssel&gt;.json; AFolder ist der Ordner "projects"
/// (%LOCALAPPDATA%\Atlas\projects).</summary>
function SummaryFileFor(const AFolder, AProject: string): string;
/// <summary>Liegt AFileName in AFolder oder darunter? Groß- und Kleinschreibung egal, „/“ wie „\“; False, wenn
/// eins von beiden leer ist.</summary>
function SummaryInFolder(const AFileName, AFolder: string): Boolean;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Text.Timestamps;

procedure KeepUnknown(ATarget, AOriginal: TJSONObject; const AKeys: array of string);
var
  mIndex: Integer;
  mPair: TJSONPair;
begin
  if AOriginal = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to AOriginal.Count - 1 do
  begin
    mPair := AOriginal.Pairs[mIndex];
    if not MatchStr(mPair.JsonString.Value, AKeys) then
    begin
      ATarget.AddPair(mPair.JsonString.Value, TJSONValue(mPair.JsonValue.Clone));
    end;
  end;
end;

function ReplaceSection(const ARaw, AName: string; ASection: TJSONObject): string;
var
  mOriginal, mRoot, mSection: TJSONObject;
begin
  mSection := ASection;
  mOriginal := nil;
  mRoot := TJSONObject.Create;
  try
    mOriginal := TJsonRead.ParseObject(ARaw);
    KeepUnknown(mRoot, mOriginal, [AName]);
    if mSection <> nil then
    begin
      mRoot.AddPair(AName, mSection);
      mSection := nil;
    end;
    Result := mRoot.ToJSON;
  finally
    mSection.Free;
    mRoot.Free;
    mOriginal.Free;
  end;
end;

procedure AddTime(AObject: TJSONObject; const AName: string; AUtc: TDateTime);
begin
  if AUtc > 0 then
  begin
    AObject.AddPair(AName, SummaryTimeText(AUtc));
  end;
end;

function SummaryTimeText(AUtc: TDateTime): string;
var
  mYear, mMonth, mDay, mHour, mMinute, mSecond, mMSec: Word;
begin
  Result := '';
  if AUtc <= 0 then
  begin
    Exit;
  end;
  DecodeDate(AUtc, mYear, mMonth, mDay);
  DecodeTime(AUtc, mHour, mMinute, mSecond, mMSec);
  Result := System.SysUtils.Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2dZ', [mYear, mMonth, mDay, mHour, mMinute, mSecond]);
end;

function SummaryTimeOf(const AText: string): TDateTime;
begin
  Result := TTextTimestamp.ParseOrZero(AText);
end;

function SummaryNormalizedPath(const AProject: string): string;
var
  mIndex: Integer;
begin
  Result := Trim(AProject);
  for mIndex := 1 to Length(Result) do
  begin
    if Result[mIndex] = '/' then
    begin
      Result[mIndex] := '\';
    end
    else if CharInSet(Result[mIndex], ['a'..'z']) then
    begin
      Result[mIndex] := UpCase(Result[mIndex]);
    end;
  end;
end;

// FNV-1a rechnet modulo 2^64: die Überlaufprüfung ist nur hier aus, danach wie vorher (#972).
{$IFOPT Q+}{$DEFINE ATLAS_HASH_UEBERLAUF}{$Q-}{$ENDIF}
function SummaryKeyOf(const AProject: string): string;
const
  // Startwert $CBF29CE484222325 in zwei Hälften: Als ein Literal liegt er über High(Int64), FPC lehnt ihn mit
  // Bereichsprüfung ab.
  cOffsetHigh: UInt64 = $CBF29CE4;
  cOffsetLow: UInt64 = $84222325;
  cHalfBits = 32;
  cPrime: UInt64 = $00000100000001B3;
var
  mText: string;
  mHash: UInt64;
  mIndex: Integer;
  mUnit_: Word;
begin
  mText := SummaryNormalizedPath(AProject);
  mHash := (cOffsetHigh shl cHalfBits) or cOffsetLow;
  for mIndex := 1 to Length(mText) do
  begin
    // UTF-16-Einheit als zwei Bytes, das niedrige zuerst.
    mUnit_ := Ord(mText[mIndex]);
    mHash := (mHash xor Lo(mUnit_)) * cPrime;
    mHash := (mHash xor Hi(mUnit_)) * cPrime;
  end;
  // Alle Stellen, klein geschrieben.
  Result := LowerCase(IntToHex(mHash, SizeOf(mHash) * 2));
end;
{$IFDEF ATLAS_HASH_UEBERLAUF}{$Q+}{$UNDEF ATLAS_HASH_UEBERLAUF}{$ENDIF}

function SummaryFileFor(const AFolder, AProject: string): string;
begin
  Result := IncludeTrailingPathDelimiter(AFolder) + SummaryKeyOf(AProject) + '.json';
end;

function SummaryInFolder(const AFileName, AFolder: string): Boolean;
var
  mFolder, mFileName: string;
begin
  mFolder := StringReplace(Trim(AFolder), '/', '\', [rfReplaceAll]);
  mFileName := StringReplace(Trim(AFileName), '/', '\', [rfReplaceAll]);
  if (mFolder = '') or (mFileName = '') then
  begin
    Exit(False);
  end;
  if mFolder[Length(mFolder)] <> '\' then
  begin
    mFolder := mFolder + '\';
  end;
  Result := SameText(Copy(mFileName, 1, Length(mFolder)), mFolder);
end;

end.
