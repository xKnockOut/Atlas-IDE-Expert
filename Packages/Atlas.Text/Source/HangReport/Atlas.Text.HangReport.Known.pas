unit Atlas.Text.HangReport.Known;

// Bekannte Ursachen von Hängern (#3636): lädt und prüft known-hangs.json (Format 1), die jedes Release mitbringt
// (Setup/known-hangs.json). Ein Eintrag beschreibt, woran man eine Ursache erkennt (Aktion von Atlas, Routinen in
// den Atlas-Rahmen, Modul eines fremden Rahmens), wo sie liegt (Atlas, IDE, Umgebung), das Issue, die Version mit
// dem Fix und die Erklärung auf Deutsch und Englisch. Eine kaputte oder fehlende Datei ist kein Fehler: Parse gibt
// Valid = False mit einem Grund, die Auswertung läuft dann ohne Urteile. Tools/Check-KnownHangs.ps1 prüft dasselbe
// im Build, damit ein Release keine kaputte Datei mitbringt.

interface

uses
  Atlas.Text.HangReport.Contract;

type
  TKnownHangsFile = class
  public const
    /// <summary>Fassung des Formats, die dieser Leser kennt.</summary>
    cFormat = 1;
    /// <summary>Mehr Einträge nimmt der Leser nicht an.</summary>
    cMaxEntries = 500;
    /// <summary>Längster Text (Titel, Erklärung) eines Eintrags.</summary>
    cMaxText = 2000;
  public
    /// <summary>Lädt AJson; Valid = False (mit Problem) bei leerem Text, kaputtem JSON, falschem Format oder
    /// einem fehlerhaften Eintrag. Items bleibt dann leer.</summary>
    class function Parse(const AJson: string): TKnownHangs; static;
    /// <summary>Modul eines Rahmens als Schlüssel: kleingeschrieben, ohne Endung (.bpl, .dll, …) und ohne eine
    /// angehängte dreistellige IDE-Versionsnummer (vclactnband290.bpl → vclactnband); user32.dll bleibt user32.
    /// </summary>
    class function ModuleKey(const AModule: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Updates;

const
  cExtensions: array[0..6] of string = ('.bpl', '.dll', '.exe', '.ocx', '.dcp', '.drv', '.sys');
  cVersionDigits = 3;

/// <summary>Ergebnis ohne Einträge und mit Grund.</summary>
function Invalid(const AProblem: string): TKnownHangs;
begin
  Result := Default(TKnownHangs);
  Result.Problem := AProblem;
end;

function IsId(const AId: string): Boolean;
var
  mIndex: Integer;
begin
  Result := AId <> '';
  for mIndex := 1 to Length(AId) do
  begin
    Result := Result and (CharInSet(AId[mIndex], ['a'..'z', '0'..'9']) or ((AId[mIndex] = '-') and (mIndex > 1)));
  end;
end;

/// <summary>AObject.AName als Liste von Zeichenketten; AOk = False, wenn der Wert kein Array aus nicht leeren
/// Zeichenketten ist. Fehlt der Name, ist die Liste leer und AOk True.</summary>
function StringList(AObject: TJSONObject; const AName: string; out AOk: Boolean): TArray<string>;
var
  mValue: TJSONValue;
  mItem: TJSONValue;
  mList: TList<string>;
begin
  Result := nil;
  AOk := True;
  mValue := TJsonRead.Value(AObject, AName);
  if mValue = nil then
  begin
    Exit;
  end;
  AOk := mValue is TJSONArray;
  if not AOk then
  begin
    Exit;
  end;
  mList := TList<string>.Create;
  try
    for mItem in TJSONArray(mValue) do
    begin
      AOk := AOk and TJsonRead.IsString(mItem) and (Trim(mItem.Value) <> '');
      if AOk then
      begin
        mList.Add(Trim(mItem.Value));
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
  end;
end;

/// <summary>Gelesene Texte eines Eintrags: Titel und Erklärung auf Deutsch und Englisch, je nicht leer.</summary>
function ReadTexts(AObject: TJSONObject; var AItem: TKnownHang): string;
begin
  AItem.TitleDe := TJsonRead.TrimmedText(AObject, 'title');
  AItem.TitleEn := TJsonRead.TrimmedText(AObject, 'titleEn');
  AItem.ExplanationDe := TJsonRead.TrimmedText(AObject, 'explanation');
  AItem.ExplanationEn := TJsonRead.TrimmedText(AObject, 'explanationEn');
  Result := '';
  if (AItem.TitleDe = '') or (AItem.TitleEn = '') then
  begin
    Result := 'title and titleEn are required';
  end
  else if (AItem.ExplanationDe = '') or (AItem.ExplanationEn = '') then
  begin
    Result := 'explanation and explanationEn are required';
  end
  else if (Length(AItem.TitleDe) > TKnownHangsFile.cMaxText) or (Length(AItem.TitleEn) > TKnownHangsFile.cMaxText) or
    (Length(AItem.ExplanationDe) > TKnownHangsFile.cMaxText) or
    (Length(AItem.ExplanationEn) > TKnownHangsFile.cMaxText) then
  begin
    Result := 'a text is longer than ' + IntToStr(TKnownHangsFile.cMaxText) + ' characters';
  end;
end;

/// <summary>Herkunft nach Name; '' ergibt Atlas. False bei unbekanntem Namen.</summary>
function TryOrigin(const AName: string; out AOrigin: THangOrigin): Boolean;
begin
  Result := True;
  AOrigin := THangOrigin.Atlas;
  if SameText(AName, 'ide') then
  begin
    AOrigin := THangOrigin.Ide;
  end
  else if SameText(AName, 'environment') then
  begin
    AOrigin := THangOrigin.Environment;
  end
  else if (AName <> '') and not SameText(AName, 'atlas') then
  begin
    Result := False;
  end;
end;

/// <summary>Issue und Fix-Version eines Eintrags; '' wenn gültig, sonst der Grund.</summary>
function ReadReferences(AObject: TJSONObject; var AItem: TKnownHang): string;
var
  mIssue: Int64;
  mValue: TJSONValue;
begin
  Result := '';
  if (TJsonRead.Value(AObject, 'issue') <> nil) and
    (not TJsonRead.TryInt64(AObject, 'issue', mIssue) or (mIssue <= 0) or (mIssue > MaxInt)) then
  begin
    Result := 'issue must be a positive number';
  end
  else if TJsonRead.Value(AObject, 'issue') <> nil then
  begin
    AItem.Issue := Integer(mIssue);
  end;
  mValue := TJsonRead.Value(AObject, 'fixedIn');
  if mValue = nil then
  begin
    Exit;
  end;
  if not TJsonRead.IsString(mValue) or not TUpdateVersions.IsValidVersion(Trim(mValue.Value)) then
  begin
    Result := 'fixedIn must be a version';
  end
  else if AItem.Origin <> THangOrigin.Atlas then
  begin
    Result := 'fixedIn only fits origin atlas';
  end;
  AItem.FixedIn := Trim(mValue.Value);
end;

/// <summary>Ein Eintrag; '' wenn gültig, sonst der Grund. AIds sammelt die bisherigen Kennungen.</summary>
function ReadItem(AObject: TJSONObject; AIds: TList<string>; out AItem: TKnownHang): string;
var
  mOk: Boolean;
begin
  AItem := Default(TKnownHang);
  AItem.Id := TJsonRead.TrimmedText(AObject, 'id');
  Result := '';
  if not IsId(AItem.Id) then
  begin
    Result := 'id must be lower-case letters, digits and hyphens';
  end
  else if AIds.Contains(AItem.Id) then
  begin
    Result := 'duplicate id ' + AItem.Id;
  end
  else if not TryOrigin(TJsonRead.TrimmedText(AObject, 'origin'), AItem.Origin) then
  begin
    Result := 'unknown origin';
  end;
  if Result <> '' then
  begin
    Exit;
  end;
  AIds.Add(AItem.Id);
  AItem.Activity := TJsonRead.TrimmedText(AObject, 'activity');
  AItem.Module := TKnownHangsFile.ModuleKey(TJsonRead.TrimmedText(AObject, 'module'));
  AItem.Routines := StringList(AObject, 'routines', mOk);
  if not mOk then
  begin
    Result := 'routines must be a list of names';
  end
  else if (AItem.Activity = '') and (AItem.Module = '') and (Length(AItem.Routines) = 0) then
  begin
    Result := 'activity, routines or module is required';
  end;
  if Result = '' then
  begin
    Result := ReadReferences(AObject, AItem);
  end;
  if Result = '' then
  begin
    Result := ReadTexts(AObject, AItem);
  end;
end;

/// <summary>Alle Einträge von AList; Problem nennt den ersten fehlerhaften mit seiner Stelle.</summary>
function ReadItems(AList: TJSONArray): TKnownHangs;
var
  mIds: TList<string>;
  mItems: TList<TKnownHang>;
  mItem: TKnownHang;
  mIndex: Integer;
  mProblem: string;
begin
  Result := Default(TKnownHangs);
  mIds := TList<string>.Create;
  mItems := TList<TKnownHang>.Create;
  try
    for mIndex := 0 to AList.Count - 1 do
    begin
      if Result.Problem <> '' then
      begin
        Break;
      end;
      mProblem := 'must be an object';
      if AList.Items[mIndex] is TJSONObject then
      begin
        mProblem := ReadItem(TJSONObject(AList.Items[mIndex]), mIds, mItem);
      end;
      if mProblem = '' then
      begin
        mItems.Add(mItem);
      end
      else
      begin
        Result.Problem := Format('hangs[%d]: %s', [mIndex, mProblem]);
      end;
    end;
    if Result.Problem = '' then
    begin
      Result.Valid := True;
      Result.Items := mItems.ToArray;
    end;
  finally
    mItems.Free;
    mIds.Free;
  end;
end;

{ TKnownHangsFile }

class function TKnownHangsFile.Parse(const AJson: string): TKnownHangs;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
begin
  if Trim(AJson) = '' then
  begin
    Exit(Invalid('file missing or empty'));
  end;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    mList := TJsonRead.Items(mRoot, 'hangs');
    if mRoot = nil then
    begin
      Result := Invalid('not a JSON object');
    end
    else if TJsonRead.IntOr(mRoot, 'format', 0) <> cFormat then
    begin
      Result := Invalid('format ' + IntToStr(cFormat) + ' expected');
    end
    else if mList = nil then
    begin
      Result := Invalid('list "hangs" missing');
    end
    else if mList.Count > cMaxEntries then
    begin
      Result := Invalid('more than ' + IntToStr(cMaxEntries) + ' entries');
    end
    else
    begin
      Result := ReadItems(mList);
    end;
  finally
    mRoot.Free;
  end;
end;

class function TKnownHangsFile.ModuleKey(const AModule: string): string;
var
  mExtension: string;
  mDigits: Integer;
begin
  Result := LowerCase(Trim(AModule));
  for mExtension in cExtensions do
  begin
    if Result.EndsWith(mExtension) then
    begin
      Result := Copy(Result, 1, Length(Result) - Length(mExtension));
    end;
  end;
  mDigits := 0;
  while (mDigits < Length(Result)) and CharInSet(Result[Length(Result) - mDigits], ['0'..'9']) do
  begin
    Inc(mDigits);
  end;
  if (mDigits = cVersionDigits) and (Length(Result) > cVersionDigits) then
  begin
    Result := Copy(Result, 1, Length(Result) - mDigits);
  end;
end;

end.
