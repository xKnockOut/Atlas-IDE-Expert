/// <summary>Exceptions, die Atlas beim Debuggen still fortsetzt, ohne VCL und Open Tools API: Klassen, Stellen und
/// Regeln.</summary>
/// <remarks>
/// Exceptions, die Atlas beim Debuggen still fortsetzt (#517, #783), ohne VCL
/// und Open Tools API:
///   - Klassen („Klasse künftig ignorieren“ im Exception-Verlauf, #517):
///     gelten für alle Projekte, Groß-/Kleinschreibung egal.
///   - Orte („Nur an dieser Stelle ignorieren“ in der Exception-Leiste, #783):
///     Klasse + Datei + Zeile je Projekt.
///   - Regeln (TAtlasExceptionRule, #2549): Klasse mit Muster für die Meldung
///     und Aktion; sie gehen Klassen und Orten vor.
/// Die Liste der IDE („Diese Exception-Klasse ignorieren“ in den
/// Debugger-Optionen) bleibt unberührt; Atlas setzt still fort, indem es den
/// Dialog der IDE mit „Fortsetzen“ schließt (Atlas.IDE.Debugger.Debug.Hosting.ExceptionDialog).
/// Ablage %LOCALAPPDATA%\Atlas\debug-ignore.json über TAtlasDataFile (atomar,
/// unbrauchbare Datei als .defekt daneben), Format 1:
///   {"format": 1, "classes": ["EConvertError"],
///    "locations": [{"project": "C:\\App\\App.dproj", "class": "EConvertError",
///                   "file": "C:\\App\\Unit1.pas", "line": 42}],
///    "rules": [ … siehe Atlas.IDE.Debugger.Debug.ExceptionRules … ]}
/// Dateien ohne "rules" bleiben lesbar und werden beim Speichern ergänzt.</remarks>
unit Atlas.IDE.Debugger.Debug.IgnoreList;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Exceptions;

