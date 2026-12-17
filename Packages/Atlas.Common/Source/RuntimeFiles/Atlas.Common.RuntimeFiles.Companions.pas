/// <summary>Begleitdateien bekannter Units (#573): Dateien wie midas.dll oder OpenSSL, die ein Programm neben der exe
/// braucht.</summary>
/// <remarks>
/// Begleitdateien bekannter Units (#573): Wer TClientDataSet ohne MidasLib, einen FireDAC-Treiber oder Indy mit SSL
/// einbindet, braucht dafür Dateien neben der exe (midas.dll, die Client-Bibliothek des Treibers, OpenSSL), ohne dass
/// sie irgendwo im Quelltext stehen. Eine mitgelieferte Tabelle kennt die häufigen Fälle; eine Datei
/// atlas-runtimefiles.json im Ordner des Projekts ergänzt sie:
///
///   { "companions": [ { "unit": "MyApp.Scanner*", "files": ["scanner.dll"], "unless": "MyApp.ScannerStatic",
///                       "platform": "Win32", "reason": "scanner driver" } ] }
///
/// Eigene Einträge stehen vor den mitgelieferten; je Dateiname zählt der erste Treffer. Der Name der Unit darf mit *
/// enden (ein Namensraum), "unless" nennt eine Unit, die die Datei überflüssig macht, "platform" Win32 oder
/// Win64.</remarks>
unit Atlas.Common.RuntimeFiles.Companions;

interface

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract;

type
  TRuntimeCompanions = class
  public const
    /// <summary>Name der Ergänzungsdatei im Ordner des Projekts.</summary>
    cExtensionFile = 'atlas-runtimefiles.json';
  public
    /// <summary>Die mitgelieferte Tabelle.</summary>
    class function Builtin: TArray<TRuntimeCompanion>; static;
    /// <summary>Liest eine Ergänzungsdatei; False mit Grund in AError bei unlesbarem JSON oder falschem Aufbau (ein
    /// Eintrag ohne unit oder files).</summary>
    class function Parse(const AJson: string; out AItems: TArray<TRuntimeCompanion>; out AError: string): Boolean;
      static;
    /// <summary>Dateien, die die Units AUnits für die Plattform APlatform (Win32, Win64) brauchen, nach der Tabelle
    /// ATable; Name, Art Bibliothek und der Grund "Unit (Grund)". Je Dateiname einmal, in der Reihenfolge der
    /// Tabelle.</summary>
    class function Find(const AUnits: TArray<string>; const APlatform: string;
      const ATable: TArray<TRuntimeCompanion>): TArray<TRuntimeFile>; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Localization.Texts,
  Atlas.Common.RuntimeFiles.Masks;

{$SCOPEDENUMS ON}

type
  TCompanionText = (Format, Entry);

const
  cTexts: array[TCompanionText] of TAtlasText = (
    (De: 'atlas-runtimefiles.json: erwartet {"companions": [ … ]}';
    En: 'atlas-runtimefiles.json: expected {"companions": [ … ]}'),
    (De: 'atlas-runtimefiles.json: Eintrag %d braucht "unit" und "files"';
    En: 'atlas-runtimefiles.json: entry %d needs "unit" and "files"'));

  cMidas = 'midas.dll';
  cSslReason = 'Indy OpenSSL';
  cFireDacReason = 'FireDAC driver client library';
  cDbxReason = 'DBX driver client library';

function Entry(const AUnit, AUnless, APlatform, AReason: string; const AFiles: array of string): TRuntimeCompanion;
var
  mFile: string;
begin
  Result := Default(TRuntimeCompanion);
  Result.UnitName := AUnit;
  Result.UnlessUnit := AUnless;
  Result.Platform := APlatform;
  Result.Reason := AReason;
  for mFile in AFiles do
  begin
    Result.Files := Result.Files + [mFile];
  end;
end;

/// <summary>Gehört AUnit zur Angabe APattern (gleicher Name oder Namensraum mit *)?</summary>
function UnitMatches(const AUnit, APattern: string): Boolean;
begin
  Result := TRuntimeFileMasks.Matches(AUnit, APattern);
end;

function HasUnit(const AUnits: TArray<string>; const APattern: string): Boolean;
var
  mUnit: string;
begin
  Result := False;
  for mUnit in AUnits do
  begin
    Result := Result or UnitMatches(mUnit, APattern);
  end;
end;

function FirstMatch(const AUnits: TArray<string>; const APattern: string): string;
var
  mUnit: string;
begin
  Result := '';
  for mUnit in AUnits do
  begin
    if (Result = '') and UnitMatches(mUnit, APattern) then
    begin
      Result := mUnit;
    end;
  end;
end;

function PlatformFits(const AEntry, ARequested: string): Boolean;
begin
  Result := (AEntry = '') or (ARequested = '') or SameText(AEntry, ARequested);
end;

function AlreadyListed(const AFound: TArray<TRuntimeFile>; const AName: string): Boolean;
var
  mFile: TRuntimeFile;
begin
  Result := False;
  for mFile in AFound do
  begin
    Result := Result or SameText(mFile.Name, AName);
  end;
end;

{ TRuntimeCompanions }