type
  TAtlasDebugIgnoredLocation = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugIgnoredLocation;

  /// <summary>Logik zu TAtlasDebugIgnoredLocation (der Record steht im Vertrag).</summary>
  TAtlasDebugIgnoredLocationHelper = record helper for TAtlasDebugIgnoredLocation
    /// <summary>Gehört die Stelle zu Projekt, Klasse, Datei und Zeile (Klasse und Pfade ohne
    /// Groß-/Kleinschreibung)?</summary>
    function Matches(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
  end;

  TAtlasDebugIgnoreList = Atlas.IDE.Debugger.Debug.Contract.Exceptions.TAtlasDebugIgnoreList;

  /// <summary>Logik zu TAtlasDebugIgnoreList (der Record steht im Vertrag).</summary>
  TAtlasDebugIgnoreListHelper = record helper for TAtlasDebugIgnoreList
    /// <summary>Wird die Klasse AClass ignoriert (Groß-/Kleinschreibung egal)?</summary>
    function IgnoresClass(const AClass: string): Boolean;
    /// <summary>True, wenn die Klasse neu dazukam.</summary>
    function AddClass(const AClass: string): Boolean;
    /// <summary>True, wenn die Klasse in der Liste stand.</summary>
    function RemoveClass(const AClass: string): Boolean;
    /// <summary>Wird die Exception AClass an dieser Stelle ignoriert?</summary>
    function IgnoresLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
    /// <summary>Nimmt die Stelle auf; False, wenn sie unvollständig ist oder schon ignoriert wird.</summary>
    function AddLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
    /// <summary>Entfernt die Stelle; False, wenn sie nicht ignoriert wurde.</summary>
    function RemoveLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
    /// <summary>Wird die Exception still fortgesetzt (Klasse oder Ort)?</summary>
    function Ignores(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
    /// <summary>Regel eintragen (gleiche Bedingungen werden ersetzt); True bei einer Änderung.</summary>
    function AddRule(const ARule: TAtlasExceptionRule): Boolean;
    /// <summary>Regeln mit Meldung für AClass entfernen; Zahl der entfernten.</summary>
    function RemoveMessageRules(const AClass: string): Integer;
    /// <summary>Gibt es Regeln mit Meldung für AClass?</summary>
    function HasMessageRules(const AClass: string): Boolean;
    /// <summary>Orte eines Projekts.</summary>
    function LocationsOf(const AProject: string): TArray<TAtlasDebugIgnoredLocation>;
    /// <summary>Liste als JSON-Text mit Formatnummer.</summary>
    function ToJson: string;
    /// <summary>Liest das Format; AValid False bei unbrauchbarem Text. Unbrauchbare Einträge entfallen.</summary>
    class function Parse(const AText: string; out AValid: Boolean): TAtlasDebugIgnoreList; static;
    /// <summary>Liest die Liste aus AFolder; ohne Ordner, ohne Datei oder bei unbrauchbarer Datei leer.</summary>
    class function Load(const AFolder: string): TAtlasDebugIgnoreList; static;
    /// <summary>Schreibt AList nach AFolder; False ohne Ordner oder wenn das Schreiben scheitert.</summary>
    class function Save(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.Json,
  Atlas.IDE.Debugger.Debug.ExceptionRules;

const
  /// <summary>Name der Ablage im Protokoll (TAtlasDataFile).</summary>
  cKind = 'Exceptions ignorieren';

function SamePath(const ALeft, ARight: string): Boolean;
begin
  Result := SameText(ExcludeTrailingPathDelimiter(ALeft), ExcludeTrailingPathDelimiter(ARight));
end;

{ TAtlasDebugIgnoredLocationHelper }

function TAtlasDebugIgnoredLocationHelper.Matches(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
begin
  Result := (Line = ALine) and SameText(ExceptionClass, AClass) and SamePath(FileName, AFileName) and
    SamePath(Project, AProject);
end;

{ TAtlasDebugIgnoreListHelper }

function TAtlasDebugIgnoreListHelper.IgnoresClass(const AClass: string): Boolean;
var
  mName: string;
begin
  for mName in Classes do
  begin
    if SameText(mName, AClass) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDebugIgnoreListHelper.AddClass(const AClass: string): Boolean;
begin
  Result := (Trim(AClass) <> '') and not IgnoresClass(AClass);
  if Result then
  begin
    Classes := Classes + [Trim(AClass)];
  end;
end;

function TAtlasDebugIgnoreListHelper.RemoveClass(const AClass: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := High(Classes) downto 0 do
  begin
    if SameText(Classes[mIndex], AClass) then
    begin
      Delete(Classes, mIndex, 1);
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDebugIgnoreListHelper.IgnoresLocation(const AProject, AClass,
  AFileName: string; ALine: Integer): Boolean;
var
  mLocation: TAtlasDebugIgnoredLocation;
begin
  for mLocation in Locations do
  begin
    if mLocation.Matches(AProject, AClass, AFileName, ALine) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDebugIgnoreListHelper.AddLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
begin
  Result := (AClass <> '') and (AFileName <> '') and (ALine > 0) and
    not IgnoresLocation(AProject, AClass, AFileName, ALine);
  if Result then
  begin
    Locations := Locations + [TAtlasDebugIgnoredLocation.Create(AProject, AClass, AFileName, ALine)];
  end;
end;

function TAtlasDebugIgnoreListHelper.RemoveLocation(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := High(Locations) downto 0 do
  begin
    if Locations[mIndex].Matches(AProject, AClass, AFileName, ALine) then
    begin
      Delete(Locations, mIndex, 1);
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDebugIgnoreListHelper.Ignores(const AProject, AClass, AFileName: string; ALine: Integer): Boolean;
begin
  Result := IgnoresClass(AClass) or IgnoresLocation(AProject, AClass, AFileName, ALine);
end;

function TAtlasDebugIgnoreListHelper.AddRule(const ARule: TAtlasExceptionRule): Boolean;
begin
  Result := TAtlasExceptionRules.Put(Rules, ARule);
end;

function TAtlasDebugIgnoreListHelper.RemoveMessageRules(const AClass: string): Integer;
var
  mRule: TAtlasExceptionRule;
  mKept: TAtlasExceptionRuleList;
begin
  // Neues Array: Rules kann mit einer anderen Liste geteilt sein.
  Result := 0;
  mKept := nil;
  for mRule in Rules do
  begin
    if mRule.HasMessage and SameText(mRule.ExceptionClass, AClass) then
    begin
      Inc(Result);
    end
    else
    begin
      mKept := mKept + [mRule];
    end;
  end;
  Rules := mKept;
end;

function TAtlasDebugIgnoreListHelper.HasMessageRules(const AClass: string): Boolean;
var
  mRule: TAtlasExceptionRule;
begin
  for mRule in Rules do
  begin
    if mRule.HasMessage and SameText(mRule.ExceptionClass, AClass) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDebugIgnoreListHelper.LocationsOf(const AProject: string): TArray<TAtlasDebugIgnoredLocation>;
var
  mLocation: TAtlasDebugIgnoredLocation;
begin
  Result := nil;
  for mLocation in Locations do
  begin
    if SamePath(mLocation.Project, AProject) then
    begin
      Result := Result + [mLocation];
    end;
  end;
end;

function TAtlasDebugIgnoreListHelper.ToJson: string;
var
  mRoot, mItem: TJSONObject;
  mList: TJSONArray;
  mName: string;
  mLocation: TAtlasDebugIgnoredLocation;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mList := TJSONArray.Create;
    for mName in Classes do
    begin
      mList.Add(mName);
    end;
    mRoot.AddPair('classes', mList);
    mList := TJSONArray.Create;
    for mLocation in Locations do
    begin
      mItem := TJSONObject.Create;
      mItem.AddPair('project', mLocation.Project);
      mItem.AddPair('class', mLocation.ExceptionClass);
      mItem.AddPair('file', mLocation.FileName);
      mItem.AddPair('line', TJSONNumber.Create(mLocation.Line));
      mList.AddElement(mItem);
    end;
    mRoot.AddPair('locations', mList);
    mRoot.AddPair('rules', TAtlasExceptionRules.ToJson(Rules));
    Result := mRoot.Format(2);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasDebugIgnoreListHelper.Parse(const AText: string; out AValid: Boolean): TAtlasDebugIgnoreList;
var
  mRoot: TJSONValue;
  mValue: TJSONValue;
  mItem: TJSONValue;
  mLocation: TJSONObject;
begin
  Result := TAtlasDebugIgnoreList.Empty;
  AValid := False;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    if not (mRoot is TJSONObject) then
    begin
      Exit;
    end;
    AValid := True;
    mValue := TJSONObject(mRoot).GetValue('classes');
    if mValue is TJSONArray then
    begin
      for mItem in TJSONArray(mValue) do
      begin
        // TJSONNumber erbt bis Delphi 12 (und unter FPC) von TJSONString: Zahlen sind keine Klassennamen.
        if (mItem is TJSONString) and not (mItem is TJSONNumber) then
        begin
          Result.AddClass(TJSONString(mItem).Value);
        end;
      end;
    end;
    mValue := TJSONObject(mRoot).GetValue('locations');
    if mValue is TJSONArray then
    begin
      for mItem in TJSONArray(mValue) do
      begin
        if mItem is TJSONObject then
        begin
          mLocation := TJSONObject(mItem);
          Result.AddLocation(TJsonRead.Text(mLocation, 'project'), TJsonRead.Text(mLocation, 'class'),
            TJsonRead.Text(mLocation, 'file'), TJsonRead.Int(mLocation, 'line'));
        end;
      end;
    end;
    Result.Rules := TAtlasExceptionRules.Parse(TJSONObject(mRoot).GetValue('rules'));
  finally
    mRoot.Free;
  end;
end;

class function TAtlasDebugIgnoreListHelper.Load(const AFolder: string): TAtlasDebugIgnoreList;
var
  mList: TAtlasDebugIgnoreList;
  mValid: Boolean;
begin
  Result := TAtlasDebugIgnoreList.Empty;
  if AFolder = '' then
  begin
    Exit;
  end;
  mList := TAtlasDebugIgnoreList.Empty;
  mValid := False;
  if TAtlasDataFile.Load(TPath.Combine(AFolder, cFileName), cKind,
    function(const AText: string): Boolean
    begin
      mList := Parse(AText, mValid);
      Result := mValid;
    end) = TAtlasDataLoad.Loaded then
  begin
    Result := mList;
  end;
end;

class function TAtlasDebugIgnoreListHelper.Save(const AFolder: string; const AList: TAtlasDebugIgnoreList): Boolean;
begin
  Result := False;
  if AFolder = '' then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(TPath.Combine(AFolder, cFileName), AList.ToJson);
    Result := True;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cKind, E);
  end;
end;

end.