class function TRuntimeCompanions.Builtin: TArray<TRuntimeCompanion>;
begin
  Result := nil;
  Result := Result + [
    Entry('Datasnap.DBClient', 'MidasLib', '', 'TClientDataSet without MidasLib', [cMidas]),
    Entry('DBClient', 'MidasLib', '', 'TClientDataSet without MidasLib', [cMidas]),
    Entry('IdSSLOpenSSL', '', '', cSslReason, ['libeay32.dll', 'ssleay32.dll']),
    Entry('IdSSLOpenSSLHeaders', '', '', cSslReason, ['libeay32.dll', 'ssleay32.dll']),
    Entry('FireDAC.Phys.MySQL', '', '', cFireDacReason, ['libmysql.dll']),
    Entry('FireDAC.Phys.PG', '', '', cFireDacReason, ['libpq.dll']),
    Entry('FireDAC.Phys.FB', '', '', cFireDacReason, ['fbclient.dll']),
    Entry('FireDAC.Phys.IB', '', 'Win32', cFireDacReason, ['gds32.dll']),
    Entry('FireDAC.Phys.IB', '', 'Win64', cFireDacReason, ['ibclient64.dll']),
    Entry('FireDAC.Phys.Oracle', '', '', cFireDacReason, ['oci.dll']),
    Entry('FireDAC.Phys.ASA', '', '', cFireDacReason, ['dbcapi.dll']),
    Entry('Data.DbxMySQL', '', '', cDbxReason, ['libmysql.dll']),
    Entry('Data.DbxSqlite', '', '', cDbxReason, ['sqlite3.dll']),
    Entry('Data.DbxInterBase', '', '', cDbxReason, ['gds32.dll']),
    Entry('Vcl.Edge', '', '', 'TEdgeBrowser (WebView2 loader)', ['WebView2Loader.dll']),
    Entry('Winapi.WebView2', '', '', 'WebView2 loader', ['WebView2Loader.dll']),
    Entry('System.Skia', '', '', 'Skia4Delphi', ['sk4d.dll']),
    Entry('Vcl.Skia', '', '', 'Skia4Delphi', ['sk4d.dll']),
    Entry('FMX.Skia', '', '', 'Skia4Delphi', ['sk4d.dll'])];
end;

/// <summary>Ein Eintrag der Ergänzungsdatei; False, wenn unit oder files fehlen.</summary>
function ItemOf(const AObject: TJSONObject; out AItem: TRuntimeCompanion): Boolean;
var
  mFiles: TJSONArray;
  mIndex: Integer;
begin
  AItem := Default(TRuntimeCompanion);
  AItem.UnitName := Trim(AObject.GetValue<string>('unit', ''));
  AItem.UnlessUnit := Trim(AObject.GetValue<string>('unless', ''));
  AItem.Platform := Trim(AObject.GetValue<string>('platform', ''));
  AItem.Reason := Trim(AObject.GetValue<string>('reason', ''));
  if AObject.TryGetValue<TJSONArray>('files', mFiles) then
  begin
    for mIndex := 0 to mFiles.Count - 1 do
    begin
      if Trim(mFiles.Items[mIndex].Value) <> '' then
      begin
        AItem.Files := AItem.Files + [Trim(mFiles.Items[mIndex].Value)];
      end;
    end;
  end;
  Result := (AItem.UnitName <> '') and (Length(AItem.Files) > 0);
end;

class function TRuntimeCompanions.Parse(const AJson: string; out AItems: TArray<TRuntimeCompanion>;
  out AError: string): Boolean;
var
  mRoot: TJSONValue;
  mList: TJSONArray;
  mIndex: Integer;
  mItem: TRuntimeCompanion;
begin
  AItems := nil;
  AError := '';
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    Result := (mRoot is TJSONObject) and TJSONObject(mRoot).TryGetValue<TJSONArray>('companions', mList);
    if not Result then
    begin
      AError := cTexts[TCompanionText.Format].Text;
      Exit;
    end;
    for mIndex := 0 to mList.Count - 1 do
    begin
      if not (mList.Items[mIndex] is TJSONObject) or not ItemOf(TJSONObject(mList.Items[mIndex]), mItem) then
      begin
        AItems := nil;
        AError := cTexts[TCompanionText.Entry].Fmt([mIndex + 1]);
        Exit(False);
      end;
      AItems := AItems + [mItem];
    end;
  finally
    mRoot.Free;
  end;
end;

class function TRuntimeCompanions.Find(const AUnits: TArray<string>; const APlatform: string;
  const ATable: TArray<TRuntimeCompanion>): TArray<TRuntimeFile>;
var
  mEntry: TRuntimeCompanion;
  mName, mUnit, mReason: string;
  mFile: TRuntimeFile;
begin
  Result := nil;
  for mEntry in ATable do
  begin
    if not HasUnit(AUnits, mEntry.UnitName) or not PlatformFits(mEntry.Platform, APlatform) or
      ((mEntry.UnlessUnit <> '') and HasUnit(AUnits, mEntry.UnlessUnit)) then
    begin
      Continue;
    end;
    mUnit := FirstMatch(AUnits, mEntry.UnitName);
    mReason := mUnit;
    if mEntry.Reason <> '' then
    begin
      mReason := mUnit + ' (' + mEntry.Reason + ')';
    end;
    for mName in mEntry.Files do
    begin
      if AlreadyListed(Result, mName) then
      begin
        Continue;
      end;
      mFile := Default(TRuntimeFile);
      mFile.Name := mName;
      mFile.Kind := TRuntimeFileKind.Library_;
      mFile.Reason := mReason;
      Result := Result + [mFile];
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('RuntimeFiles.Companions', cTexts);

end.
